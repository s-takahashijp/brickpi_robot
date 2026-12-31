"""Programs started by the server (ros2 launch, ros2 bag): start, watch, stop cleanly."""
import os
import signal
import subprocess
import sys
import time

GUARD = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'guard.py')


class ManagedProcess:
    """One program in its own process group, with its output in a log file.

    It runs under guard.py, which ends it should this server disappear without stopping it, and
    which gives it the usual reaction to Ctrl+C (a server started detached ignores SIGINT, children
    inherit that, and ros2 launch needs it).
    """

    def __init__(self, name, command, log_dir, env=None, orphan_grace=10.0):
        self.name = name
        self.command = list(command)
        self.log_path = os.path.join(log_dir, name + '.log')
        self._env = env
        self._orphan_grace = orphan_grace
        self._proc = None
        self._leash = None          # write end of the pipe that tells the guard we still exist

    def start(self):
        os.makedirs(os.path.dirname(self.log_path), exist_ok=True)
        leash, self._leash = os.pipe()
        guard = [sys.executable, GUARD, str(leash), str(self._orphan_grace)]
        try:
            with open(self.log_path, 'w') as log:
                self._proc = subprocess.Popen(
                    guard + self.command, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
                    env=self._env, start_new_session=True, pass_fds=[leash])
        finally:
            os.close(leash)

    def running(self):
        return self._proc is not None and self._proc.poll() is None

    def exit_code(self):
        return None if self._proc is None else self._proc.poll()

    def _signal_group(self, sig):
        try:
            os.killpg(self._proc.pid, sig)
        except ProcessLookupError:
            pass

    def _group_alive(self):
        try:
            os.killpg(self._proc.pid, 0)
            return True
        except ProcessLookupError:
            return False

    def stop(self, grace=10.0):
        """SIGINT the whole group (what Ctrl+C does), then SIGTERM, then SIGKILL. True if it ended."""
        if self._proc is None:
            return True
        for sig, wait in ((signal.SIGINT, grace), (signal.SIGTERM, 5.0), (signal.SIGKILL, 2.0)):
            if not self._group_alive():
                break
            self._signal_group(sig)
            deadline = time.monotonic() + wait
            ended = None                    # when the command itself ended
            while time.monotonic() < deadline:
                if ended is None and self._proc.poll() is not None:     # poll also reaps it
                    ended = time.monotonic()
                if not self._group_alive():
                    break
                if ended is not None and time.monotonic() - ended > 1.0:
                    break                   # what is left of the group ignores this signal
                time.sleep(0.1)
        self._proc.poll()
        if self._leash is not None:
            os.close(self._leash)
            self._leash = None
        return not self._group_alive()

    def log_tail(self, lines=15):
        try:
            with open(self.log_path, errors='replace') as f:
                return ''.join(f.readlines()[-lines:])
        except FileNotFoundError:
            return ''
