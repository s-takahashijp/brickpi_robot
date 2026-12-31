"""Programs run by the server: stop cleanly, and never outlive the server."""
import os
import signal
import subprocess
import sys
import time

from brickpi_navigation2.procs import ManagedProcess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))


def group_alive(pgid):
    try:
        os.killpg(pgid, 0)
        return True
    except ProcessLookupError:
        return False


def wait_until(condition, timeout):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if condition():
            return True
        time.sleep(0.05)
    return condition()


def test_start_log_and_stop(tmp_path):
    proc = ManagedProcess('job', ['sh', '-c', 'echo started; sleep 60'], str(tmp_path))
    proc.start()
    assert proc.running() and proc.exit_code() is None
    assert wait_until(lambda: 'started' in proc.log_tail(), 5)
    began = time.monotonic()
    assert proc.stop()
    assert time.monotonic() - began < 3 and not proc.running()
    assert proc.stop()                                      # again: nothing to do


def test_exit_code_of_the_command(tmp_path):
    proc = ManagedProcess('job', ['sh', '-c', 'exit 3'], str(tmp_path))
    proc.start()
    assert wait_until(lambda: not proc.running(), 5) and proc.exit_code() == 3
    assert proc.stop()


def test_everything_the_command_started_is_stopped_too(tmp_path):
    proc = ManagedProcess('job', ['sh', '-c', 'sleep 61 & sleep 62 & wait'], str(tmp_path))
    proc.start()
    pgid = proc._proc.pid
    time.sleep(0.5)
    began = time.monotonic()
    assert proc.stop() and not group_alive(pgid)
    assert time.monotonic() - began < 4                     # the sleeps ignore Ctrl+C (background jobs)


def test_stop_goes_further_when_ctrl_c_is_ignored(tmp_path):
    proc = ManagedProcess('job', ['bash', '-c', 'trap "" INT; sleep 60'], str(tmp_path))
    proc.start()
    time.sleep(0.5)
    began = time.monotonic()
    assert proc.stop(grace=0.5)
    assert 0.4 < time.monotonic() - began < 5


def test_command_reacts_to_ctrl_c_although_the_server_ignores_it(tmp_path):
    # a server started detached (nohup, &) ignores SIGINT; ros2 launch would inherit that and never stop
    show = 'import signal, time; print(signal.getsignal(signal.SIGINT) == signal.default_int_handler, flush=True); time.sleep(60)'
    before = signal.signal(signal.SIGINT, signal.SIG_IGN)
    try:
        proc = ManagedProcess('job', [sys.executable, '-c', show], str(tmp_path))
        proc.start()
    finally:
        signal.signal(signal.SIGINT, before)
    assert wait_until(lambda: proc.log_tail().strip() != '', 5)
    assert proc.log_tail().strip() == 'True'
    began = time.monotonic()
    assert proc.stop() and time.monotonic() - began < 3


def start_server(tmp_path, command, grace):
    """A stand-in server that starts `command` and then just lives; returns it and the group id."""
    code = f'''
import sys, time
sys.path.insert(0, {ROOT!r})
from brickpi_navigation2.procs import ManagedProcess
proc = ManagedProcess('job', {command!r}, {str(tmp_path)!r}, orphan_grace={grace})
proc.start()
print(proc._proc.pid, flush=True)
time.sleep(120)
'''
    server = subprocess.Popen([sys.executable, '-c', code], stdout=subprocess.PIPE, text=True)
    return server, int(server.stdout.readline())


def test_programs_end_when_the_server_is_killed(tmp_path):
    server, pgid = start_server(tmp_path, ['sh', '-c', 'sleep 63 & sleep 64 & wait'], 10.0)
    try:
        time.sleep(0.5)
        assert group_alive(pgid)
        server.kill()                   # no chance to clean up
        server.wait()
        assert wait_until(lambda: not group_alive(pgid), 5)
    finally:
        server.kill()
        if group_alive(pgid):
            os.killpg(pgid, signal.SIGKILL)


def test_program_that_ignores_signals_is_killed_when_the_server_is_gone(tmp_path):
    server, pgid = start_server(tmp_path, ['bash', '-c', 'trap "" INT TERM; sleep 65'], 0.5)
    try:
        time.sleep(0.5)
        server.kill()
        server.wait()
        assert group_alive(pgid)        # still there: it ignores Ctrl+C
        assert wait_until(lambda: not group_alive(pgid), 9)
    finally:
        server.kill()
        if group_alive(pgid):
            os.killpg(pgid, signal.SIGKILL)


def test_programs_keep_running_while_the_server_lives(tmp_path):
    server, pgid = start_server(tmp_path, ['sleep', '66'], 10.0)
    try:
        time.sleep(1.5)
        assert group_alive(pgid)
    finally:
        server.kill()
        server.wait()
        assert wait_until(lambda: not group_alive(pgid), 5)
