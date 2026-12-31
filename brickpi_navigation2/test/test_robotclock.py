"""The estimate of the robot's clock."""
import random

from brickpi_navigation2.robotclock import STEP, WINDOW, RobotClock


class Clocks:
    def __init__(self, steady=100.0, wall=5000.0):
        self.steady, self.wall = steady, wall

    def clock(self):
        return RobotClock(steady=lambda: self.steady, wall=lambda: self.wall)


def test_before_the_first_message_it_is_the_pcs_own_time():
    c = Clocks()
    clock = c.clock()
    assert not clock.known()
    assert clock.now() == 5000.0


def test_follows_the_robot_and_runs_on_between_messages():
    c = Clocks()
    clock = c.clock()
    assert clock.seen(1000.0, 100.0) == 0.0
    assert clock.known()
    assert clock.now() == 1000.0            # 4000 s behind the PC's clock: a jump back is fine here
    c.steady = 101.5
    assert clock.now() == 1001.5


def test_a_late_message_does_not_turn_the_clock_back():
    c = Clocks()
    clock = c.clock()
    clock.seen(1000.0, 100.0)
    c.steady = 101.0
    assert abs(clock.seen(1000.7, 101.0) - 0.3) < 1e-9          # came 0.3 s later than the quickest
    assert clock.now() == 1001.0


def test_a_quicker_message_moves_it_forward():
    c = Clocks()
    clock = c.clock()
    clock.seen(1000.0, 100.0)
    c.steady = 101.0
    assert clock.seen(1001.02, 101.0) == 0.0
    assert abs(clock.now() - 1001.02) < 1e-9


def test_never_backwards_when_the_quickest_message_grows_old():
    c = Clocks()
    clock = c.clock()
    clock.seen(1000.05, 100.0)                                  # an unusually quick one
    last = clock.now()
    for i in range(1, 300):                                     # 30 s of ordinary ones, 50 ms slower
        c.steady = 100.0 + i * 0.1
        clock.seen(1000.0 + i * 0.1, c.steady)
        now = clock.now()
        assert now >= last
        last = now
    assert abs(clock.now() - (1000.0 + 29.9)) < 1e-6            # the quick one no longer counts


def test_monotonic_with_a_jittery_link():
    rng = random.Random(1)
    c = Clocks()
    clock = c.clock()
    last = None
    for i in range(2000):
        c.steady = 100.0 + i * 0.025
        delay = 0.01 + rng.random() * 0.08
        clock.seen(2000.0 + i * 0.025 - delay, c.steady)
        now = clock.now()
        assert last is None or now >= last
        last = now
    truth = 2000.0 + 1999 * 0.025
    assert 0.0 < truth - clock.now() < 0.03                     # lags by about the smallest delay


def test_follows_at_once_when_the_robots_clock_is_set():
    c = Clocks()
    clock = c.clock()
    clock.seen(1000.0, 100.0)
    c.steady = 101.0
    assert clock.now() == 1001.0
    clock.seen(1001.0 - 3600.0, 101.0)                          # the robot restarted with an old time
    assert clock.now() == 1001.0 - 3600.0
    c.steady = 102.0
    clock.seen(1002.0 - 3600.0 + 2 * STEP, 102.0)               # and then got the right time
    assert clock.now() == 1002.0 - 3600.0 + 2 * STEP


def test_runs_on_alone_when_the_robot_is_silent():
    c = Clocks()
    clock = c.clock()
    clock.seen(1000.0, 100.0)
    c.steady = 100.0 + 5 * WINDOW
    assert clock.now() == 1000.0 + 5 * WINDOW
    assert clock.seen(1000.0 + 5 * WINDOW, c.steady) == 0.0
