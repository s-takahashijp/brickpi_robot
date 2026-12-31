#!/usr/bin/env python3
"""Keep the sensor drivers running.

    sensor_watchdog.py NODE,TOPIC,TYPE [NODE,TOPIC,TYPE ...]
    sensor_watchdog.py urg_node2_front,/scan_front_raw,sensor_msgs/msg/LaserScan

The lidar and IMU drivers are lifecycle nodes: somebody has to configure and activate them. They give
up when the sensor is not there (no power yet, cable out), and once running they do not recover when
the sensor loses power or its cable for a moment. For each driver this node watches the sensor's topic and

  - configures and activates the driver, trying again every few seconds until the sensor answers;
  - ends a driver that is active but silent. The launch file starts it again (respawn=True), and the
    new one is configured from scratch: no state of the broken connection survives.
"""
import os
import signal
import sys
import time

import rclpy
from lifecycle_msgs.msg import Transition
from lifecycle_msgs.srv import ChangeState, GetState
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from rclpy.qos import QoSProfile, ReliabilityPolicy
from rosidl_runtime_py.utilities import get_message

RETRY = 5.0         # s between attempts to configure a driver whose sensor does not answer
SILENCE = 6.0       # s without data before an active driver is ended
ALIVE = 2.0         # s: data newer than this means the sensor works
NO_ANSWER = 30.0    # s without an answer from a driver that exists before it is ended
CALL_TIMEOUT = 20.0     # s for one request to a driver (connecting to an absent lidar takes seconds)
KILL_AFTER = 5.0    # s a driver gets to end by itself


def decide(state, silent_for, since_attempt, unanswered_for=0.0):
    """What to do about a driver whose data is missing.

    state: 'unconfigured', 'inactive', 'active', 'finalized', another label while it is changing,
           or None when the driver does not answer.
    silent_for: seconds since its last message, or since it was activated if that is later.
    since_attempt: seconds since it was last asked to configure.
    unanswered_for: seconds since it last answered at all.
    Returns 'configure', 'activate', 'restart' or None (wait).
    """
    if state == 'unconfigured':
        return 'configure' if since_attempt >= RETRY else None
    if state == 'inactive':
        return 'activate'
    if state == 'active':
        return 'restart' if silent_for >= SILENCE else None
    if state == 'finalized':
        return 'restart'        # nothing brings a finalized node back
    if state is None:
        return 'restart' if unanswered_for >= NO_ANSWER else None
    return None                 # in the middle of a change


def driver_pids(name, proc='/proc'):
    """Processes started as ROS node `name` (launch passes "-r __node:=name")."""
    wanted = ('__node:=' + name).encode()
    pids = []
    for entry in os.listdir(proc):
        if not entry.isdigit():
            continue
        try:
            with open(os.path.join(proc, entry, 'cmdline'), 'rb') as f:
                if wanted in f.read().split(b'\0'):
                    pids.append(int(entry))
        except OSError:
            pass                # ended meanwhile
    return pids


class Driver:
    def __init__(self, node, listener, name, topic, type_name):
        now = time.monotonic()
        self.name = name
        self.last_data = 0.0
        self.active_since = now
        self.last_attempt = 0.0
        self.last_answer = now
        self.busy_since = None      # a request to the driver is on its way
        self.pending = None         # (client, future) of that request
        self.reported = None        # 'up' or 'down': what the log last said
        self.get_state = node.create_client(GetState, f'/{name}/get_state')
        self.change_state = node.create_client(ChangeState, f'/{name}/change_state')
        # The sensors send 40 to 100 messages a second, and handling each one in Python would cost
        # a quarter of a processor core per sensor. So the subscription is on a node that nothing
        # spins: the newest message just waits in the middleware until heard() looks for it.
        newest = QoSProfile(depth=1, reliability=ReliabilityPolicy.BEST_EFFORT)
        self.subscription = listener.create_subscription(
            get_message(type_name), topic, lambda _: None, newest, raw=True)

    def heard(self):
        """True if a message arrived since the last call."""
        got = False
        handle = self.subscription.handle
        with handle:
            while handle.take_message(self.subscription.msg_type, True) is not None:
                got = True
        return got


class SensorWatchdog(Node):
    def __init__(self, specs):
        super().__init__('sensor_watchdog')
        # must not take this node's name from the launch file, and is never spun (see Driver)
        self.listener = rclpy.create_node(self.get_name() + '_listener', use_global_arguments=False)
        self.drivers = [Driver(self, self.listener, *spec.split(',')) for spec in specs]
        self.to_kill = []           # (time, pid): drivers that were asked to end
        self.create_timer(1.0, self.tick)

    # ------------------------------------------------------------------ once a second
    def tick(self):
        now = time.monotonic()
        for when, pid in [k for k in self.to_kill if k[0] <= now]:
            self.to_kill.remove((when, pid))
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass                # it ended by itself
        for driver in self.drivers:
            if driver.heard():
                driver.last_data = now
            self.check(driver, now)

    def check(self, d, now):
        if now - d.last_data < ALIVE:
            if d.reported != 'up':
                self.get_logger().info(f'{d.name}: data is arriving')
                d.reported = 'up'
            return
        if d.busy_since is not None:
            if now - d.busy_since < CALL_TIMEOUT:
                return
            d.pending[0].remove_pending_request(d.pending[1])    # the driver ended or hangs
            d.busy_since = d.pending = None
        if not d.get_state.service_is_ready():
            self.act(d, None, now)
            return
        self.request(d, d.get_state, GetState.Request(),
                     lambda result: self.act(d, result.current_state.label, time.monotonic()))

    def request(self, d, client, message, then):
        d.busy_since = time.monotonic()
        future = client.call_async(message)
        d.pending = (client, future)

        def done(f):
            if d.pending is None or d.pending[1] is not f:
                return              # given up on meanwhile
            d.busy_since = d.pending = None
            try:
                result = f.result()
            except Exception as e:  # the driver went away during the call
                self.get_logger().warning(f'{d.name}: {e}')
                return
            d.last_answer = time.monotonic()
            then(result)
        future.add_done_callback(done)

    def change(self, d, transition, then):
        request = ChangeState.Request(transition=Transition(id=transition))
        self.request(d, d.change_state, request, lambda result: then(result.success))

    # ------------------------------------------------------------------ what to do
    def act(self, d, state, now):
        action = decide(state, now - max(d.last_data, d.active_since), now - d.last_attempt,
                        now - d.last_answer)
        if action == 'configure':
            d.last_attempt = now
            self.change(d, Transition.TRANSITION_CONFIGURE, lambda ok: self.configured(d, ok))
        elif action == 'activate':
            self.change(d, Transition.TRANSITION_ACTIVATE, lambda ok: self.activated(d))
        elif action == 'restart':
            self.restart(d, state, now)

    def configured(self, d, ok):
        if ok:
            self.change(d, Transition.TRANSITION_ACTIVATE, lambda ok: self.activated(d))
        elif d.reported != 'down':
            self.get_logger().warning(
                f'{d.name}: the sensor does not answer (power? cable?); trying again every {RETRY:.0f} s')
            d.reported = 'down'

    def activated(self, d):
        d.active_since = time.monotonic()

    def restart(self, d, state, now):
        pids = driver_pids(d.name)
        d.active_since = d.last_answer = now        # the new driver gets its time
        if not pids:
            return                  # not running: launch is about to start it
        why = 'active but no data' if state == 'active' else f'state: {state or "no answer"}'
        self.get_logger().warning(f'{d.name}: {why}; restarting the driver')
        d.reported = 'down'
        for pid in pids:
            try:
                os.kill(pid, signal.SIGINT)
                self.to_kill.append((now + KILL_AFTER, pid))
            except ProcessLookupError:
                pass


def main():
    specs = rclpy.utilities.remove_ros_args(sys.argv)[1:]
    if not specs or any(len(spec.split(',')) != 3 for spec in specs):
        sys.exit(__doc__)
    rclpy.init()
    try:
        rclpy.spin(SensorWatchdog(specs))
    except (KeyboardInterrupt, ExternalShutdownException):
        pass


if __name__ == '__main__':
    main()
