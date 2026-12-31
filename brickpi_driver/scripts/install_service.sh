#!/bin/bash
# Make the robot programs start by themselves when the Raspberry Pi is switched on.
#   ros2 run brickpi_driver install_service.sh               install or update, and start
#   ros2 run brickpi_driver install_service.sh --uninstall   take it away again (/etc/brickpi stays)
#   ros2 run brickpi_driver install_service.sh --render DIR  only write the files to DIR, to look at them
# Run it as the user the programs shall run as; it asks for the sudo password itself.
# An existing /etc/brickpi/robot.conf is kept.
set -e
lib="$(cd "$(dirname "$0")" && pwd)"                        # <prefix>/lib/brickpi_driver
share="$(cd "$lib/../../share/brickpi_driver" && pwd)"
user="$(id -un)"
units="brickpi-robot.service brickpi-agent.service"

render() {
  mkdir -p "$1"
  for f in $units brickpi-robot.sudoers; do
    sed -e "s|@USER@|$user|g" -e "s|@LIB@|$lib|g" "$share/systemd/$f.in" > "$1/$f"
  done
}

case "${1:-}" in
  --render)
    render "${2:?directory missing}"; echo "written to $2"; exit 0 ;;
  --uninstall)
    sudo systemctl disable --now $units || true
    sudo rm -f /etc/systemd/system/brickpi-robot.service /etc/systemd/system/brickpi-agent.service \
      /etc/sudoers.d/brickpi-robot /usr/local/sbin/brickpi-usb-reset
    sudo systemctl daemon-reload
    echo "removed (the settings in /etc/brickpi are kept)"; exit 0 ;;
  "") ;;
  *) echo "unknown option: $1" >&2; exit 2 ;;
esac

if [ "$user" = root ]; then
  echo "Run this as the user the robot programs shall run as, not as root." >&2; exit 1
fi
case "$lib" in *[[:space:]\|\&]*) echo "The workspace path must not contain spaces, | or &: $lib" >&2; exit 1 ;; esac

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
render "$tmp"
sudo visudo -cqf "$tmp/brickpi-robot.sudoers"               # a broken file there would lock sudo
sudo install -D -m 755 "$share/systemd/brickpi-usb-reset" /usr/local/sbin/brickpi-usb-reset
sudo install -m 644 "$tmp/brickpi-robot.service" "$tmp/brickpi-agent.service" /etc/systemd/system/
sudo install -m 440 "$tmp/brickpi-robot.sudoers" /etc/sudoers.d/brickpi-robot
if [ -e /etc/brickpi/robot.conf ]; then
  echo "kept: /etc/brickpi/robot.conf"
else
  sudo install -D -m 644 "$share/config/robot.conf" /etc/brickpi/robot.conf
  echo "new: /etc/brickpi/robot.conf (check the addresses and ports in it)"
fi
source /etc/brickpi/robot.conf
[ -e "$BRICKPI_MOTOR_DEVICE" ] || echo "note: $BRICKPI_MOTOR_DEVICE does not exist. Is the UART switched on? (README.md)"
id -nG "$user" | grep -qw dialout || echo "note: $user may not use serial ports. Run: sudo usermod -aG dialout $user  and restart the Pi"
sudo systemctl daemon-reload
sudo systemctl enable --quiet $units
sudo systemctl restart $units
echo "installed and started. Log: journalctl -u brickpi-robot.service -f"
