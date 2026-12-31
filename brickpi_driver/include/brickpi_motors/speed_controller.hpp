#pragma once
// The original BrickPi only takes a PWM value, so the wheel speed loop runs here.

#include <algorithm>
#include <cmath>

namespace brickpi_motors
{
struct SpeedGains
{
  double kff = 18.0;           // PWM per rad/s of motor speed
  double kp = 6.0;             // PWM per rad/s of error
  double ki = 20.0;            // PWM per rad of accumulated error
  double max_pwm = 255.0;
  double stall_pwm = 120.0;    // stall detection needs at least this output ...
  double stall_seconds = 1.0;  // ... for this long while the motor does not follow
};

class SpeedController
{
public:
  explicit SpeedController(const SpeedGains & gains = SpeedGains()) : gains_(gains) {}

  void reset() {integral_ = 0.0; stall_time_ = 0.0; stalled_ = false;}
  bool stalled() const {return stalled_;}

  // Returns the PWM. After a stall it stays 0 until the target returns to 0.
  int update(double target, double measured, double dt)
  {
    if (!std::isfinite(target) || std::abs(target) < 1e-3) {
      reset();
      return 0;
    }
    if (stalled_ || !(dt > 0.0)) {return 0;}
    if (target * last_target_ < 0.0) {integral_ = 0.0; stall_time_ = 0.0;}
    last_target_ = target;

    const double error = target - measured;
    const double base = gains_.kff * target + gains_.kp * error;
    const double candidate = integral_ + gains_.ki * error * dt;
    const double unclamped = base + candidate;
    // Anti-windup: do not integrate further into saturation.
    if (std::abs(unclamped) <= gains_.max_pwm || unclamped * error < 0.0) {integral_ = candidate;}
    double pwm = std::clamp(base + integral_, -gains_.max_pwm, gains_.max_pwm);
    // Never drive against the requested direction; just coast down.
    if (pwm * target < 0.0) {pwm = 0.0;}

    const double progress = measured * (target > 0.0 ? 1.0 : -1.0);
    if (std::abs(pwm) >= gains_.stall_pwm && progress < 0.1 * std::abs(target)) {
      stall_time_ += dt;
    } else {
      stall_time_ = 0.0;
    }
    if (stall_time_ >= gains_.stall_seconds) {
      stalled_ = true;
      return 0;
    }
    return static_cast<int>(std::lround(pwm));
  }

private:
  SpeedGains gains_;
  double integral_ = 0.0;
  double stall_time_ = 0.0;
  double last_target_ = 0.0;
  bool stalled_ = false;
};
}  // namespace brickpi_motors
