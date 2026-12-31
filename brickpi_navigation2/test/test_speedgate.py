"""Nav2's speed commands reach the robot only during a trip of the server."""
from brickpi_navigation2.speedgate import SpeedGate


def test_shut_until_a_trip_starts_and_again_when_it_ends():
    gate = SpeedGate()
    assert not gate.passes(10.0)            # Nav2 talking with no trip under way: not passed on
    gate.open()
    assert gate.passes(10.0)
    gate.close()
    assert not gate.passes(10.1)


def test_stop_shuts_and_holds_zero_speed_for_a_while():
    gate = SpeedGate(hold=0.5)
    gate.open()
    gate.stop(20.0)
    assert gate.stopping(20.0) and gate.stopping(20.49) and not gate.stopping(20.5)
    assert not gate.passes(20.2) and not gate.passes(30.0)      # shut for good, not only while holding
    gate.open()                             # the next trip, started right after the stop ...
    assert not gate.passes(20.3)            # ... waits until the stop has been said long enough
    assert gate.passes(20.5)
