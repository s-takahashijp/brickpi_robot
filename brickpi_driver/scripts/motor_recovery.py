#!/usr/bin/env python3
"""Bring the motors back after the motor board (BrickPi) lost power, or when asked to.

The motor program (ros2_control_node) gives up when the board does not answer: at start it ends, and
when the board falls silent later it switches the motors off for good. Neither recovers by itself when
the battery is connected again. This node watches the wheel data (/joint_states). When it has been
missing for a while, or when this process gets SIGUSR1 (the "reconnect" of the operator's screen, sent
by robot_agent.py), it

  - ends the motor program, which holds the serial port of the board;
  - asks the board itself until it has answered steadily (only its time-out setting is written:
    nothing moves);
  - then ends with code RESTART_MOTORS. The launch file starts the motor program, its controllers
    and this node again; lidars, IMU and the position estimate keep running.

The wheel odometry (/odom) starts at zero again; the position from the EKF carries on.
Only started with the launch argument auto_recover:=true; the first argument is the board's serial port.
"""
import os
import select
import signal
import subprocess
import sys
import termios
import time

RESTART_MOTORS = 75     # exit code: the launch file starts the motor programs again
START_GRACE = 30.0      # s after start in which missing wheel data is normal
SILENCE = 6.0           # s without wheel data before the board counts as lost
STEADY = 6              # answers in a row (one a second, both chips) before the restart
STEADY_ASKED = 2        # the same when a person asked for the restart and the board never failed to answer


def packet(chip, data):
    """A BrickPi message: address, checksum over everything else, length, data."""
    return bytes([chip, (chip + len(data) + sum(data)) & 0xFF, len(data)] + list(data))


TIMEOUT_QUERY = [5, 250, 0, 0, 0]       # "set the motor time-out to 250 ms"; the board answers 6, 1, 5
ANSWER = bytes([6, 1, 5])


class Decision:
    """What to do, from when wheel data was last seen. Kept apart from ROS and the port for testing."""

    def __init__(self, now):
        self.started = now
        self.last_data = None
        self.lost = False
        self.good = 0
        self.asked = False      # a person asked for the restart

    def data_seen(self, now):
        self.last_data = now

    def board_lost(self, now):
        """True once: the wheel data has been missing for too long."""
        if self.lost:
            return False
        if self.last_data is None:
            missing = now - self.started > START_GRACE
        else:
            missing = now - self.last_data > SILENCE
        self.lost = missing
        return missing

    def answered(self, ok):
        """Count one round of questions to the board; True when it has answered steadily."""
        self.good = self.good + 1 if ok else 0
        if not ok:
            self.asked = False      # the board is not well after all: be as careful as after a loss
        return self.good >= (STEADY_ASKED if self.asked else STEADY)


def open_port(device):
    fd = os.open(device, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
    a = termios.tcgetattr(fd)
    a[0] = 0
    a[1] = 0
    a[2] = termios.CS8 | termios.CREAD | termios.CLOCAL
    a[3] = 0
    a[4] = a[5] = termios.B500000
    a[6][termios.VMIN] = 0
    a[6][termios.VTIME] = 0
    termios.tcsetattr(fd, termios.TCSANOW, a)
    return fd


def ask(fd, chip, wait=0.05):
    termios.tcflush(fd, termios.TCIOFLUSH)
    os.write(fd, packet(chip, TIMEOUT_QUERY))
    got, end = b'', time.monotonic() + wait
    while time.monotonic() < end:
        if select.select([fd], [], [], 0.005)[0]:
            got += os.read(fd, 64)
        if got.endswith(ANSWER):
            return True
    return False


def end_motor_program():
    """The motor program holds the port; it has given up on the board anyway."""
    subprocess.run(['pkill', '-TERM', '-x', 'ros2_control_no'], check=False)    # the name as the kernel keeps it
    for _ in range(50):
        if subprocess.run(['pgrep', '-x', 'ros2_control_no'], capture_output=True).returncode != 0:
            return
        time.sleep(0.1)
    subprocess.run(['pkill', '-KILL', '-x', 'ros2_control_no'], check=False)
    time.sleep(0.5)


def main():
    device = sys.argv[1]
    import rclpy
    from rclpy.executors import ExternalShutdownException
    from sensor_msgs.msg import JointState

    rclpy.init()
    node = rclpy.create_node('motor_recovery')
    log = node.get_logger()
    decision = Decision(time.monotonic())
    node.create_subscription(JointState, '/joint_states', lambda m: decision.data_seen(time.monotonic()), 10)
    asked = []
    signal.signal(signal.SIGUSR1, lambda *_: asked.append(True))
    try:
        while rclpy.ok() and not asked and not decision.board_lost(time.monotonic()):
            rclpy.spin_once(node, timeout_sec=0.5)
        if not rclpy.ok():
            return 0
        if decision.lost:
            log.error('no wheel data: the motor board (BrickPi) does not answer. '
                      'Waiting for its power to come back')
        else:
            decision.asked = True
            log.info('asked to start the motor programs again')
        end_motor_program()
        fd = open_port(device)
        told = time.monotonic()
        while rclpy.ok():
            ok = ask(fd, 1) and ask(fd, 2)
            if decision.answered(ok):
                break
            if time.monotonic() - told > 60.0:
                log.warn('still waiting for the motor board (check its battery and wiring)')
                told = time.monotonic()
            rclpy.spin_once(node, timeout_sec=1.0)
        os.close(fd)
        if not rclpy.ok():
            return 0
        log.info('the motor board answers: starting the motor programs again')
        return RESTART_MOTORS
    except (KeyboardInterrupt, ExternalShutdownException):
        return 0
    finally:
        try:
            node.destroy_node()
            rclpy.try_shutdown()
        except Exception:       # at Ctrl+C the context is shut down already; nothing is left to do
            pass


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    sys.exit(main())
