#!/bin/bash
# Start the PC side: a Zenoh router linked to the robot's router, and the navigation server.
#   ros2 run brickpi_navigation2 start_navigation.sh [robot address] [nav_server options]
# Then open http://<this PC>:5050/ in a browser. Stop with Ctrl+C.
#
# The router here matters: without it every node on this PC would talk to the others through the
# robot's router, over Wi-Fi.
{   # bash reads a script while it runs it; inside braces it has all of this before anything starts,
    # so that replacing this file (an update of the package) cannot derail a server that is running
# The robot's address: the first argument, else BRICKPI_ROBOT, else the one used last time.
remembered="${XDG_CONFIG_HOME:-$HOME/.config}/brickpi_navigation2/robot_address"
robot=
case "${1:-}" in ""|-*) ;; *) robot=$1; shift ;; esac
robot=${robot:-${BRICKPI_ROBOT:-$(cat "$remembered" 2>/dev/null)}}
if [ -z "$robot" ]; then
  echo "Which robot? Give its network address (remembered for the next time):" >&2
  echo "  ros2 run brickpi_navigation2 start_navigation.sh <address of the Raspberry Pi>" >&2
  exit 2
fi

# Started detached, the shell ignores SIGINT and so would ros2 launch; restore it (see procs.py too).
if [ -z "$BRICKPI_SIGNALS_OK" ] && (( 0x$(awk '/^SigIgn/{print $2}' /proc/$$/status) & 2 )); then
  BRICKPI_SIGNALS_OK=1 exec python3 -c 'import os, signal, sys
signal.signal(signal.SIGINT, signal.SIG_DFL); signal.signal(signal.SIGQUIT, signal.SIG_DFL)
os.execv(sys.argv[1], sys.argv[1:])' "$(readlink -f "$0")" "$robot" "$@"
fi

unset ROS_DOMAIN_ID ROS_LOCALHOST_ONLY ZENOH_CONFIG_OVERRIDE
export RMW_IMPLEMENTATION=rmw_zenoh_cpp
if pgrep -f "[r]mw_zenohd" > /dev/null || pgrep -f "[b]rickpi_navigation2/nav_server" > /dev/null; then
  echo "Already running (a Zenoh router or nav_server is active on this PC)." >&2
  echo "Stop it with:  ros2 run brickpi_navigation2 stop_navigation.sh" >&2
  exit 1
fi
mkdir -p "$(dirname "$remembered")" && echo "$robot" > "$remembered"
# When the robot's clock is more than half a second ahead of this PC's (a PC that slept, a clock never
# set), the router gives every message of the robot a new time stamp of its own and writes an error line
# each time: hundreds of lines a second, for nothing: the messages arrive, and the server works by the
# robot's clock anyway (see robotclock.py). Only that part of the router is kept quiet.
ZENOH_CONFIG_OVERRIDE="connect/endpoints=[\"tcp/$robot:7447\"]" \
  RUST_LOG="${RUST_LOG:-error,zenoh::net::routing::dispatcher::pubsub=off}" ros2 run rmw_zenoh_cpp rmw_zenohd &
router=$!
trap 'pkill -INT -P $router 2>/dev/null; kill -INT $router 2>/dev/null' EXIT
sleep 2
ros2 run brickpi_navigation2 nav_server --robot "$robot" "$@"
exit
}
