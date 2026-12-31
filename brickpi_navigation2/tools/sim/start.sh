#!/bin/bash
# Start the pretend robot and a second navigation server for it.
#   start.sh [options of sim_robot.py, e.g. --x 0.1 --y 0.0 --yaw 0.3 --seed 2]
# The map is a copy of the first one in ~/brickpi_nav_data/maps (or of the folder BRICKPI_SIM_MAP);
# nothing of the real data is changed. Screen: http://localhost:18080/   gRPC: port 50061.
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$HERE/env.sh"
SIM=$BRICKPI_SIM_DIR
src=${BRICKPI_SIM_MAP:-$(ls -d ~/brickpi_nav_data/maps/*/ 2>/dev/null | head -1)}
if [ ! -f "$src/map.yaml" ]; then
  echo "No map found. Make one with the robot first, or set BRICKPI_SIM_MAP to a map folder." >&2
  exit 1
fi
if [ -f "$SIM/server.pid" ] && kill -0 "$(cat "$SIM/server.pid")" 2>/dev/null; then
  echo "The simulation is already running; stop it with $HERE/stop.sh" >&2
  exit 1
fi
mkdir -p "$SIM/logs"
rm -rf "$SIM/data"
mkdir -p "$SIM/data/maps"
cp -r "$src" "$SIM/data/maps/"
MAP=$SIM/data/maps/$(basename "$src")
rm -f "$MAP/last_pose.json"         # the pretend robot starts where the map was started
cd "$SIM"
setsid nohup python3 "$HERE/sim_robot.py" --map "$MAP" --track "$SIM/track.csv" "$@" > "$SIM/logs/robot.log" 2>&1 < /dev/null &
echo $! > "$SIM/robot.pid"
sleep 1
# Started detached, a shell ignores SIGINT and so would everything below it; give it back.
BRICKPI_SIGNALS_OK=1 setsid nohup python3 -c 'import os, signal, sys
signal.signal(signal.SIGINT, signal.SIG_DFL); signal.signal(signal.SIGQUIT, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])' ros2 run brickpi_navigation2 nav_server --data "$SIM/data" \
  --grpc-port "$BRICKPI_SIM_GRPC_PORT" --http-port "$BRICKPI_SIM_HTTP_PORT" > "$SIM/logs/server.log" 2>&1 < /dev/null &
echo $! > "$SIM/server.pid"
echo "pretend robot (pid $(cat "$SIM/robot.pid")) and its server (pid $(cat "$SIM/server.pid")) started; files in $SIM"
echo "screen: http://localhost:$BRICKPI_SIM_HTTP_PORT/"
