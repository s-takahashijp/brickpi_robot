"""Who may send speed commands to the robot.

Nav2's output does not go to the robot directly: it ends on /cmd_vel_checked, and the server passes
it on to /cmd_vel only while one of its own trips is under way. A stop, a cancelled trip or a move of
the stick shuts that gate at once, whatever Nav2 is doing. Cancelling the trip alone is not enough:
on a busy PC Nav2's behaviour tree lost track of its path follower (it had waited 20 ms for an
answer), the follower drove on by itself, and the cancelled trip no longer stopped the robot
(seen with the pretend robot on 2026-12-30).
"""


class SpeedGate:
    def __init__(self, hold=0.5):
        self.hold = hold                # seconds of zero speed after a stop
        self._open = False
        self._stop_until = 0.0

    def open(self):
        """A trip of the server starts."""
        self._open = True

    def close(self):
        """The trip is over or cancelled, or the stick was moved."""
        self._open = False

    def stop(self, now):
        """Stop: shut, and zero speed is to be sent until `hold` seconds from now."""
        self._open = False
        self._stop_until = now + self.hold

    def stopping(self, now):
        return now < self._stop_until

    def passes(self, now):
        """May a command from Nav2 go on to the robot now?"""
        return self._open and now >= self._stop_until
