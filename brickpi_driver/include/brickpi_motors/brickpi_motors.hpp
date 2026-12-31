#pragma once

#include <array>
#include <cstdint>
#include <string>
#include <vector>

#include "brickpi_motors/brickpi_uart.hpp"
#include "brickpi_motors/speed_controller.hpp"
#include "brickpi_motors/sync_controller.hpp"
#include "hardware_interface/handle.hpp"
#include "hardware_interface/hardware_info.hpp"
#include "hardware_interface/system_interface.hpp"
#include "hardware_interface/types/hardware_interface_return_values.hpp"
#include "rclcpp/macros.hpp"
#include "rclcpp_lifecycle/state.hpp"

namespace brickpi_motors
{
class BrickPiMotorsHardware : public hardware_interface::SystemInterface
{
public:
  RCLCPP_SHARED_PTR_DEFINITIONS(BrickPiMotorsHardware)
  using CallbackReturn = hardware_interface::CallbackReturn;

  ~BrickPiMotorsHardware() override;

  CallbackReturn on_init(const hardware_interface::HardwareInfo & info) override;
  CallbackReturn on_configure(const rclcpp_lifecycle::State &) override;
  CallbackReturn on_cleanup(const rclcpp_lifecycle::State &) override;
  CallbackReturn on_activate(const rclcpp_lifecycle::State &) override;
  CallbackReturn on_deactivate(const rclcpp_lifecycle::State &) override;
  CallbackReturn on_shutdown(const rclcpp_lifecycle::State &) override;
  CallbackReturn on_error(const rclcpp_lifecycle::State &) override;

  std::vector<hardware_interface::StateInterface> export_state_interfaces() override;
  std::vector<hardware_interface::CommandInterface> export_command_interfaces() override;

  hardware_interface::return_type read(const rclcpp::Time &, const rclcpp::Duration &) override;
  hardware_interface::return_type write(const rclcpp::Time &, const rclcpp::Duration &) override;

private:
  struct Wheel
  {
    int port = 0;             // 0..3 = PORT_A..PORT_D
    double gear_ratio = 1.0;  // joint rotation / motor rotation (negative: reversed)
    double command = 0.0;     // joint rad/s
    double position = 0.0;    // joint rad
    double velocity = 0.0;    // joint rad/s
    int32_t counts = 0;
    int pwm = 0;
    bool stall_reported = false;
    SpeedController controller;
  };

  bool exchange(bool enable);
  bool stop_motors();
  hardware_interface::return_type check(bool ok);

  std::string device_ = "/dev/ttyAMA0";
  uint32_t timeout_ms_ = 250;
  BrickPiUart uart_;
  std::vector<Wheel> wheels_;
  SyncController sync_;  // used when there are exactly two wheels
  std::array<bool, 2> chip_used_{};
  std::array<std::array<int32_t, 2>, 2> counts_{};
  int failures_ = 0;
  double unread_seconds_ = 0.0;
};
}  // namespace brickpi_motors
