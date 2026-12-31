"""gRPC client of the second (simulation) server."""
import os
import time  # noqa: F401  (for the scripts that import * from here)

import grpc
from brickpi_nav_api import nav_pb2 as pb
from brickpi_nav_api import nav_pb2_grpc

stub = nav_pb2_grpc.RobotServiceStub(grpc.insecure_channel(
    '127.0.0.1:' + os.environ.get('BRICKPI_SIM_GRPC_PORT', '50061')))
E = pb.Empty()
