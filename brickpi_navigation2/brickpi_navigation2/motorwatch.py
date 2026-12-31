"""Is the robot's motor board answering?  Told from what arrives, without asking the robot.

The robot sends two odometries. The wheels' own (/odom) stops when the motor program has no board to
talk to: with the BrickPi's battery off that program gives up at its start, and it does not come back
by itself. The position estimate (/odometry/filtered) goes on from the IMU alone. So position
estimates that keep coming without any wheel data mean: the motors are down, and whatever is sent to
the wheels moves nothing.

It is judged against the newest position estimate, not against the clock: when nothing at all comes
for a while (the Wi-Fi stalls, the robot is switched off), that says nothing about the motors. Judged
by the clock, a trip in the simulation was ended with "the motor board does not answer" after the
pretend robot had been held for 2 s (2026-12-30).
"""

SILENT = 2.0        # s of position estimates without any wheel data before the motors count as down
GAP = 1.0           # s without a position estimate: the robot was out of reach, and judging starts anew


class MotorWatch:
    def __init__(self):
        self._estimate = 0.0            # when the newest position estimate came (any steady clock, s)
        self._since = 0.0               # ... and the first one after the robot had been out of reach
        self._wheels = 0.0              # ... and the newest wheel data

    def estimate_seen(self, now):
        if now - self._estimate > GAP:
            self._since = now           # the wheel data may be a little behind: nothing is said yet
        self._estimate = now

    def wheels_seen(self, now):
        self._wheels = now

    def ok(self):
        """False once position estimates have been coming for SILENT seconds without wheel data."""
        return self._estimate - self._wheels < SILENT or self._estimate - self._since < SILENT

    def ages(self, now):
        """Seconds since the newest position estimate and the newest wheel data came, and since the
        robot came into reach (for the log)."""
        return now - self._estimate, now - self._wheels, now - self._since
