import importlib.util
import os
import subprocess
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
PATH = next(p for p in (os.path.join(HERE, '..', 'scripts', 'sensor_watchdog.py'),
                        os.path.join(HERE, 'sensor_watchdog.py')) if os.path.exists(p))
spec = importlib.util.spec_from_file_location('sensor_watchdog', PATH)
wd = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wd)


def test_unconfigured_driver_is_configured_but_not_more_often_than_the_retry_time():
    assert wd.decide('unconfigured', 100.0, wd.RETRY) == 'configure'
    assert wd.decide('unconfigured', 100.0, wd.RETRY - 0.1) is None


def test_inactive_driver_is_activated_at_once():
    assert wd.decide('inactive', 0.0, 0.0) == 'activate'


def test_active_driver_is_restarted_only_after_it_has_been_silent_for_a_while():
    assert wd.decide('active', wd.SILENCE - 0.1, 0.0) is None       # just activated: give it time
    assert wd.decide('active', wd.SILENCE, 0.0) == 'restart'


def test_finalized_driver_is_restarted():
    assert wd.decide('finalized', 0.0, 0.0) == 'restart'


@pytest.mark.parametrize('state', ['configuring', 'activating', 'deactivating', 'cleaningup', 'errorprocessing'])
def test_a_driver_in_a_transition_is_left_alone(state):
    assert wd.decide(state, 1000.0, 1000.0, 1000.0) is None


def test_a_driver_that_does_not_answer_is_restarted_after_a_long_time_only():
    assert wd.decide(None, 1000.0, 1000.0, wd.NO_ANSWER - 0.1) is None
    assert wd.decide(None, 1000.0, 1000.0, wd.NO_ANSWER) == 'restart'


def test_driver_pids_matches_the_exact_node_name_only(tmp_path):
    def proc(pid, *argv):
        (tmp_path / str(pid)).mkdir()
        (tmp_path / str(pid) / 'cmdline').write_bytes(b'\0'.join(a.encode() for a in argv) + b'\0')
    proc(10, '/lib/urg_node2_node', '--ros-args', '-r', '__node:=urg_node2_front', '-r', 'scan:=scan_front_raw')
    proc(11, '/lib/urg_node2_node', '--ros-args', '-r', '__node:=urg_node2_front_extra')
    proc(12, 'python3', 'sensor_watchdog.py', 'urg_node2_front,/scan_front_raw,sensor_msgs/msg/LaserScan')
    proc(13, 'bash', '-c', 'echo __node:=urg_node2_front')          # only part of an argument
    (tmp_path / 'self').mkdir()
    (tmp_path / '14').mkdir()                                       # ended: no cmdline
    assert wd.driver_pids('urg_node2_front', str(tmp_path)) == [10]


def test_driver_pids_finds_a_real_process():
    child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(30)', '__node:=wd_test_node'])
    try:
        assert wd.driver_pids('wd_test_node') == [child.pid]
    finally:
        child.kill()
        child.wait()
    assert wd.driver_pids('wd_test_node') == []
