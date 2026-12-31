#!/usr/bin/env python3
"""/imu/data_raw -> /imu/data: remove the gyro zero offset and fix the accelerometer sign.

The offset drifts with temperature, so it is measured again whenever the wheels have been still for a while.
If the robot is turned by hand meanwhile, the turn rate leaves the still band and the measurement restarts.
The RT-USB-9AXIS-00 firmware outputs all three acceleration axes negated; ROS expects +g upwards at rest.
"""
import rclpy
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from rclpy.qos import qos_profile_sensor_data
from sensor_msgs.msg import Imu, JointState

WHEELS = ('left_wheel_joint', 'right_wheel_joint')
SETTLE = 1.0       # s, wait after the wheels stop
BLOCK = 20         # samples (0.2 s) averaged before comparing with the still band
BLOCKS = 10        # still blocks (2 s) per offset measurement
FIRST_BAND = 0.08  # rad/s, before the first measurement (the x axis has about 0.035)
BAND = 0.012       # rad/s, afterwards
GAIN = 0.2         # share of a new measurement taken over


class ImuCorrect(Node):
    def __init__(self):
        super().__init__('imu_correct')
        self.offset = None
        self.wheels_still_since = None
        self.block, self.blocks = [], []
        self.pub = self.create_publisher(Imu, 'imu/data', 10)
        self.create_subscription(JointState, 'joint_states', self.on_joints, 10)
        self.create_subscription(Imu, 'imu/data_raw', self.on_imu, qos_profile_sensor_data)

    def now(self):
        return self.get_clock().now().nanoseconds * 1e-9

    def on_joints(self, msg):
        speed = dict(zip(msg.name, msg.velocity))
        if any(abs(speed.get(w, 0.0)) > 1e-6 for w in WHEELS):
            self.wheels_still_since = None
            self.block, self.blocks = [], []
        elif self.wheels_still_since is None:
            self.wheels_still_since = self.now()

    def measure(self, rate):
        if self.wheels_still_since is None or self.now() - self.wheels_still_since < SETTLE:
            return
        self.block.append(rate)
        if len(self.block) < BLOCK:
            return
        mean = [sum(c) / BLOCK for c in zip(*self.block)]
        self.block = []
        ref, band = (self.offset, BAND) if self.offset else ([0.0] * 3, FIRST_BAND)
        # x and y may wobble, the turn rate decides whether the robot is still
        if abs(mean[2] - ref[2]) > band:
            self.blocks = []
            return
        self.blocks.append(mean)
        if len(self.blocks) < BLOCKS:
            return
        new = [sum(c) / BLOCKS for c in zip(*self.blocks)]
        steady = max(b[2] for b in self.blocks) - min(b[2] for b in self.blocks) < BAND
        self.blocks = []
        if self.offset:
            self.offset = [o + GAIN * (n - o) for o, n in zip(self.offset, new)]
        elif steady:
            self.offset = new
            self.get_logger().info('gyro offset %.4f %.4f %.4f rad/s' % tuple(new))

    def on_imu(self, msg):
        w, a = msg.angular_velocity, msg.linear_acceleration
        self.measure((w.x, w.y, w.z))
        if self.offset:
            w.x, w.y, w.z = (v - o for v, o in zip((w.x, w.y, w.z), self.offset))
        a.x, a.y, a.z = -a.x, -a.y, -a.z
        self.pub.publish(msg)


def main():
    rclpy.init()
    try:
        rclpy.spin(ImuCorrect())
    except (KeyboardInterrupt, ExternalShutdownException):
        pass


if __name__ == '__main__':
    main()
