#include "brickpi_motors/brickpi_motors.hpp"

#include <cmath>
#include <exception>
#include <limits>

#include "hardware_interface/types/hardware_interface_type_values.hpp"
#include "pluginlib/class_list_macros.hpp"
#include "rclcpp/rclcpp.hpp"

namespace brickpi_motors
{
namespace
{
constexpr double RAD_PER_COUNT = M_PI / 360.0;  // 2 encoder counts per degree
constexpr double MAX_MOTOR_SPEED = 40.0;        // rad/s; faster means the counter was reset
constexpr int MAX_FAILURES = 5;                 // consecutive failed exchanges

rclcpp::Logger logger() {return rclcpp::get_logger("BrickPiMotorsHardware");}

template<typename Map>
double number(const Map & params, const std::string & key, double fallback)
{
  const auto it = params.find(key);
  return it == params.end() ? fallback : std::stod(it->second);
}
}  // namespace

using hardware_interface::return_type;
using CallbackReturn = BrickPiMotorsHardware::CallbackReturn;

BrickPiMotorsHardware::~BrickPiMotorsHardware() {stop_motors();}

CallbackReturn BrickPiMotorsHardware::on_init(const hardware_interface::HardwareInfo & info)
{
  if (hardware_interface::SystemInterface::on_init(info) != CallbackReturn::SUCCESS) {
    return CallbackReturn::ERROR;
  }
  try {
    const auto & hw = info_.hardware_parameters;
    if (hw.count("device")) {device_ = hw.at("device");}
    const double timeout = number(hw, "timeout_ms", 250);
    if (!(timeout >= 100 && timeout <= 5000)) {
      RCLCPP_FATAL(logger(), "timeout_ms must be between 100 and 5000");
      return CallbackReturn::ERROR;
    }
    timeout_ms_ = static_cast<uint32_t>(timeout);

    SpeedGains gains;
    gains.kff = number(hw, "kff", gains.kff);
    gains.kp = number(hw, "kp", gains.kp);
    gains.ki = number(hw, "ki", gains.ki);
    gains.max_pwm = number(hw, "max_pwm", gains.max_pwm);
    if (!(gains.max_pwm > 0 && gains.max_pwm <= 255)) {
      RCLCPP_FATAL(logger(), "max_pwm must be between 0 and 255");
      return CallbackReturn::ERROR;
    }

    const double ksync = number(hw, "ksync", 1.5);
    if (!(ksync >= 0 && ksync <= 5)) {
      RCLCPP_FATAL(logger(), "ksync must be between 0 (off) and 5");
      return CallbackReturn::ERROR;
    }
    sync_ = SyncController(ksync);

    std::array<bool, 4> taken{};
    wheels_.clear();
    for (const auto & joint : info_.joints) {
      if (joint.command_interfaces.size() != 1 ||
        joint.command_interfaces[0].name != hardware_interface::HW_IF_VELOCITY ||
        joint.state_interfaces.size() != 2 ||
        joint.state_interfaces[0].name != hardware_interface::HW_IF_POSITION ||
        joint.state_interfaces[1].name != hardware_interface::HW_IF_VELOCITY)
      {
        RCLCPP_FATAL(
          logger(), "Joint '%s' needs a velocity command and position, velocity states",
          joint.name.c_str());
        return CallbackReturn::ERROR;
      }
      const auto it = joint.parameters.find("lego_port");
      const std::string port = it == joint.parameters.end() ? "" : it->second;
      if (port.size() != 6 || port.rfind("PORT_", 0) != 0 || port[5] < 'A' || port[5] > 'D' ||
        taken[port[5] - 'A'])
      {
        RCLCPP_FATAL(
          logger(), "Joint '%s': lego_port '%s' is not a free port PORT_A .. PORT_D",
          joint.name.c_str(), port.c_str());
        return CallbackReturn::ERROR;
      }
      Wheel wheel;
      wheel.port = port[5] - 'A';
      taken[wheel.port] = true;
      wheel.gear_ratio = number(joint.parameters, "gear_ratio", 1.0);
      if (!std::isfinite(wheel.gear_ratio) || wheel.gear_ratio == 0.0) {
        RCLCPP_FATAL(logger(), "Joint '%s': invalid gear_ratio", joint.name.c_str());
        return CallbackReturn::ERROR;
      }
      wheel.controller = SpeedController(gains);
      chip_used_[wheel.port / 2] = true;
      wheels_.push_back(wheel);
    }
  } catch (const std::exception & e) {
    RCLCPP_FATAL(logger(), "Invalid hardware parameter: %s", e.what());
    return CallbackReturn::ERROR;
  }
  return CallbackReturn::SUCCESS;
}

CallbackReturn BrickPiMotorsHardware::on_configure(const rclcpp_lifecycle::State &)
{
  std::string error;
  if (!uart_.open(device_, error)) {
    RCLCPP_ERROR(logger(), "%s", error.c_str());
    return CallbackReturn::ERROR;
  }
  // The board floats the motors by itself when communication stops for timeout_ms.
  for (uint8_t chip = 0; chip < 2; ++chip) {
    if (chip_used_[chip] && !uart_.set_timeout(chip + 1, timeout_ms_)) {
      RCLCPP_ERROR(
        logger(), "BrickPi chip %d does not answer on %s (power? seating? is it a BrickPi3?)",
        chip + 1, device_.c_str());
      uart_.close();
      return CallbackReturn::ERROR;
    }
  }
  RCLCPP_INFO(logger(), "BrickPi answers on %s", device_.c_str());
  return CallbackReturn::SUCCESS;
}

CallbackReturn BrickPiMotorsHardware::on_activate(const rclcpp_lifecycle::State &)
{
  for (auto & w : wheels_) {
    w.pwm = 0;
    w.command = 0.0;
  }
  if (!exchange(false)) {
    RCLCPP_ERROR(logger(), "Cannot read the encoders");
    return CallbackReturn::ERROR;
  }
  for (auto & w : wheels_) {
    w.counts = counts_[w.port / 2][w.port % 2];
    w.position = w.velocity = 0.0;
    w.stall_reported = false;
    w.controller.reset();
  }
  sync_.reset();
  failures_ = 0;
  unread_seconds_ = 0.0;
  RCLCPP_INFO(logger(), "Activated");
  return CallbackReturn::SUCCESS;
}

CallbackReturn BrickPiMotorsHardware::on_deactivate(const rclcpp_lifecycle::State &)
{
  if (!stop_motors()) {
    RCLCPP_ERROR(
      logger(), "Stop command not confirmed; the board stops by itself after %u ms", timeout_ms_);
  }
  return CallbackReturn::SUCCESS;
}

CallbackReturn BrickPiMotorsHardware::on_cleanup(const rclcpp_lifecycle::State &)
{
  stop_motors();
  uart_.close();
  return CallbackReturn::SUCCESS;
}

CallbackReturn BrickPiMotorsHardware::on_shutdown(const rclcpp_lifecycle::State & state)
{
  return on_cleanup(state);
}

CallbackReturn BrickPiMotorsHardware::on_error(const rclcpp_lifecycle::State & state)
{
  return on_cleanup(state);
}

std::vector<hardware_interface::StateInterface> BrickPiMotorsHardware::export_state_interfaces()
{
  std::vector<hardware_interface::StateInterface> interfaces;
  for (std::size_t i = 0; i < wheels_.size(); ++i) {
    interfaces.emplace_back(
      info_.joints[i].name, hardware_interface::HW_IF_POSITION, &wheels_[i].position);
    interfaces.emplace_back(
      info_.joints[i].name, hardware_interface::HW_IF_VELOCITY, &wheels_[i].velocity);
  }
  return interfaces;
}

std::vector<hardware_interface::CommandInterface>
BrickPiMotorsHardware::export_command_interfaces()
{
  std::vector<hardware_interface::CommandInterface> interfaces;
  for (std::size_t i = 0; i < wheels_.size(); ++i) {
    interfaces.emplace_back(
      info_.joints[i].name, hardware_interface::HW_IF_VELOCITY, &wheels_[i].command);
  }
  return interfaces;
}

bool BrickPiMotorsHardware::exchange(bool enable)
{
  std::array<std::array<MotorOutput, 2>, 2> outputs{};
  for (const auto & w : wheels_) {
    outputs[w.port / 2][w.port % 2] = MotorOutput{w.pwm, enable};
  }
  bool ok = true;
  for (uint8_t chip = 0; chip < 2; ++chip) {
    if (chip_used_[chip]) {
      ok = uart_.exchange_values(chip + 1, outputs[chip], counts_[chip]) && ok;
    }
  }
  return ok;
}

bool BrickPiMotorsHardware::stop_motors()
{
  if (!uart_.is_open()) {return true;}
  for (auto & w : wheels_) {
    w.pwm = 0;
    w.controller.reset();
  }
  bool ok = exchange(false);
  for (uint8_t chip = 0; chip < 2; ++chip) {
    if (chip_used_[chip]) {ok = uart_.emergency_stop(chip + 1) && ok;}
  }
  return ok;
}

return_type BrickPiMotorsHardware::check(bool ok)
{
  if (ok) {
    failures_ = 0;
    return return_type::OK;
  }
  if (++failures_ < MAX_FAILURES) {
    RCLCPP_WARN(logger(), "BrickPi did not answer (%d/%d)", failures_, MAX_FAILURES);
    return return_type::OK;
  }
  RCLCPP_ERROR(logger(), "Lost communication with the BrickPi; stopping");
  return return_type::ERROR;
}

return_type BrickPiMotorsHardware::read(const rclcpp::Time &, const rclcpp::Duration & period)
{
  unread_seconds_ += period.seconds();
  const bool ok = exchange(true);
  if (ok && unread_seconds_ > 0.0) {
    for (auto & w : wheels_) {
      const int32_t counts = counts_[w.port / 2][w.port % 2];
      const double delta = (static_cast<double>(counts) - w.counts) * RAD_PER_COUNT;
      w.counts = counts;
      if (std::abs(delta) > MAX_MOTOR_SPEED * unread_seconds_ + 1.0) {
        RCLCPP_WARN(logger(), "Encoder jump ignored (board reset?)");
        w.velocity = 0.0;
        continue;
      }
      w.position += delta * w.gear_ratio;
      w.velocity = delta * w.gear_ratio / unread_seconds_;
    }
    unread_seconds_ = 0.0;
  }
  return check(ok);
}

return_type BrickPiMotorsHardware::write(const rclcpp::Time &, const rclcpp::Duration & period)
{
  std::vector<double> targets;
  bool stalled = false;
  for (const auto & w : wheels_) {
    targets.push_back(w.command);
    stalled = stalled || w.controller.stalled();
  }
  if (stalled) {
    sync_.reset();
  } else if (wheels_.size() == 2) {
    const auto synced = sync_.update(
      {wheels_[0].command, wheels_[1].command},
      {wheels_[0].position, wheels_[1].position}, period.seconds());
    targets.assign(synced.begin(), synced.end());
  }
  for (std::size_t i = 0; i < wheels_.size(); ++i) {
    auto & w = wheels_[i];
    w.pwm = w.controller.update(
      targets[i] / w.gear_ratio, w.velocity / w.gear_ratio, period.seconds());
    if (w.controller.stalled() && !w.stall_reported) {
      RCLCPP_ERROR(
        logger(), "PORT_%c does not follow the command (battery? cable? blocked? wrong port?); "
        "output is off until the command returns to zero", 'A' + w.port);
    }
    w.stall_reported = w.controller.stalled();
  }
  return check(exchange(true));
}
}  // namespace brickpi_motors

PLUGINLIB_EXPORT_CLASS(
  brickpi_motors::BrickPiMotorsHardware, hardware_interface::SystemInterface)
