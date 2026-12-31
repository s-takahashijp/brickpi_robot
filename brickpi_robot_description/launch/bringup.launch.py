"""Moved: the robot bringup is now brickpi_driver/launch/driver.launch.py.

    ros2 run brickpi_driver start_robot.sh
    ros2 launch brickpi_driver driver.launch.py

This file only forwards to it, so the old command keeps working. brickpi_driver is looked up when the
file is launched and is deliberately not a dependency in package.xml (it depends on this package).
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import IncludeLaunchDescription
from launch.launch_description_sources import PythonLaunchDescriptionSource


def generate_launch_description():
    return LaunchDescription([IncludeLaunchDescription(PythonLaunchDescriptionSource(os.path.join(
        get_package_share_directory('brickpi_driver'), 'launch', 'driver.launch.py')))])
