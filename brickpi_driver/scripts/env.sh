# Sourced by the other scripts: the ROS environment this package is installed in, and the settings of
# the robot. Nothing here depends on where the workspace is or who owns it.
# ($0 and BASH_SOURCE are not resolved: with --symlink-install that would lead to the source folder.)
_here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"       # <prefix>/lib/brickpi_driver
for _d in "$_here/../../.." "$_here/../.."; do              # colcon's isolated and merged layouts
  if [ -f "$_d/setup.bash" ]; then source "$_d/setup.bash"; break; fi
done
if ! command -v ros2 > /dev/null; then
  echo "brickpi_driver: no ROS 2 environment found near $_here" >&2
  exit 1
fi
BRICKPI_CONF="${BRICKPI_CONF:-/etc/brickpi/robot.conf}"
if [ -r "$BRICKPI_CONF" ]; then set -a; source "$BRICKPI_CONF"; set +a; fi
