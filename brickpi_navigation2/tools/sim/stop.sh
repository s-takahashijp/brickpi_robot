#!/bin/bash
# Stop the two programs start.sh started (by their pids); the server stops what it started itself.
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$HERE/env.sh"
SIM=$BRICKPI_SIM_DIR
for f in server robot; do
  [ -f "$SIM/$f.pid" ] || continue
  pid=$(cat "$SIM/$f.pid")
  kill -INT -- -"$pid" 2>/dev/null || kill -INT "$pid" 2>/dev/null
  for _ in $(seq 60); do kill -0 "$pid" 2>/dev/null || break; sleep 0.25; done
  if kill -0 "$pid" 2>/dev/null; then
    kill -TERM -- -"$pid" 2>/dev/null; sleep 1; kill -KILL -- -"$pid" 2>/dev/null
  fi
  rm -f "$SIM/$f.pid"
  echo "stopped $f ($pid)"
done
