"""Plane geometry for poses and rectangles (metres, radians, counter-clockwise positive)."""
import math

# Robot outline, measured from the centre between the drive wheels (base_footprint).
ROBOT_FRONT = 0.07       # to the front edge (front lidar housing)
ROBOT_REAR = 0.20        # to the rear edge (caster, rear lidar)
ROBOT_HALF_WIDTH = 0.10
# Where the robot's origin stops in front of a piece of furniture: clear of the inflated obstacle.
APPROACH_GAP = 0.35


def norm_angle(a):
    """Angle in (-pi, pi]."""
    a = math.fmod(a, 2 * math.pi)
    if a > math.pi:
        a -= 2 * math.pi
    elif a <= -math.pi:
        a += 2 * math.pi
    return a


def rect_corners(x, y, yaw, size_x, size_y):
    """Corners of a rectangle centred at (x, y); size_x lies along its yaw direction."""
    c, s = math.cos(yaw), math.sin(yaw)
    hx, hy = size_x / 2, size_y / 2
    return [(x + c * dx - s * dy, y + s * dx + c * dy)
            for dx, dy in ((hx, hy), (-hx, hy), (-hx, -hy), (hx, -hy))]


def default_approach(x, y, yaw, size_x, gap=APPROACH_GAP):
    """Pose in front of a piece of furniture, facing it: (x, y, yaw)."""
    d = size_x / 2 + gap
    return x + d * math.cos(yaw), y + d * math.sin(yaw), norm_angle(yaw + math.pi)


def yaw_from_quaternion(q):
    """Heading of a geometry_msgs Quaternion (rotation about z)."""
    return math.atan2(2 * (q.w * q.z + q.x * q.y), 1 - 2 * (q.y * q.y + q.z * q.z))


def quaternion_from_yaw(yaw):
    """(x, y, z, w) of a rotation about z."""
    return 0.0, 0.0, math.sin(yaw / 2), math.cos(yaw / 2)


def compose(a, b):
    """Pose b given in the frame of pose a, expressed in a's parent frame. Poses are (x, y, yaw)."""
    c, s = math.cos(a[2]), math.sin(a[2])
    return a[0] + c * b[0] - s * b[1], a[1] + s * b[0] + c * b[1], norm_angle(a[2] + b[2])
