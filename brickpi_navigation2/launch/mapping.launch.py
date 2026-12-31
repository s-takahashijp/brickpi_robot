"""Build a map with Cartographer, from the live robot or from a recording being replayed.

    ros2 launch brickpi_navigation2 mapping.launch.py
    ros2 launch brickpi_navigation2 mapping.launch.py replay:=true     (topics under /replay, bag clock)

Subscribes scan_front, scan_rear, odometry/filtered and TF; publishes map (0.03 m cells) and map -> odom.

Time: Cartographer follows /clock, which is the robot's own time, published by nav_server (the
recording's time in a replay). The clock of this PC plays no part, so it may be off.
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, OpaqueFunction
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node

RESOLUTION = 0.03


def _setup(context):
    replay = LaunchConfiguration('replay').perform(context).lower() in ('true', '1', 'yes')
    ns = '/replay' if replay else ''
    config_dir = os.path.join(get_package_share_directory('brickpi_navigation2'), 'config')
    # A replay must not mix with the live robot: its topics, TF and clock all live under /replay.
    common = [('/tf', ns + '/tf'), ('/tf_static', ns + '/tf_static'), ('/clock', ns + '/clock')] if replay else []
    params = [{'use_sim_time': True}]
    return [
        Node(package='cartographer_ros', executable='cartographer_node', name='cartographer_node',
             namespace=ns, output='screen', parameters=params,
             arguments=['-configuration_directory', config_dir, '-configuration_basename', 'cartographer.lua'],
             remappings=common + [('scan_1', 'scan_front'), ('scan_2', 'scan_rear'),
                                  ('odom', 'odometry/filtered')]),
        Node(package='cartographer_ros', executable='cartographer_occupancy_grid_node',
             name='cartographer_occupancy_grid_node', namespace=ns, output='screen', parameters=params,
             arguments=['-resolution', str(RESOLUTION), '-publish_period_sec', '1.0'],
             remappings=common),
    ]


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument('replay', default_value='false'),
        OpaqueFunction(function=_setup),
    ])
