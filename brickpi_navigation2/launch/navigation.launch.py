"""Localisation (AMCL) and navigation (Nav2) on a saved map.

    ros2 launch brickpi_navigation2 navigation.launch.py [initial_x:=0.0 initial_y:=0.0 initial_yaw:=0.0]

nav_server starts this and publishes the maps (/map, /map_keepout); the robot's drivers must be running.

The initial pose is where the robot is assumed to be at the start. Nav2 cannot finish starting
without some position (the planner waits for map -> base_footprint), so there is always one; the
user corrects it on the screen if it is wrong.

Time: every node follows /clock, which is the robot's own time, published by nav_server. The clock
of this PC plays no part, so it may be off.
"""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.parameter_descriptions import ParameterValue
from launch_ros.actions import Node


def generate_launch_description():
    params = os.path.join(get_package_share_directory('brickpi_navigation2'), 'config', 'nav2.yaml')
    robot_time = {'use_sim_time': True}
    nav_speed = [('cmd_vel', 'cmd_vel_nav')]       # to the velocity smoother, not straight to the robot

    def node(package, executable, name=None, remappings=None):
        return Node(package=package, executable=executable, name=name or executable, output='screen',
                    parameters=[params, robot_time], remappings=remappings or [])

    def number(name):
        return ParameterValue(LaunchConfiguration(name), value_type=float)

    start = {'set_initial_pose': True, 'initial_pose.x': number('initial_x'),
             'initial_pose.y': number('initial_y'), 'initial_pose.z': 0.0,
             'initial_pose.yaw': number('initial_yaw')}

    return LaunchDescription([
        DeclareLaunchArgument('initial_x', default_value='0.0'),
        DeclareLaunchArgument('initial_y', default_value='0.0'),
        DeclareLaunchArgument('initial_yaw', default_value='0.0'),
        Node(package='nav2_amcl', executable='amcl', name='amcl', output='screen',
             parameters=[params, start, robot_time]),
        node('nav2_controller', 'controller_server', remappings=nav_speed),
        node('nav2_planner', 'planner_server'),
        node('nav2_behaviors', 'behavior_server', remappings=nav_speed),
        Node(package='nav2_bt_navigator', executable='bt_navigator', output='screen',
             parameters=[params, robot_time, {'default_nav_to_pose_bt_xml': os.path.join(
                 get_package_share_directory('brickpi_navigation2'), 'config', 'navigate_to_pose.xml')}]),
        node('nav2_velocity_smoother', 'velocity_smoother', remappings=nav_speed),
        node('nav2_collision_monitor', 'collision_monitor'),
        node('nav2_lifecycle_manager', 'lifecycle_manager', name='lifecycle_manager_navigation'),
    ])
