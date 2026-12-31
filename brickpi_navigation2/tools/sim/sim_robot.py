#!/usr/bin/env python3
"""A stand-in for the robot, for testing navigation on this PC without moving the real one.

It answers /cmd_vel the way the real robot was measured to on 2026-12-30 (commands of a test
drive against the gyro and the wheel speeds recorded at the same time):
  straight:      follows after 0.2 s, acceleration limited to 0.2 m/s^2
  steering:      while rolling, a change of turn rate takes effect 1.0 s late
  on the spot:   a turn starts 0.5-1.6 s late, overshoots its rate for about a second,
                 and stops within a quarter of a second
  commands:      ignored when their stamp is older than 0.5 s by the robot's own clock,
                 which runs 0.735 s behind this PC's, as the real one did
The two lidars see the saved map (ray casting), with the real mounting, masks and frame names.

Run it on DDS in a domain of its own: the real robot is reached through Zenoh only, so nothing
published here can get to it.
"""
import argparse
import collections
import math
import os
import random
import threading
import time

import numpy as np
import rclpy
import yaml
from geometry_msgs.msg import Point, TransformStamped, TwistStamped
from nav_msgs.msg import Odometry
from rclpy.node import Node
from rclpy.qos import DurabilityPolicy, QoSProfile, ReliabilityPolicy, qos_profile_sensor_data
from sensor_msgs.msg import Imu, LaserScan
from tf2_msgs.msg import TFMessage

CLOCK_OFFSET = -0.735           # robot clock minus PC clock
STEER_DELAY = 1.0               # s, while rolling
BEAMS, ANGLE_MIN = 361, -2.3562
ANGLE_INC = -2 * ANGLE_MIN / (BEAMS - 1)
MOUNTS = {'front': (0.020, 0.0, 0.0), 'rear': (-0.140, 0.0, math.pi)}
MASKS = {'front': [(115, 136), (-136, -119)], 'rear': [(113, 136), (-136, -104)]}


def load_map(folder):
    info = yaml.safe_load(open(os.path.join(folder, 'map.yaml')))
    raw = open(os.path.join(folder, info['image']), 'rb').read()
    parts, pos = [], 0
    while len(parts) < 4:                       # P5, width, height, maxval
        while raw[pos:pos + 1].isspace():
            pos += 1
        if raw[pos:pos + 1] == b'#':
            pos = raw.index(b'\n', pos) + 1
            continue
        end = pos
        while not raw[end:end + 1].isspace():
            end += 1
        parts.append(raw[pos:end])
        pos = end
    w, h = int(parts[1]), int(parts[2])
    img = np.flipud(np.frombuffer(raw, dtype=np.uint8, count=w * h, offset=pos + 1).reshape(h, w))
    return img < 90, float(info['resolution']), float(info['origin'][0]), float(info['origin'][1])


class Lidars:
    def __init__(self, occ, res, ox, oy, rng):
        self.occ, self.res, self.ox, self.oy, self.rng = occ, res, ox, oy, rng
        self.r = np.arange(0.03, 8.0, 0.03)
        self.angles = ANGLE_MIN + ANGLE_INC * np.arange(BEAMS)
        deg = np.degrees(self.angles)
        self.masks = {s: np.any([(deg >= a) & (deg <= b) for a, b in m], axis=0) for s, m in MASKS.items()}

    def scan(self, side, x, y, yaw):
        mx, my, myaw = MOUNTS[side]
        lx = x + math.cos(yaw) * mx - math.sin(yaw) * my
        ly = y + math.sin(yaw) * mx + math.cos(yaw) * my
        a = yaw + myaw + self.angles
        i = ((lx + np.cos(a)[:, None] * self.r[None, :] - self.ox) / self.res).astype(np.int32)
        j = ((ly + np.sin(a)[:, None] * self.r[None, :] - self.oy) / self.res).astype(np.int32)
        ok = (i >= 0) & (i < self.occ.shape[1]) & (j >= 0) & (j < self.occ.shape[0])
        hit = np.zeros(i.shape, dtype=bool)
        hit[ok] = self.occ[j[ok], i[ok]]
        first = hit.argmax(axis=1)
        ranges = np.where(hit.any(axis=1), self.r[first] + self.rng.normal(0.0, 0.008, BEAMS), np.inf)
        ranges[self.masks[side]] = np.nan
        return ranges.astype(np.float32)


class Robot:
    """The measured behaviour, stepped at 100 Hz."""

    def __init__(self, x, y, yaw, seed):
        self.lock = threading.Lock()
        self.rnd = random.Random(seed)
        self.x, self.y, self.yaw, self.v, self.w = x, y, yaw, 0.0, 0.0
        self.ox = self.oy = self.oyaw = 0.0
        self.v_ref = self.w_ref = 0.0
        self.hist = collections.deque()             # (t, v_ref, w_ref) after the controller's limits
        self.cmd, self.cmd_stamp = (0.0, 0.0), -1e18
        self.accepted = self.rejected = 0
        self.rolling, self.roll_since, self.wobble = False, -1e9, 1.0
        self.spin, self.spin_wait, self.spin_need, self.spin_dir, self.spin_t0, self.boost = 'rest', 0.0, 1.0, 1.0, 0.0, 1.0

    def command(self, v, w, stamp, now):
        with self.lock:
            if now - stamp > 0.5:
                self.rejected += 1
            else:
                self.cmd, self.cmd_stamp = (v, w), stamp
                self.accepted += 1

    def past(self, t):
        for ht, v, w in reversed(self.hist):
            if ht <= t:
                return v, w
        return 0.0, 0.0

    def step(self, t, dt, now):
        with self.lock:
            v_cmd, w_cmd = self.cmd if now - self.cmd_stamp <= 0.5 else (0.0, 0.0)
            speeding_up = abs(v_cmd) > abs(self.v_ref) and v_cmd * self.v_ref >= 0
            lim = (0.2 if speeding_up else 0.8) * dt
            self.v_ref += max(-lim, min(lim, v_cmd - self.v_ref))
            self.w_ref += max(-3.0 * dt, min(3.0 * dt, w_cmd - self.w_ref))
            self.hist.append((t, self.v_ref, self.w_ref))
            while self.hist[0][0] < t - 3.0:
                self.hist.popleft()

            v_t = self.past(t - 0.2)[0]
            self.v += (v_t - self.v) * dt / (0.05 + dt)
            rolling = abs(v_t) > 0.02 or abs(self.v) > 0.02
            if rolling and not self.rolling:
                self.roll_since, self.wobble = t, self.rnd.choice((-1.0, 1.0))
            if rolling:
                # Steering arrives late; what was commanded before the wheels rolled does not count.
                late = t - STEER_DELAY
                w_d = self.past(late)[1] if late >= self.roll_since else 0.0
                age = t - self.roll_since       # the start wobble: about 5 deg out and back
                wob = self.wobble * (0.25 if 0.2 <= age < 0.55 else (-0.125 if 0.55 <= age < 1.25 else 0.0))
                self.w += (0.9 * w_d + wob - self.w) * dt / (0.15 + dt)
                self.spin, self.spin_wait = ('turning' if abs(self.w) > 0.05 else 'rest'), 0.0
            else:
                w_now = self.past(t - 0.1)[1]
                if self.spin == 'rest':
                    self.w += (0.0 - self.w) * dt / (0.08 + dt)
                    if abs(w_now) >= 0.15:                      # weaker commands do not move it
                        if self.spin_wait == 0.0 or w_now * self.spin_dir < 0:
                            self.spin_need = self.rnd.uniform(0.5, 1.6)
                            self.spin_dir, self.spin_wait = math.copysign(1.0, w_now), 1e-9
                        self.spin_wait += dt * min(1.0, abs(w_now) / 0.4)   # a weak command builds up torque slowly
                        if self.spin_wait >= self.spin_need:
                            self.spin, self.spin_t0, self.boost = 'turning', t, self.rnd.uniform(1.2, 2.4)
                    else:
                        self.spin_wait = 0.0
                elif abs(w_now) < 0.05 or w_now * self.w < -1e-4:
                    self.w += (0.0 - self.w) * dt / (0.08 + dt)
                    if abs(self.w) < 0.02:
                        self.spin, self.spin_wait = 'rest', 0.0
                else:
                    gain = 1.0 + (self.boost - 1.0) * math.exp(-(t - self.spin_t0) / 0.8)
                    self.w += (gain * w_now - self.w) * dt / (0.15 + dt)
            self.rolling = rolling

            self.yaw += self.w * dt
            self.x += self.v * math.cos(self.yaw) * dt
            self.y += self.v * math.sin(self.yaw) * dt
            self.oyaw += 1.004 * self.w * dt            # odometry: slightly off, as real odometry is
            self.ox += 1.01 * self.v * math.cos(self.oyaw) * dt
            self.oy += 1.01 * self.v * math.sin(self.oyaw) * dt

    def state(self):
        with self.lock:
            return dict(x=self.x, y=self.y, yaw=self.yaw, v=self.v, w=self.w, ox=self.ox, oy=self.oy,
                        oyaw=self.oyaw, cmd=self.cmd, accepted=self.accepted, rejected=self.rejected,
                        spin=self.spin, rolling=self.rolling)


def stamp_of(t):
    from builtin_interfaces.msg import Time
    return Time(sec=int(t), nanosec=int((t - int(t)) * 1e9))


def quat(yaw):
    return math.sin(yaw / 2), math.cos(yaw / 2)


class SimRobot(Node):
    def __init__(self, args):
        super().__init__('sim_robot')
        occ, res, ox, oy = load_map(args.map)
        self.nprng = np.random.default_rng(args.seed)
        self.lidars = Lidars(occ, res, ox, oy, self.nprng)
        self.robot = Robot(args.x, args.y, args.yaw, args.seed)
        self.track = open(args.track, 'w', buffering=1)
        self.track.write('t,x,y,yaw,v,w,ox,oy,oyaw,v_cmd,w_cmd,accepted,rejected,spin,rolling\n')
        self.create_subscription(TwistStamped, '/cmd_vel', self.on_cmd, 10)
        self.base_occ, self.grid = occ, (res, ox, oy)
        self.create_subscription(Point, '/sim/box', self.on_box, 5)
        self.create_subscription(Point, '/sim/carry', self.on_carry, 5)
        self.create_subscription(Point, '/sim/gone', self.on_gone, 5)
        self.create_subscription(Point, '/sim/motors', self.on_motors, 5)
        self.motors = True              # False: the motor board is silent (see on_motors)
        self.odom_pub = self.create_publisher(Odometry, '/odometry/filtered', 10)
        self.wheel_pub = self.create_publisher(Odometry, '/odom', 10)
        self.tf_pub = self.create_publisher(TFMessage, '/tf', 100)
        self.static_pub = self.create_publisher(TFMessage, '/tf_static', QoSProfile(
            depth=1, reliability=ReliabilityPolicy.RELIABLE, durability=DurabilityPolicy.TRANSIENT_LOCAL))
        self.scan_pubs = {s: self.create_publisher(LaserScan, f'/scan_{s}', qos_profile_sensor_data) for s in MOUNTS}
        self.imu_pub = self.create_publisher(Imu, '/imu/data', qos_profile_sensor_data)
        self.publish_static()
        self.create_timer(0.05, self.publish_odom)
        self.create_timer(0.05, self.publish_scans)
        self.create_timer(0.02, self.publish_imu)
        self.running = True
        threading.Thread(target=self.run_dynamics, daemon=True).start()

    @staticmethod
    def now():
        return time.time() + CLOCK_OFFSET

    def on_cmd(self, msg):
        if not self.motors:
            return
        s = msg.header.stamp.sec + msg.header.stamp.nanosec * 1e-9
        self.robot.command(msg.twist.linear.x, msg.twist.angular.z, s if s > 0 else self.now(), self.now())

    def on_motors(self, m):
        """x <= 0: the motor board stops answering, as with its battery off: the wheels are let go, their
        odometry (/odom) stops, and the position estimate goes on from the IMU alone. x > 0: it is back."""
        self.motors = m.x > 0
        if not self.motors:
            self.robot.command(0.0, 0.0, self.now(), self.now())
        self.get_logger().info('motor board ' + ('answers again' if self.motors else 'silent'))

    def on_box(self, m):
        """Something that is not on the map: a square at (x, y) with half-size z; z <= 0 takes it away."""
        res, ox, oy = self.grid
        occ = self.base_occ.copy()
        if m.z > 0:
            i0, i1 = int((m.x - m.z - ox) / res), int((m.x + m.z - ox) / res) + 1
            j0, j1 = int((m.y - m.z - oy) / res), int((m.y + m.z - oy) / res) + 1
            occ[max(j0, 0):j1, max(i0, 0):i1] = True
        self.lidars.occ = occ
        self.get_logger().info(f'box: ({m.x:.2f}, {m.y:.2f}) half-size {m.z:.2f}')

    def on_gone(self, m):
        """Something that is on the map is not there any more: the square at (x, y) with half-size z."""
        res, ox, oy = self.grid
        i0, i1 = int((m.x - m.z - ox) / res), int((m.x + m.z - ox) / res) + 1
        j0, j1 = int((m.y - m.z - oy) / res), int((m.y + m.z - oy) / res) + 1
        self.base_occ = self.base_occ.copy()
        self.base_occ[max(j0, 0):j1, max(i0, 0):i1] = False
        self.lidars.occ = self.base_occ
        self.get_logger().info(f'gone: ({m.x:.2f}, {m.y:.2f}) half-size {m.z:.2f}')

    def on_carry(self, m):
        """Somebody lifts the robot and puts it down at (x, y) facing z radians; its odometry knows nothing of it."""
        with self.robot.lock:
            self.robot.x, self.robot.y, self.robot.yaw = m.x, m.y, m.z
        self.get_logger().info(f'carried to ({m.x:.2f}, {m.y:.2f}), {math.degrees(m.z):.0f} deg')

    def run_dynamics(self):
        last, n = time.monotonic(), 0
        while self.running:
            time.sleep(0.01)
            t = time.monotonic()
            self.robot.step(t, min(t - last, 0.05), self.now())
            last, n = t, n + 1
            if n % 5 == 0:
                s = self.robot.state()
                self.track.write(f"{time.time():.3f},{s['x']:.4f},{s['y']:.4f},{s['yaw']:.4f},{s['v']:.4f},{s['w']:.4f},"
                                 f"{s['ox']:.4f},{s['oy']:.4f},{s['oyaw']:.4f},{s['cmd'][0]:.4f},{s['cmd'][1]:.4f},"
                                 f"{s['accepted']},{s['rejected']},{s['spin']},{int(s['rolling'])}\n")

    def transform(self, parent, child, x, y, z, yaw, stamp):
        t = TransformStamped()
        t.header.stamp, t.header.frame_id, t.child_frame_id = stamp, parent, child
        t.transform.translation.x, t.transform.translation.y, t.transform.translation.z = x, y, z
        t.transform.rotation.z, t.transform.rotation.w = quat(yaw)
        return t

    def publish_static(self):
        stamp = stamp_of(self.now())
        self.static_pub.publish(TFMessage(transforms=[
            self.transform('base_footprint', 'base_link', 0.0, 0.0, 0.0, 0.0, stamp),
            self.transform('base_link', 'front_laser_link', 0.020, 0.0, 0.1215, 0.0, stamp),
            self.transform('base_link', 'rear_laser_link', -0.140, 0.0, 0.1215, math.pi, stamp),
            self.transform('base_link', 'imu_link', -0.060, 0.0, 0.235, 0.0, stamp)]))

    def publish_odom(self):
        s, stamp = self.robot.state(), stamp_of(self.now() - 0.02)
        m = Odometry()
        m.header.stamp, m.header.frame_id, m.child_frame_id = stamp, 'odom', 'base_footprint'
        m.pose.pose.position.x, m.pose.pose.position.y = s['ox'], s['oy']
        m.pose.pose.orientation.z, m.pose.pose.orientation.w = quat(s['oyaw'])
        m.twist.twist.linear.x = s['v'] + float(self.nprng.normal(0, 0.003))
        m.twist.twist.angular.z = s['w'] + float(self.nprng.normal(0, 0.03))
        self.odom_pub.publish(m)
        if self.motors:
            self.wheel_pub.publish(m)       # the wheels' own odometry; here nobody reads what is in it
        self.tf_pub.publish(TFMessage(transforms=[
            self.transform('odom', 'base_footprint', s['ox'], s['oy'], 0.0, s['oyaw'], stamp)]))

    def publish_scans(self):
        s, stamp = self.robot.state(), stamp_of(self.now() - 0.025)
        for side, pub in self.scan_pubs.items():
            m = LaserScan()
            m.header.stamp, m.header.frame_id = stamp, f'{side}_laser_link'
            m.angle_min, m.angle_max, m.angle_increment = ANGLE_MIN, -ANGLE_MIN, ANGLE_INC
            m.time_increment, m.scan_time, m.range_min, m.range_max = 0.0, 0.025, 0.02, 60.0
            m.ranges = self.lidars.scan(side, s['x'], s['y'], s['yaw']).tolist()
            pub.publish(m)

    def publish_imu(self):
        m = Imu()
        m.header.stamp, m.header.frame_id = stamp_of(self.now() - 0.005), 'imu_link'
        m.angular_velocity.z = self.robot.state()['w'] + float(self.nprng.normal(0, 0.02))
        m.linear_acceleration.z = 9.81
        m.orientation.w = 1.0
        self.imu_pub.publish(m)


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--map', required=True, help='folder with map.yaml and map.pgm')
    p.add_argument('--track', required=True, help='CSV file for the true path')
    p.add_argument('--x', type=float, default=0.0)
    p.add_argument('--y', type=float, default=0.0)
    p.add_argument('--yaw', type=float, default=0.0)
    p.add_argument('--seed', type=int, default=1)
    p.add_argument('--steer-delay', type=float, default=1.0)
    args = p.parse_args()
    global STEER_DELAY
    STEER_DELAY = args.steer_delay
    rclpy.init()
    node = SimRobot(args)
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    node.running = False


if __name__ == '__main__':
    main()
