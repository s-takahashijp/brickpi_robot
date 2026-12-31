#!/bin/bash
# Stop what start_navigation.sh started, from another terminal (same as Ctrl+C in its own terminal).
#   ros2 run brickpi_navigation2 stop_navigation.sh
# The server stops the robot and the programs it runs (map building, navigation, recording) first;
# start_navigation.sh then stops its Zenoh router.
server="[b]rickpi_navigation2/nav_server"
starter="[b]rickpi_navigation2/start_navigation.sh"
running() { pgrep -f "$1" > /dev/null; }

if ! running "$server" && ! running "$starter"; then
  echo "not running"
  exit 0
fi
pkill -INT -f "$server"
for _ in $(seq 60); do running "$server" || break; sleep 0.5; done
if running "$server"; then                  # did not react within 30 s
  pkill -TERM -f "$server"
  sleep 2
  pkill -KILL -f "$server"                  # its programs end by themselves (guard.py)
fi
for _ in $(seq 20); do running "$starter" || break; sleep 0.5; done
if running "$starter" || running "$server"; then
  echo "could not stop everything:" >&2
  pgrep -af "$server|$starter" >&2
  exit 1
fi
echo "stopped"
