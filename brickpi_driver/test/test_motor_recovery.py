import importlib.util
import os

spec = importlib.util.spec_from_file_location(
    'motor_recovery', os.path.join(os.path.dirname(__file__), '..', 'scripts', 'motor_recovery.py'))
mr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mr)


def test_packet_has_address_checksum_and_length():
    assert mr.packet(1, mr.TIMEOUT_QUERY) == bytes([1, (1 + 5 + 255) & 0xFF, 5, 5, 250, 0, 0, 0])
    assert mr.packet(2, mr.TIMEOUT_QUERY)[1] == (2 + 5 + 255) & 0xFF


def test_missing_wheel_data_at_start_is_given_time():
    d = mr.Decision(100.0)
    assert not d.board_lost(100.0 + mr.START_GRACE - 1)
    assert d.board_lost(100.0 + mr.START_GRACE + 1)
    assert not d.board_lost(100.0 + mr.START_GRACE + 2)        # reported once


def test_wheel_data_that_stops_counts_as_lost_after_a_while():
    d = mr.Decision(0.0)
    d.data_seen(5.0)
    assert not d.board_lost(5.0 + mr.SILENCE - 0.5)
    d.data_seen(10.0)
    assert not d.board_lost(10.0 + mr.SILENCE - 0.5)
    assert d.board_lost(10.0 + mr.SILENCE + 0.5)


def test_restart_only_after_steady_answers():
    d = mr.Decision(0.0)
    for _ in range(mr.STEADY - 1):
        assert not d.answered(True)
    assert not d.answered(False)                                # one miss: count again
    for _ in range(mr.STEADY - 1):
        assert not d.answered(True)
    assert d.answered(True)


def test_a_restart_that_was_asked_for_needs_fewer_answers():
    d = mr.Decision(0.0)
    d.asked = True
    assert not d.answered(True)
    assert d.answered(True)


def test_asked_for_but_the_board_misses_an_answer():
    d = mr.Decision(0.0)
    d.asked = True
    assert not d.answered(False)
    for _ in range(mr.STEADY - 1):
        assert not d.answered(True)
    assert d.answered(True)
