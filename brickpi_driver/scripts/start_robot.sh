#!/bin/bash
# Start everything on the robot: Zenoh router, motors, lidars, IMU, odometry.
#   ros2 run brickpi_driver start_robot.sh [launch arguments, e.g. serve_meshes:=true]
# The addresses and ports of the robot come from /etc/brickpi/robot.conf (template: config/robot.conf).
# The PC connects to the Zenoh router on this Pi (TCP port 7447). Other terminals on the Pi that talk
# to the robot need: export RMW_IMPLEMENTATION=rmw_zenoh_cpp
# Stop with Ctrl+C, or from another terminal: ros2 run brickpi_driver stop_robot.sh

# Started detached (nohup, ssh without a terminal) the shell ignores Ctrl+C/SIGINT and every program
# started from it would too; ros2 launch needs SIGINT to shut down cleanly. Restore it and start again.
if [ -z "$BRICKPI_SIGNALS_OK" ] && (( 0x$(awk '/^SigIgn/{print $2}' /proc/$$/status) & 2 )); then
  BRICKPI_SIGNALS_OK=1 exec python3 -c 'import os, signal, sys
signal.signal(signal.SIGINT, signal.SIG_DFL); signal.signal(signal.SIGQUIT, signal.SIG_DFL)
os.execv(sys.argv[1], sys.argv[1:])' "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi

source "$(dirname "$0")/env.sh"
export RMW_IMPLEMENTATION=rmw_zenoh_cpp
if pgrep -f "[r]os2_control_node|[r]mw_zenohd" > /dev/null; then
  echo "The robot programs are already running (stop them with: ros2 run brickpi_driver stop_robot.sh)" >&2
  exit 1
fi
ros2 run rmw_zenoh_cpp rmw_zenohd &
router=$!
trap 'pkill -INT -P $router 2>/dev/null; kill -INT $router 2>/dev/null' EXIT
sleep 2
ros2 launch brickpi_driver driver.launch.py "$@"
