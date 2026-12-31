"""Robot side (Raspberry Pi): publish /robot_description and TF, optionally serve the meshes.

    ros2 launch brickpi_robot_description robot.launch.py                       # meshes via package:// (RViz machine needs the package)
    ros2 launch brickpi_robot_description robot.launch.py serve_meshes:=true    # meshes served over HTTP from this robot:
                                                                                #   RViz on another machine needs nothing installed

With serve_meshes:=true the URDF references http://<this-ip>:<mesh_port>/<file>.obj and a small
HTTP server (python3 -m http.server) is started in the package's meshes/ directory. RViz fetches
the files through resource_retriever (libcurl), including the .mtl colour files.
Give robot_ip:=... if the auto-detected address is not the one the laptop can reach.

Run this next to the BrickPi motor node. If the motor node publishes sensor_msgs/JointState on
/joint_states (names: left_wheel_joint, right_wheel_joint), the wheels turn in RViz; otherwise
start with  fake_joints:=true  so robot_state_publisher still gets a (static) joint state.
"""
import os
import socket

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, ExecuteProcess, OpaqueFunction
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node
import xacro


def _primary_ip():
    """IP of the interface that routes to the outside (works without internet access)."""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(('10.255.255.255', 1))
        return s.getsockname()[0]
    except OSError:
        return '127.0.0.1'
    finally:
        s.close()


def _setup(context, *args, **kwargs):
    pkg = get_package_share_directory('brickpi_robot_description')
    xacro_file = os.path.join(pkg, 'urdf', 'brickpi_robot.urdf.xacro')
    mesh_dir = os.path.join(pkg, 'meshes')

    use_meshes = LaunchConfiguration('use_meshes').perform(context)
    serve = LaunchConfiguration('serve_meshes').perform(context).lower() in ('true', '1', 'yes')
    port = LaunchConfiguration('mesh_port').perform(context)
    ip = LaunchConfiguration('robot_ip').perform(context) or _primary_ip()
    mesh_base = LaunchConfiguration('mesh_base').perform(context)
    if serve and not mesh_base:
        mesh_base = f'http://{ip}:{port}'
    if not mesh_base:
        mesh_base = 'package://brickpi_robot_description/meshes'

    urdf = xacro.process_file(xacro_file, mappings={'use_meshes': use_meshes,
                                                    'mesh_base': mesh_base}).toxml()
    actions = [
        Node(package='robot_state_publisher', executable='robot_state_publisher',
             parameters=[{'robot_description': urdf, 'publish_frequency': 30.0}],
             output='screen'),
        Node(package='joint_state_publisher', executable='joint_state_publisher',
             condition=IfCondition(LaunchConfiguration('fake_joints'))),
    ]
    if serve:
        actions.append(ExecuteProcess(
            cmd=['python3', '-m', 'http.server', port, '--bind', '0.0.0.0', '--directory', mesh_dir],
            output='screen', name='mesh_server'))
        print(f'[robot.launch] meshes served at {mesh_base}/ from {mesh_dir}')
    return actions


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument('use_meshes', default_value='true'),
        DeclareLaunchArgument('fake_joints', default_value='false',
                              description='Publish zero joint states (no motor node)'),
        DeclareLaunchArgument('serve_meshes', default_value='false',
                              description='Serve meshes/ over HTTP and reference them by URL'),
        DeclareLaunchArgument('mesh_port', default_value='8000'),
        DeclareLaunchArgument('robot_ip', default_value='',
                              description='IP the RViz machine uses to reach this robot (auto if empty)'),
        DeclareLaunchArgument('mesh_base', default_value='',
                              description='Override the mesh URL base (package://... or http://host:port)'),
        OpaqueFunction(function=_setup),
    ])
