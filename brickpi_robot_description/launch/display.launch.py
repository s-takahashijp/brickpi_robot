"""Show the robot in RViz with robot_state_publisher and joint_state_publisher_gui."""
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.conditions import IfCondition
from launch.substitutions import Command, FindExecutable, LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node
from launch_ros.parameter_descriptions import ParameterValue


def generate_launch_description():
    pkg = get_package_share_directory('brickpi_robot_description')
    xacro_file = os.path.join(pkg, 'urdf', 'brickpi_robot.urdf.xacro')
    rviz_config = os.path.join(pkg, 'rviz', 'robot.rviz')

    gazebo_arg = DeclareLaunchArgument('gazebo', default_value='false',
                                       description='Add gz-sim sensor/diff-drive tags')
    meshes_arg = DeclareLaunchArgument('use_meshes', default_value='true',
                                       description='Use the LEGO meshes converted from Studio')
    gui_arg = DeclareLaunchArgument('gui', default_value='true',
                                    description='Start joint_state_publisher_gui')

    robot_description = ParameterValue(
        Command([
            PathJoinSubstitution([FindExecutable(name='xacro')]), ' ', xacro_file,
            ' gazebo:=', LaunchConfiguration('gazebo'),
            ' use_meshes:=', LaunchConfiguration('use_meshes'),
        ]),
        value_type=str)

    return LaunchDescription([
        gazebo_arg, meshes_arg, gui_arg,
        Node(package='robot_state_publisher', executable='robot_state_publisher',
             parameters=[{'robot_description': robot_description}]),
        Node(package='joint_state_publisher_gui', executable='joint_state_publisher_gui',
             condition=IfCondition(LaunchConfiguration('gui'))),
        Node(package='rviz2', executable='rviz2', arguments=['-d', rviz_config]),
    ])
