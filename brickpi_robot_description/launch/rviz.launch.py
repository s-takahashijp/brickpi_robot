"""Laptop side: RViz only. The URDF comes from the robot's /robot_description topic.

    ros2 launch brickpi_robot_description rviz.launch.py

The package (with its meshes) must also be installed on this machine, because RViz
resolves package://brickpi_robot_description/meshes/... locally.
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch_ros.actions import Node


def generate_launch_description():
    pkg = get_package_share_directory('brickpi_robot_description')
    rviz_config = os.path.join(pkg, 'rviz', 'robot.rviz')
    return LaunchDescription([
        Node(package='rviz2', executable='rviz2', arguments=['-d', rviz_config], output='screen'),
    ])
