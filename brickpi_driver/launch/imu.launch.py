"""RT-USB-9AXIS-00 IMU (USB, rt_usb_9axisimu_driver).

    ros2 launch brickpi_driver imu.launch.py

Publishes /imu/data_raw (sensor_msgs/Imu, no orientation), /imu/mag and /imu/temperature in imu_link.
The values are in the sensor's own axes; its mounting is described in brickpi_robot_description/urdf/brickpi_robot.urdf.xacro.

The IMU may be plugged in later, or again after it was pulled out: sensor_watchdog.py connects
the driver as soon as the IMU is there.
"""
import os

from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node

# by-id: stays the same when other USB serial devices are connected
PORT = '/dev/serial/by-id/usb-RT_CORPORATION_RT-USB-9AXIS-00_9AXIS-00-if00'


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument('imu_port', default_value=os.environ.get('BRICKPI_IMU_DEVICE', PORT)),
        # A lifecycle node: sensor_watchdog.py configures and activates it, and ends it when it is
        # stuck; respawn then starts a fresh one.
        Node(package='rt_usb_9axisimu_driver', executable='rt_usb_9axisimu_driver',
             name='rt_usb_9axisimu_driver', output='screen', respawn=True, respawn_delay=2.0,
             parameters=[{'port': LaunchConfiguration('imu_port'), 'frame_id': 'imu_link'}]),
        Node(package='brickpi_driver', executable='sensor_watchdog.py', name='imu_watchdog',
             output='screen', respawn=True, respawn_delay=2.0,
             arguments=['rt_usb_9axisimu_driver,/imu/data_raw,sensor_msgs/msg/Imu']),
    ])
