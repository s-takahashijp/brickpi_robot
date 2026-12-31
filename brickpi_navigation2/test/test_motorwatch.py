"""The motor board counts as silent only when wheel data alone is missing."""
from brickpi_navigation2.motorwatch import MotorWatch


def feed(watch, start, end, wheels=True, estimate=True):
    """Both odometries at 20 Hz from start to end (seconds)."""
    for i in range(int(round((end - start) * 20))):
        now = start + i * 0.05
        if estimate:
            watch.estimate_seen(now)
        if wheels:
            watch.wheels_seen(now + 0.01)


def test_wheel_data_along_with_the_position_estimate_is_fine():
    watch = MotorWatch()
    assert watch.ok()                       # nothing has come yet: nothing is said against the motors
    feed(watch, 100.0, 160.0)
    assert watch.ok()


def test_position_estimates_without_wheel_data_mean_the_motors_are_down():
    watch = MotorWatch()
    feed(watch, 100.0, 110.0)
    feed(watch, 110.0, 111.9, wheels=False)
    assert watch.ok()                       # for two seconds it may be a hiccup
    feed(watch, 111.9, 112.2, wheels=False)
    assert not watch.ok()
    feed(watch, 112.2, 112.3)               # the motor program was started again
    assert watch.ok()


def test_a_board_that_is_silent_from_the_start_is_noticed_after_two_seconds():
    watch = MotorWatch()
    feed(watch, 100.0, 101.9, wheels=False)
    assert watch.ok()
    feed(watch, 101.9, 102.2, wheels=False)
    assert not watch.ok()


def test_nothing_at_all_arriving_says_nothing_about_the_motors():
    watch = MotorWatch()
    feed(watch, 100.0, 110.0)
    assert watch.ok()                       # ... and then the Wi-Fi stalls for 30 s: asked meanwhile,
    assert watch.ages(140.0)[1] > 29.0      # the wheel data is old, but so is everything else
    assert watch.ok()
    watch.estimate_seen(140.0)              # back: the position estimate happens to come first
    assert watch.ok()
    feed(watch, 140.05, 141.0)
    assert watch.ok()


def test_coming_back_without_wheel_data_is_noticed_after_two_seconds_again():
    watch = MotorWatch()
    feed(watch, 100.0, 110.0)
    feed(watch, 140.0, 141.9, wheels=False)     # out of reach for 30 s; meanwhile the board lost its battery
    assert watch.ok()
    feed(watch, 141.9, 142.2, wheels=False)
    assert not watch.ok()
