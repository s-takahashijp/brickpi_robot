#!/bin/bash
# Stop what start_robot.sh started. Exit code 0 when nothing is left running.
# Started by the service (after switching the Pi on): stop the service, or it would count as a failure.
if systemctl is-active --quiet brickpi-robot.service 2>/dev/null; then
  sudo -n systemctl stop brickpi-robot.service && { echo "stopped"; exit 0; }
  echo "could not stop the service (try: sudo systemctl stop brickpi-robot.service)" >&2; exit 1
fi
running() { pgrep -f "[r]os2_control_node|[r]mw_zenohd|[r]os2 launch brickpi_driver|[u]rg_node2_node|[r]t_usb_9axisimu_driver" > /dev/null; }
wait_gone() { for _ in $(seq $(( $1 * 2 ))); do running || return 0; sleep 0.5; done; return 1; }
running || { echo "not running"; exit 0; }
pkill -INT -f "[r]os2 launch brickpi_driver"
if ! wait_gone 10; then
  # a launch that ignores SIGINT (started detached by something else): end its programs directly
  for p in $(pgrep -f "[r]os2 launch brickpi_driver"); do pkill -TERM -P "$p"; done
  pkill -TERM -f "[r]mw_zenohd"
  wait_gone 10 || { echo "still running:" >&2; pgrep -af "[r]os2_control_node|[r]mw_zenohd|[r]os2 launch brickpi_driver|[u]rg_node2_node" >&2; exit 1; }
fi
echo "stopped"
