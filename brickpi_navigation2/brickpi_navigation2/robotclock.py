"""The robot's clock, as well as this PC can know it.

The robot stamps everything it sends with its own clock. This PC's clock may differ from it by any
amount (a laptop that slept, a virtual machine whose clock drifts), so robot stamps are never compared
with the PC's clock. The difference between the robot's clock and the PC's steady clock is estimated
from the data itself instead: every message arrives a little after its stamp, and the quickest one of
the last seconds comes closest to the truth. The estimate lags the robot's real clock by the smallest
delay of the link, some ten milliseconds.

nav_server publishes this time on /clock; Cartographer and Nav2 run on it (use_sim_time).
"""
import collections
import threading
import time

WINDOW = 10.0       # s; the quickest message within this time defines the clock
STEP = 2.0          # s; a change larger than this is the robot's clock being set, not the link


class RobotClock:
    def __init__(self, steady=time.monotonic, wall=time.time):
        self._steady, self._wall = steady, wall
        self._lock = threading.Lock()
        self._best = collections.deque()    # (arrival, stamp - arrival) with falling differences
        self._last = None                   # the newest time given out

    def seen(self, stamp, arrival=None):
        """A message stamped `stamp` (robot seconds) has arrived (`arrival`: steady seconds).

        Returns how much later it came than the quickest message of the last WINDOW seconds.
        """
        arrival = self._steady() if arrival is None else arrival
        offset = stamp - arrival
        with self._lock:
            if self._best and abs(offset - self._best[0][1]) > STEP:
                self._best.clear()          # the robot's clock was set (or the robot restarted)
            if not self._best:
                self._last = None           # first contact, or a new clock: time may jump once
            while self._best and self._best[-1][1] <= offset:
                self._best.pop()
            self._best.append((arrival, offset))
            while arrival - self._best[0][0] > WINDOW:
                self._best.popleft()
            return self._best[0][1] - offset

    def known(self):
        """False until the first message from the robot (now() is the PC's own time until then)."""
        with self._lock:
            return bool(self._best)

    def now(self):
        """The robot's time in seconds. Does not run backwards unless the robot's clock is set."""
        with self._lock:
            t = self._steady() + self._best[0][1] if self._best else self._wall()
            if self._last is not None and t < self._last:
                t = self._last
            self._last = t
            return t
