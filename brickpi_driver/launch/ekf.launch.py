"""Heading from the IMU, speed from the wheels (robot_localization). Started by driver.launch.py (use_ekf, on by default).

/imu/data_raw -> imu_correct -> /imu/data; /odom + /imu/data -> /odometry/filtered, odom -> base_footprint.
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch_ros.actions import Node


def generate_launch_description():
    config = os.path.join(get_package_share_directory('brickpi_driver'), 'config', 'ekf.yaml')
    return LaunchDescription([
        Node(package='brickpi_driver', executable='imu_correct.py', name='imu_correct',
             output='screen'),
        Node(package='robot_localization', executable='ekf_node', name='ekf_filter_node',
             output='screen', parameters=[config]),
    ])
