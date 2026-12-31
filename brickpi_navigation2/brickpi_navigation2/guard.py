"""Run a command, and end it when the server that started it is gone.

    python3 guard.py FD GRACE command ...

FD is the read end of a pipe whose other end only the server holds, and nothing is ever written to
it. The end of file on it therefore means that the server no longer exists, however it ended: also
by a crash or SIGKILL, when it could not stop anything itself. The command and everything it started
then get what Ctrl+C would give them, so that nothing keeps driving the robot with no server left to
stop it. GRACE is the number of seconds they get before SIGTERM, and 5 s later SIGKILL.

The guard leads the process group and survives the signals sent to the group; it ends when the
command ends, with the same exit code.
"""
import os
import signal
import subprocess
import sys
import threading
import time

SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGQUIT, signal.SIGHUP)


def _command_signals():
    for sig in SIGNALS:             # the command reacts to them as usual
        signal.signal(sig, signal.SIG_DFL)


def _when_server_is_gone(fd, grace, child, gone):
    try:
        while os.read(fd, 1):
            pass
    except OSError:
        pass
    gone.set()
    # SIGTERM also goes to what the command left behind when it ended on SIGINT
    for sig, wait in ((signal.SIGINT, grace), (signal.SIGTERM, 5.0)):
        os.killpg(0, sig)
        try:
            child.wait(wait)
        except subprocess.TimeoutExpired:
            pass
    time.sleep(1.0)
    os.killpg(0, signal.SIGKILL)    # whatever is left of the group, and this guard


def main():
    fd, grace, command = int(sys.argv[1]), float(sys.argv[2]), sys.argv[3:]
    for sig in SIGNALS:
        signal.signal(sig, signal.SIG_IGN)
    child = subprocess.Popen(command, preexec_fn=_command_signals)
    gone = threading.Event()
    watcher = threading.Thread(target=_when_server_is_gone, args=(fd, grace, child, gone), daemon=True)
    watcher.start()
    code = child.wait()
    if gone.is_set():
        watcher.join()              # it ends the rest of the group, and with it this guard
    sys.exit(code if code >= 0 else 128 - code)


if __name__ == '__main__':
    main()
