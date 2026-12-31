"""The ROS side of the server: what the robot reports, speed commands, Nav2 goals.

One rclpy node, spun in its own thread. Everything here is safe to call from the gRPC threads.

Clocks: the robot stamps its data with its own clock, and this PC's clock may differ from it by any
amount. Robot stamps are therefore never compared with the PC's clock: "is this fresh?" is judged
against the newest stamp received, and everything sent is stamped with the robot's time as estimated
by robotclock.RobotClock. The same time goes out on /clock, and Cartographer and Nav2 on this PC run
on it (use_sim_time), so a PC whose clock is off does not disturb them.
"""
import math
import threading
import time

import numpy as np
import rclpy
from action_msgs.msg import GoalStatus
from action_msgs.srv import CancelGoal
from geometry_msgs.msg import PoseStamped, PoseWithCovarianceStamped, TwistStamped
from nav2_msgs.action import ComputePathToPose, NavigateToPose
from nav2_msgs.srv import ClearEntireCostmap, GetCostmap
from nav_msgs.msg import OccupancyGrid, Odometry, Path
from rclpy.action import ActionClient
from rclpy.callback_groups import ReentrantCallbackGroup
from rclpy.node import Node
from rclpy.qos import DurabilityPolicy, QoSProfile, ReliabilityPolicy, qos_profile_sensor_data
from rclpy.time import Time
from rosgraph_msgs.msg import Clock
from sensor_msgs.msg import Imu, LaserScan
from std_srvs.srv import Trigger
from tf2_msgs.msg import TFMessage
from tf2_ros import Buffer, TransformException, TransformListener

from . import geometry, mapimage
from .motorwatch import MotorWatch
from .robotclock import RobotClock
from .speedgate import SpeedGate

BASE_FRAME = 'base_footprint'
LATCHED = QoSProfile(depth=1, reliability=ReliabilityPolicy.RELIABLE,
                     durability=DurabilityPolicy.TRANSIENT_LOCAL)
MAX_LINEAR = 0.15       # m/s at full stick
MAX_ANGULAR = 1.0       # rad/s
DRIVE_TIMEOUT = 0.4     # s without a Drive call before the robot is stopped
CANCEL_WAIT = 3.0       # s to wait for Nav2 to confirm a cancelled goal (the robot is stopped before)
NAV_SPEED = '/cmd_vel_checked'      # where Nav2's speed commands end (config/nav2.yaml), see speedgate.py
SCAN_POINTS = 240       # per lidar, sent to the screen
REPLAY = '/replay'      # namespace of everything that belongs to a recording being replayed
CLOCK_PERIOD = 0.01     # s between two messages on /clock


def stamp_seconds(stamp):
    return stamp.sec + stamp.nanosec * 1e-9


class Robot(Node):
    def __init__(self):
        super().__init__('nav_server')
        group = ReentrantCallbackGroup()
        self._lock = threading.Lock()
        self.replay = False             # read the replayed recording instead of the live robot

        # ---- what arrives from the robot (live) and from a replay
        self._scans = {}                # (replay, side) -> LaserScan
        self._scan_times = []           # receive times (monotonic) of live front scans, for the rate
        self._delays = []               # (receive time, how late against the quickest) of live scans
        self._robot_time = 0.0          # newest stamp seen from the live robot
        self.robot_clock = RobotClock()
        self._replay_time = 0.0
        self._last_robot_data = 0.0     # monotonic time of the newest odometry from the robot
        self._last_scan = 0.0           # ... and of the newest live scan
        self._last_imu = 0.0            # ... and of the newest turn rate measurement
        self._motors = MotorWatch()     # wheel data against position estimates: does the motor board answer?
        self._speed = (0.0, 0.0)
        self._path = []
        self.on_map = None              # callback(grid, info, replay) for maps from Cartographer
        for side in ('front', 'rear'):
            self.create_subscription(LaserScan, f'/scan_{side}',
                                     lambda m, s=side: self._on_scan(m, False, s),
                                     qos_profile_sensor_data, callback_group=group)
            self.create_subscription(LaserScan, f'{REPLAY}/scan_{side}',
                                     lambda m, s=side: self._on_scan(m, True, s),
                                     qos_profile_sensor_data, callback_group=group)
        self.create_subscription(Odometry, '/odometry/filtered', self._on_odom, 10, callback_group=group)
        # only to know that the IMU works; raw: not decoded
        self.create_subscription(Imu, '/imu/data', self._on_imu, qos_profile_sensor_data,
                                 callback_group=group, raw=True)
        # only to know that the motors work (motorwatch.py); the same queue as the position estimate
        # above, which it is compared with
        self.create_subscription(Odometry, '/odom', self._on_wheels, 10, callback_group=group, raw=True)
        self.create_subscription(OccupancyGrid, '/map', lambda m: self._on_map(m, False), LATCHED,
                                 callback_group=group)
        self.create_subscription(OccupancyGrid, f'{REPLAY}/map', lambda m: self._on_map(m, True),
                                 LATCHED, callback_group=group)
        self.create_subscription(Path, '/plan', self._on_plan, 5, callback_group=group)
        self.create_subscription(Clock, f'{REPLAY}/clock', self._on_replay_clock, 5, callback_group=group)

        self.tf = Buffer()
        self._tf_listener = TransformListener(self.tf, self)
        self.replay_tf = Buffer()       # filled by hand: a second listener cannot use other topics
        self.create_subscription(TFMessage, f'{REPLAY}/tf', lambda m: self._on_replay_tf(m, False),
                                 100, callback_group=group)
        self.create_subscription(TFMessage, f'{REPLAY}/tf_static', lambda m: self._on_replay_tf(m, True),
                                 QoSProfile(depth=100, reliability=ReliabilityPolicy.RELIABLE,
                                            durability=DurabilityPolicy.TRANSIENT_LOCAL),
                                 callback_group=group)

        # ---- what goes to the robot and to Nav2
        self._cmd_pub = self.create_publisher(TwistStamped, '/cmd_vel', 10)
        self._gate = SpeedGate()        # Nav2's commands pass only during a trip of this server
        self.create_subscription(TwistStamped, NAV_SPEED, self._on_nav_speed, 1, callback_group=group)
        self._follow_cancel = self.create_client(CancelGoal, '/follow_path/_action/cancel_goal',
                                                 callback_group=group)
        self._initial_pose_pub = self.create_publisher(PoseWithCovarianceStamped, '/initialpose', 5)
        self._map_pubs = None           # (/map, /map_keepout) while navigating
        self._navigate = ActionClient(self, NavigateToPose, 'navigate_to_pose', callback_group=group)
        self._planner = ActionClient(self, ComputePathToPose, 'compute_path_to_pose', callback_group=group)
        self._nav_active = self.create_client(Trigger, '/lifecycle_manager_navigation/is_active',
                                              callback_group=group)

        # ---- manual driving
        self._drive = (0.0, 0.0)
        self._drive_time = 0.0          # monotonic time of the last Drive call
        self._driving = False
        self.create_timer(0.05, self._drive_tick, callback_group=group)

        # ---- the robot's time for Cartographer and Nav2 on this PC (its own thread: a steady beat)
        self._clock_pub = self.create_publisher(
            Clock, '/clock', QoSProfile(depth=1, reliability=ReliabilityPolicy.BEST_EFFORT))
        self._clock_stop = threading.Event()
        threading.Thread(target=self._publish_clock, name='clock', daemon=True).start()

    # ------------------------------------------------------------------ incoming data
    def _on_scan(self, msg, replay, side):
        now = time.monotonic()
        with self._lock:
            self._scans[(replay, side)] = msg
            if replay:
                return
            stamp = stamp_seconds(msg.header.stamp)
            self._robot_time = max(self._robot_time, stamp)
            self._last_scan = now
            self._delays.append((now, self.robot_clock.seen(stamp, now)))
            if side == 'front':
                self._scan_times.append(now)
            self._scan_times = [t for t in self._scan_times if t > now - 2.0]
            self._delays = [d for d in self._delays if d[0] > now - 2.0]

    def robot_now(self):
        """The robot's clock as well as it is known here, in seconds (see robotclock.py)."""
        return self.robot_clock.now()

    def stamp_now(self):
        return Time(nanoseconds=int(self.robot_now() * 1e9)).to_msg()

    def _publish_clock(self):
        """The robot's time for the programs on this PC that work with the robot's data."""
        msg, told = Clock(), False
        while not self._clock_stop.wait(CLOCK_PERIOD):
            msg.clock = self.stamp_now()
            try:
                self._clock_pub.publish(msg)
            except Exception:               # the node is going away
                return
            if not told and self.robot_clock.known():
                told = True
                self.get_logger().info("robot's clock: %+.2f s against this PC's clock (harmless: "
                                       'everything here follows the robot)' % (self.robot_now() - time.time()))

    def destroy_node(self):
        self._clock_stop.set()
        return super().destroy_node()

    def _on_odom(self, msg):
        now = time.monotonic()
        stamp = stamp_seconds(msg.header.stamp)
        self.robot_clock.seen(stamp, now)
        with self._lock:
            self._speed = (msg.twist.twist.linear.x, msg.twist.twist.angular.z)
            self._robot_time = max(self._robot_time, stamp)
            self._last_robot_data = now
        self._motors.estimate_seen(now)

    def _on_imu(self, _):
        self._last_imu = time.monotonic()

    def _on_wheels(self, _):
        self._motors.wheels_seen(time.monotonic())

    def _on_map(self, msg, replay):
        if self.on_map and replay == self.replay:
            grid, info = mapimage.grid_from_msg(msg)
            self.on_map(grid, info, replay)

    def _on_plan(self, msg):
        points = [(p.pose.position.x, p.pose.position.y) for p in msg.poses]
        step = max(1, len(points) // 150)
        with self._lock:
            self._path = points[::step] + (points[-1:] if (len(points) - 1) % step else [])

    def _on_replay_clock(self, msg):
        self._replay_time = stamp_seconds(msg.clock)

    def _on_replay_tf(self, msg, static):
        for transform in msg.transforms:
            if static:
                self.replay_tf.set_transform_static(transform, 'replay')
            else:
                self.replay_tf.set_transform(transform, 'replay')

    # ------------------------------------------------------------------ state for the screen
    def online(self):
        """The robot's own programs are reachable (its position estimate is arriving)."""
        return time.monotonic() - self._last_robot_data < 1.0

    def lidar_ok(self):
        return time.monotonic() - self._last_scan < 1.0

    def imu_ok(self):
        return time.monotonic() - self._last_imu < 1.0

    def motors_ok(self):
        """The robot's motor program runs and its board answers (see motorwatch.py)."""
        return self._motors.ok()

    def data_ages(self):
        """Seconds since the newest position estimate and the newest wheel data came, and since the
        robot came into reach."""
        return self._motors.ages(time.monotonic())

    def link(self):
        """(lidar messages per second arriving, how much later than usual the newest came, seconds)."""
        recent = time.monotonic() - 2.0     # counted here as well: when the scans stop, nothing prunes the lists
        with self._lock:
            rate = sum(1 for at in self._scan_times if at > recent) / 2.0
            delay = min((d for at, d in self._delays if at > recent), default=0.0)
        return rate, delay

    def speed(self):
        return self._speed

    def path(self):
        with self._lock:
            return list(self._path)

    def clear_path(self):
        with self._lock:
            self._path = []

    def replay_time(self):
        return self._replay_time

    def reset_replay(self):
        self.replay_tf.clear()
        self._replay_time = 0.0
        with self._lock:
            self._scans = {k: v for k, v in self._scans.items() if not k[0]}

    def _lookup(self, target, source):
        """(x, y, yaw, stamp) of `source` in `target` from the newest transforms, or None."""
        buffer = self.replay_tf if self.replay else self.tf
        try:
            t = buffer.lookup_transform(target, source, Time())
        except TransformException:
            return None
        tr = t.transform
        return (tr.translation.x, tr.translation.y, geometry.yaw_from_quaternion(tr.rotation),
                stamp_seconds(t.header.stamp))

    def map_pose(self):
        """Robot pose (x, y, yaw) on the map, or None when the map position is unknown or stale."""
        # map -> odom is what Cartographer / AMCL publish; it must be recent in robot time, because a
        # transform left over from an earlier mode stays in the buffer forever.
        map_odom = self._lookup('map', 'odom')
        reference = self._replay_time if self.replay else self._robot_time
        if map_odom is None or reference - map_odom[3] > 3.0:
            return None
        pose = self._lookup('map', BASE_FRAME)
        return None if pose is None else pose[:3]

    def scan_points(self, frame='map', every=None):
        """Lidar points of both lidars as a flat float32 array x0, y0, x1, ...

        In the map frame, thinned out for the screen; or in `frame` (the robot's own, to compare what it
        sees with a map) with every `every`-th beam.
        """
        if frame == 'map' and self.map_pose() is None:
            return np.zeros(0, dtype=np.float32)
        with self._lock:
            scans = [s for (replay, _), s in self._scans.items() if replay == self.replay]
        out = []
        for scan in scans:
            mount = self._lookup(frame, scan.header.frame_id)
            if mount is None:
                continue
            ranges = np.asarray(scan.ranges, dtype=np.float32)
            angles = scan.angle_min + np.arange(ranges.size, dtype=np.float32) * scan.angle_increment
            step = every or max(1, ranges.size // SCAN_POINTS)
            ranges, angles = ranges[::step], angles[::step]
            ok = np.isfinite(ranges) & (ranges >= max(scan.range_min, 0.12)) & (ranges <= scan.range_max)
            a = angles[ok] + mount[2]
            out.append(np.stack([mount[0] + ranges[ok] * np.cos(a), mount[1] + ranges[ok] * np.sin(a)], 1))
        if not out:
            return np.zeros(0, dtype=np.float32)
        return np.concatenate(out).astype(np.float32).ravel()

    # ------------------------------------------------------------------ manual driving
    def drive(self, linear, angular):
        """Speed command from the stick, m/s and rad/s; must be repeated to keep moving."""
        self._drive = (max(-MAX_LINEAR, min(MAX_LINEAR, linear)),
                       max(-MAX_ANGULAR, min(MAX_ANGULAR, angular)))
        self._drive_time = time.monotonic()
        self._driving = True
        self._gate.close()              # the stick goes first; Nav2 is not passed on any more

    def stop(self):
        """Zero speed now and for the next half second, and nothing from Nav2 until the next trip."""
        self._drive = (0.0, 0.0)
        self._driving = False
        self._gate.stop(time.monotonic())
        self._publish_speed(0.0, 0.0)

    def _on_nav_speed(self, msg):
        """A speed command from Nav2 (after its collision monitor): on to the robot during a trip only."""
        if self._gate.passes(time.monotonic()) and not self._driving:
            self._cmd_pub.publish(msg)  # as it is: its stamp tells the robot how old it is

    def _cancel_path_following(self):
        """Have Nav2's path follower drop whatever it still follows, also a goal nobody waits for.

        Only between trips: during one, Nav2's behaviour tree takes a follower cancelled by somebody
        else for one that has arrived, and reports the trip as done.
        """
        if not self._follow_cancel.service_is_ready():
            return
        request = CancelGoal.Request()  # no goal id: every goal accepted up to the stamp
        request.goal_info.stamp = Time(nanoseconds=int((self.robot_now() - 0.05) * 1e9)).to_msg()
        self._follow_cancel.call_async(request)

    def _drive_tick(self):
        now = time.monotonic()
        if self._gate.stopping(now):
            self._publish_speed(0.0, 0.0)
        elif self._driving:
            if now - self._drive_time > DRIVE_TIMEOUT:
                self._driving = False           # the stick was released or the browser went away
                self._publish_speed(0.0, 0.0)
            else:
                self._publish_speed(*self._drive)
        # otherwise stay silent: _on_nav_speed passes Nav2's commands on during a trip

    def _publish_speed(self, linear, angular):
        # The robot ignores a command that is older than half a second by its own clock. Stamped
        # with this PC's clock, a PC running behind would never move the robot, and one running
        # ahead would keep it moving that much longer after the link broke.
        msg = TwistStamped()
        msg.header.stamp = self.stamp_now()
        msg.header.frame_id = BASE_FRAME
        msg.twist.linear.x = float(linear)
        msg.twist.angular.z = float(angular)
        self._cmd_pub.publish(msg)

    # ------------------------------------------------------------------ maps for Nav2
    def publish_maps(self, base_grid, keep_out_grid, info):
        """Latch /map (as built: AMCL, and the walls for planning) and /map_keepout (furniture and no-go areas)."""
        if self._map_pubs is None:
            self._map_pubs = (self.create_publisher(OccupancyGrid, '/map', LATCHED),
                              self.create_publisher(OccupancyGrid, '/map_keepout', LATCHED))
        for pub, grid in zip(self._map_pubs, (base_grid, keep_out_grid)):
            if grid is not None:
                pub.publish(self._grid_msg(grid, info))

    def unpublish_maps(self):
        if self._map_pubs is not None:
            for pub in self._map_pubs:
                self.destroy_publisher(pub)
            self._map_pubs = None

    def _grid_msg(self, grid, info):
        msg = OccupancyGrid()
        msg.header.frame_id = 'map'
        msg.header.stamp = self.stamp_now()
        msg.info.resolution = float(info.resolution)
        msg.info.width, msg.info.height = int(info.width), int(info.height)
        msg.info.origin.position.x, msg.info.origin.position.y = float(info.origin_x), float(info.origin_y)
        msg.info.origin.orientation.w = 1.0
        msg.data = grid.astype(np.int8).ravel().tolist()
        return msg

    # ------------------------------------------------------------------ Nav2
    def _wait(self, future, timeout):
        done = threading.Event()
        future.add_done_callback(lambda _: done.set())
        return future.result() if done.wait(timeout) else None

    def navigation_active(self):
        """True when Nav2's lifecycle manager reports that every node is active."""
        if not self._nav_active.service_is_ready():
            return False
        result = self._wait(self._nav_active.call_async(Trigger.Request()), 3.0)
        return bool(result and result.success)

    def call_service(self, srv_type, name, request, timeout):
        """Call a service once; returns the response or None (not available / no answer in time)."""
        client = self.create_client(srv_type, name)
        try:
            if not client.wait_for_service(timeout_sec=min(timeout, 3.0)):
                return None
            return self._wait(client.call_async(request), timeout)
        finally:
            self.destroy_client(client)

    def set_initial_pose(self, x, y, yaw, spread=(0.15, math.radians(15))):
        """Tell AMCL where the robot is; `spread` = how far off that may be (metres, radians)."""
        msg = PoseWithCovarianceStamped()
        msg.header.frame_id = 'map'
        msg.header.stamp = self.stamp_now()
        msg.pose.pose.position.x, msg.pose.pose.position.y = float(x), float(y)
        q = geometry.quaternion_from_yaw(yaw)
        o = msg.pose.pose.orientation
        o.x, o.y, o.z, o.w = q
        cov = [0.0] * 36
        cov[0] = cov[7] = spread[0] ** 2
        cov[35] = spread[1] ** 2
        msg.pose.covariance = cov
        self._initial_pose_pub.publish(msg)

    def clear_costmaps(self):
        """Forget what the lidars marked so far (it was marked for another position of the robot)."""
        for name in ('/global_costmap/clear_entirely_global_costmap', '/local_costmap/clear_entirely_local_costmap'):
            self.call_service(ClearEntireCostmap, name, ClearEntireCostmap.Request(), 2.0)

    def planning_costs(self):
        """The map Nav2's planner works on right now, as (costs, resolution, origin x, origin y): one cost
        per cell, in rows from the lowest y - 0 free .. 252, 253 too near something, 254 something in it,
        255 unknown. None when Nav2 gives no answer."""
        result = self.call_service(GetCostmap, '/global_costmap/get_costmap', GetCostmap.Request(), 2.0)
        if result is None:
            return None
        meta = result.map.metadata
        if not meta.size_x or len(result.map.data) != meta.size_x * meta.size_y:
            return None
        costs = np.asarray(result.map.data, dtype=np.uint8).reshape(meta.size_y, meta.size_x)
        return costs, float(meta.resolution), meta.origin.position.x, meta.origin.position.y

    @staticmethod
    def _map_pose_msg(x, y, yaw):
        pose = PoseStamped()
        pose.header.frame_id = 'map'            # stamp stays zero: "wherever the map is now"
        pose.pose.position.x, pose.pose.position.y = float(x), float(y)
        o = pose.pose.orientation
        o.x, o.y, o.z, o.w = geometry.quaternion_from_yaw(yaw)
        return pose

    def has_path(self, x, y, yaw):
        """Ask the planner for a way from where the robot is to (x, y), without driving.

        True: there is one. False: the planner says there is none. None: it could not be asked or
        failed for another reason; then Nav2 has to find out by trying.
        """
        if not self._planner.wait_for_server(timeout_sec=1.0):
            return None
        goal = ComputePathToPose.Goal()
        goal.goal = self._map_pose_msg(x, y, yaw)
        goal.planner_id = 'GridBased'
        goal.use_start = False                  # from the robot's own position
        handle = self._wait(self._planner.send_goal_async(goal), 3.0)
        if handle is None or not handle.accepted:
            return None
        answer = self._wait(handle.get_result_async(), 5.0)
        if answer is None:
            return None
        if answer.status == GoalStatus.STATUS_SUCCEEDED and answer.result.path.poses:
            return True
        result = ComputePathToPose.Result
        no_way = (result.NO_VALID_PATH, result.GOAL_OCCUPIED, result.GOAL_OUTSIDE_MAP,
                  result.START_OCCUPIED, result.START_OUTSIDE_MAP)
        return False if answer.result.error_code in no_way else None

    def send_goal(self, x, y, yaw, on_feedback):
        """Start NavigateToPose; returns a goal handle, or None when Nav2 refused or did not answer."""
        if not self._navigate.wait_for_server(timeout_sec=3.0):
            return None
        goal = NavigateToPose.Goal()
        goal.pose = self._map_pose_msg(x, y, yaw)
        self._cancel_path_following()   # nothing left over from an earlier trip may speak for this one
        handle = self._wait(self._navigate.send_goal_async(
            goal, feedback_callback=lambda fb: on_feedback(fb.feedback)), 5.0)
        if handle is None or not handle.accepted:
            return None
        self._gate.open()
        return handle

    def goal_result(self, handle, poll, timeout=None):
        """Wait for a goal to end. poll() is called every 0.1 s; returning True cancels the goal.

        Returns 'succeeded', 'canceled' or 'failed'.
        """
        future = handle.get_result_async()
        done = threading.Event()
        future.add_done_callback(lambda _: done.set())
        canceled, give_up, result = False, 0.0, 'canceled'
        deadline = None if timeout is None else time.monotonic() + timeout
        try:
            while not done.wait(0.1):
                if canceled:
                    if time.monotonic() > give_up:
                        return result           # Nav2 does not answer; the robot was stopped at the cancel
                elif poll() or (deadline and time.monotonic() > deadline):
                    self._end_trip()            # at once: Nav2 may take its time to wind down
                    handle.cancel_goal_async()
                    canceled, give_up = True, time.monotonic() + CANCEL_WAIT
            status = future.result().status
            if not canceled:                    # a trip that was cancelled is cancelled, whatever Nav2 calls it
                if status == GoalStatus.STATUS_SUCCEEDED:
                    result = 'succeeded'
                elif status != GoalStatus.STATUS_CANCELED:
                    result = 'failed'
            return result
        finally:
            self._end_trip()
            if result != 'succeeded':
                self._cancel_path_following()

    def _end_trip(self):
        """Nothing more from Nav2 to the robot, and the robot at rest unless the stick has it.

        The zero speed is said here: what Nav2 itself still sends to slow down comes after its
        result and is not passed on any more (the robot would turn on for half a second).
        """
        was_open = self._gate.passes(time.monotonic())
        self._gate.close()
        if was_open and not self._driving:
            self._publish_speed(0.0, 0.0)


def spin_in_thread(node):
    """Spin `node` on a multi-threaded executor in a daemon thread; returns the executor."""
    executor = rclpy.executors.MultiThreadedExecutor(num_threads=4)
    executor.add_node(node)
    threading.Thread(target=executor.spin, name='ros', daemon=True).start()
    return executor
