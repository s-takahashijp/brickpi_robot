"""Everything on the robot's Raspberry Pi: motors, lidars, IMU and odometry.

    ros2 run brickpi_driver start_robot.sh                       (Zenoh router + this launch file)
    ros2 launch brickpi_driver driver.launch.py
    ros2 launch brickpi_driver driver.launch.py use_lidar:=false use_ekf:=false     (motors only)
    ros2 launch brickpi_driver driver.launch.py serve_meshes:=true                  (meshes for a remote RViz)
    ros2 launch brickpi_driver driver.launch.py left_port:=PORT_A right_port:=PORT_D

The defaults of the ports and addresses come from /etc/brickpi/robot.conf when started with
start_robot.sh or as a service.

Motors: ros2_control with the brickpi_driver/BrickPiMotorsHardware plugin (original BrickPi, UART), diff_drive_controller and joint_state_broadcaster. The robot model comes from
brickpi_robot_description.

Publishes  /joint_states, /odom (wheels only), /robot_description, /tf, /tf_static,
           /scan_front, /scan_rear (use_lidar; own body removed), /scan_front_raw, /scan_rear_raw,
           /imu/data_raw, /imu/mag (use_imu), /imu/data, /odometry/filtered (use_ekf; wheels + IMU).
TF         odom -> base_footprint from the EKF when use_ekf is on, otherwise from the wheels.
Subscribes /cmd_vel (geometry_msgs/TwistStamped); the robot stops 0.5 s after the last message.
"""
import os
import socket
import xml.etree.ElementTree as ET

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import (DeclareLaunchArgument, ExecuteProcess, IncludeLaunchDescription, Shutdown,
                            OpaqueFunction, RegisterEventHandler)
from launch.event_handlers import OnProcessExit
from launch.launch_description_sources import PythonLaunchDescriptionSource
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node
from launch_ros.parameter_descriptions import ParameterFile
import xacro

RESTART_MOTORS = 75     # exit code of scripts/motor_recovery.py: start the motor programs again


def setting(name, default):
    """A line of /etc/brickpi/robot.conf, which start_robot.sh puts into the environment."""
    return os.environ.get('BRICKPI_' + name, default)


def _primary_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(('10.255.255.255', 1))
        return s.getsockname()[0]
    except OSError:
        return '127.0.0.1'
    finally:
        s.close()


def _fixed_caster_tf(urdf):
    """The caster has no encoders, so its joints never appear in /joint_states: publish them at angle 0."""
    nodes = []
    for joint in ET.fromstring(urdf).findall('joint'):
        if joint.get('name') not in ('caster_swivel_joint', 'caster_wheel_joint'):
            continue
        origin = joint.find('origin')
        x, y, z = origin.get('xyz', '0 0 0').split()
        roll, pitch, yaw = origin.get('rpy', '0 0 0').split()
        nodes.append(Node(
            package='tf2_ros', executable='static_transform_publisher',
            name=joint.get('name') + '_fixed_tf',
            arguments=['--x', x, '--y', y, '--z', z, '--roll', roll, '--pitch', pitch, '--yaw', yaw,
                       '--frame-id', joint.find('parent').get('link'),
                       '--child-frame-id', joint.find('child').get('link')]))
    return nodes


def _setup(context, *args, **kwargs):
    pkg = get_package_share_directory('brickpi_driver')
    description = get_package_share_directory('brickpi_robot_description')
    xacro_file = os.path.join(description, 'urdf', 'brickpi_robot.urdf.xacro')
    mesh_dir = os.path.join(description, 'meshes')
    controllers = LaunchConfiguration('controllers_file').perform(context) or \
        os.path.join(pkg, 'config', 'controllers.yaml')

    lc = lambda k: LaunchConfiguration(k).perform(context)
    serve = lc('serve_meshes').lower() in ('true', '1', 'yes')
    port = lc('mesh_port')
    mesh_base = lc('mesh_base') or (f'http://{lc("robot_ip") or _primary_ip()}:{port}' if serve
                                    else 'package://brickpi_robot_description/meshes')

    urdf = xacro.process_file(xacro_file, mappings={
        'use_meshes': lc('use_meshes'), 'mesh_base': mesh_base, 'ros2_control': 'true',
        'motor_device': lc('motor_device'), 'left_port': lc('left_port'), 'right_port': lc('right_port')}).toxml()

    on = lambda k: lc(k).lower() in ('true', '1', 'yes')
    controller_files = [controllers]
    if on('use_ekf'):
        controller_files.append(os.path.join(pkg, 'config', 'ekf_controllers.yaml'))
    param_args = [a for f in controller_files for a in ('--param-file', f)]

    def motor_programs():
        """The motor program, its controllers and (auto_recover) the watcher that brings them back.

        A function, because they are started again as a group while everything else keeps running:
        when the motor board is back after a loss of power, or when the PC asks for it.
        """
        programs = [
            # controller_manager は "robot_description" を含む引数をコントローラへ渡す前に除去する。
            # YAML のパスも該当するため、ParameterFile で /tmp の一時ファイル経由にする。
            Node(package='controller_manager', executable='ros2_control_node',
                 parameters=[ParameterFile(f, allow_substs=True) for f in controller_files], output='both'),
            # --param-file is given explicitly: on Jazzy the controller_manager otherwise builds the
            # controller's node arguments with an empty trailing "--params-file" and loading fails.
            Node(package='controller_manager', executable='spawner',
                 arguments=['joint_state_broadcaster', *param_args]),
            Node(package='controller_manager', executable='spawner',
                 arguments=['diff_drive_controller', *param_args,
                            '--controller-ros-args',
                            '-r /diff_drive_controller/cmd_vel:=/cmd_vel '
                            '-r /diff_drive_controller/odom:=/odom']),
        ]
        if on('auto_recover'):
            # motor_recovery.py has ended the motor program and ends itself with RESTART_MOTORS when
            # the board answers: only this group is started again. The EKF takes speeds from the
            # wheels, not positions, so the robot's position carries on.
            watcher = Node(package='brickpi_driver', executable='motor_recovery.py', output='both',
                           arguments=[lc('motor_device')])

            def watcher_ended(event, context):
                if event.returncode == RESTART_MOTORS:
                    return motor_programs()
                if event.returncode != 0 and not context.is_shutdown:
                    return [Shutdown(reason='motor_recovery.py failed')]     # the service starts all again
                return None
            programs += [watcher, RegisterEventHandler(OnProcessExit(target_action=watcher,
                                                                     on_exit=watcher_ended))]
        return programs

    actions = motor_programs()
    actions.append(Node(package='robot_state_publisher', executable='robot_state_publisher',
                        parameters=[{'robot_description': urdf, 'publish_frequency': 30.0}], output='both'))
    actions += _fixed_caster_tf(urdf)
    if on('use_lidar'):
        actions.append(IncludeLaunchDescription(PythonLaunchDescriptionSource(
            os.path.join(pkg, 'launch', 'lidar.launch.py'))))
    if on('use_imu') or on('use_ekf'):
        actions.append(IncludeLaunchDescription(PythonLaunchDescriptionSource(
            os.path.join(pkg, 'launch', 'imu.launch.py'))))
    if on('use_ekf'):
        actions.append(IncludeLaunchDescription(PythonLaunchDescriptionSource(
            os.path.join(pkg, 'launch', 'ekf.launch.py'))))
    if serve:
        actions.append(ExecuteProcess(
            cmd=['python3', '-m', 'http.server', port, '--bind', '0.0.0.0', '--directory', mesh_dir],
            output='screen', name='mesh_server'))
        print(f'[driver.launch] meshes served at {mesh_base}/')
    return actions


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument('motor_device', default_value=setting('MOTOR_DEVICE', '/dev/ttyAMA0')),
        DeclareLaunchArgument('left_port', default_value=setting('LEFT_PORT', 'PORT_C')),
        DeclareLaunchArgument('right_port', default_value=setting('RIGHT_PORT', 'PORT_B')),
        DeclareLaunchArgument('controllers_file', default_value=''),
        DeclareLaunchArgument('use_meshes', default_value='true'),
        DeclareLaunchArgument('use_lidar', default_value='true'),
        DeclareLaunchArgument('use_imu', default_value='true'),
        DeclareLaunchArgument('use_ekf', default_value='true'),    # needs the IMU, starts it too
        DeclareLaunchArgument('serve_meshes', default_value=setting('SERVE_MESHES', 'false')),
        DeclareLaunchArgument('auto_recover', default_value='false'),    # see scripts/motor_recovery.py
        DeclareLaunchArgument('mesh_port', default_value='8000'),
        DeclareLaunchArgument('robot_ip', default_value=''),
        DeclareLaunchArgument('mesh_base', default_value=''),
        OpaqueFunction(function=_setup),
    ])
