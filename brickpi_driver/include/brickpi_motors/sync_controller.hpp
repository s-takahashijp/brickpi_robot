#pragma once
// Keeps the two wheels in step. Each wheel has its own speed loop, so a wheel that lags while starting
// would stay behind and the robot would keep the wrong heading. This compares how far each wheel is
// ahead of its commanded travel and shifts both speed targets until the difference is gone. Commands
// that differ between the wheels (turning) are respected, because each wheel is compared to its own.

#include <algorithm>
#include <array>
#include <cmath>

namespace brickpi_motors
{
class SyncController
{
public:
  // gain: 1/s, 0 disables. limit: largest correction as a fraction of each wheel's command.
  explicit SyncController(double gain = 1.5, double limit = 0.3) : gain_(gain), limit_(limit) {}

  void reset() {active_ = false;}

  // Joint-space commands (rad/s) and positions (rad); returns the corrected speed targets.
  std::array<double, 2> update(
    const std::array<double, 2> & command, const std::array<double, 2> & position, double dt)
  {
    const bool finite = std::isfinite(command[0]) && std::isfinite(command[1]);
    const bool idle = std::abs(command[0]) < 1e-3 && std::abs(command[1]) < 1e-3;
    if (gain_ <= 0.0 || !finite || idle || !(dt > 0.0)) {
      reset();
      return command;
    }
    if (!active_) {
      active_ = true;
      reference_ = position;
    }
    const double lead =
      (position[0] - reference_[0]) - (position[1] - reference_[1]);
    const double correction = 0.5 * gain_ * lead;
    std::array<double, 2> target = command;
    for (int i = 0; i < 2; ++i) {
      const double bound = limit_ * std::abs(command[i]);  // never stops or reverses a wheel
      target[i] += std::clamp(i == 0 ? -correction : correction, -bound, bound);
      reference_[i] += command[i] * dt;
    }
    return target;
  }

private:
  double gain_;
  double limit_;
  bool active_ = false;
  std::array<double, 2> reference_{};
};
}  // namespace brickpi_motors
