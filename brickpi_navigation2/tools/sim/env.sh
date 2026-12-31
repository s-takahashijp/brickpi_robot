# Environment of the simulation: source it in a shell where the workspace is already sourced.
#
# DDS on this machine only, in a domain of its own. The real robot is reached through Zenoh, so
# nothing started with this environment can talk to it, whatever happens in the simulation.
# (Do not move the simulation to Zenoh: one wrong endpoint and its speed commands reach the robot.)
unset ROS_LOCALHOST_ONLY ZENOH_CONFIG_OVERRIDE ZENOH_ROUTER_CONFIG_URI ZENOH_SESSION_CONFIG_URI
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp ROS_DOMAIN_ID=73 ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST
export BRICKPI_SIM_DIR=${BRICKPI_SIM_DIR:-$HOME/.cache/brickpi_sim}
export BRICKPI_SIM_GRPC_PORT=${BRICKPI_SIM_GRPC_PORT:-50061} BRICKPI_SIM_HTTP_PORT=${BRICKPI_SIM_HTTP_PORT:-18080}
export ROS_LOG_DIR=$BRICKPI_SIM_DIR/logs/ros
ulimit -c 0
