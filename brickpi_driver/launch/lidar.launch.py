"""The two Hokuyo UST-20LX lidars (Ethernet, urg_node2).

    ros2 launch brickpi_driver lidar.launch.py

Publishes sensor_msgs/LaserScan: /scan_front (front_laser_link) and /scan_rear (rear_laser_link), without
the sectors where the robot sees itself (config/lidar_filters.yaml); unfiltered: /scan_front_raw, /scan_rear_raw.
The Pi's wired port must be in the same network as the lidars.

The lidars may be switched on later than the Pi, or lose power for a while: sensor_watchdog.py
connects each driver as soon as its lidar answers, and again after an interruption.
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node

FILTERS = os.path.join(
    get_package_share_directory('brickpi_driver'), 'config', 'lidar_filters.yaml')


def _lidar(side):
    return [
        # A lifecycle node: sensor_watchdog.py configures and activates it, and ends it when it is
        # stuck; respawn then starts a fresh one.
        Node(package='urg_node2', executable='urg_node2_node', name=f'urg_node2_{side}',
             remappings=[('scan', f'scan_{side}_raw')], output='screen',
             respawn=True, respawn_delay=2.0,
             parameters=[{'ip_address': LaunchConfiguration(f'{side}_ip'), 'ip_port': 10940,
                          'frame_id': f'{side}_laser_link'}]),
        Node(package='laser_filters', executable='scan_to_scan_filter_chain',
             name=f'lidar_filter_{side}', output='screen', parameters=[FILTERS],
             remappings=[('scan', f'scan_{side}_raw'), ('scan_filtered', f'scan_{side}')]),
    ]


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument('front_ip', default_value=os.environ.get('BRICKPI_LIDAR_FRONT_IP', '192.168.1.10')),
        DeclareLaunchArgument('rear_ip', default_value=os.environ.get('BRICKPI_LIDAR_REAR_IP', '192.168.1.11')),
        *_lidar('front'), *_lidar('rear'),
        Node(package='brickpi_driver', executable='sensor_watchdog.py', name='lidar_watchdog',
             output='screen', respawn=True, respawn_delay=2.0,
             arguments=['urg_node2_front,/scan_front_raw,sensor_msgs/msg/LaserScan',
                        'urg_node2_rear,/scan_rear_raw,sensor_msgs/msg/LaserScan']),
    ])
