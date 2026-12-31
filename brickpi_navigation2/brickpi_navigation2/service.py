"""gRPC front of the server (brickpi.nav.v1.RobotService) and the program entry point.

    ros2 run brickpi_navigation2 nav_server [--data DIR] [--grpc-port 5001] [--http-port 5050]

Native gRPC on --grpc-port; the web app and gRPC-Web on --http-port (see grpcweb.py).
"""
import argparse
import functools
import os
import queue
import resource
import signal
import sys
import threading
import time
from concurrent import futures

import grpc
import rclpy
from ament_index_python.packages import get_package_share_directory
from brickpi_nav_api import nav_pb2 as pb
from brickpi_nav_api import nav_pb2_grpc

from . import mapimage, robotlink
from .app import (App, Refused, map_image_pb, place_from_pb, place_to_pb, route_from_pb, route_to_pb)
from .grpcweb import Gateway
from .robot import Robot, spin_in_thread
from .store import Store, StoreError

MAX_SCREENS = 8      # each open screen holds one server thread for its event stream
SERVICE = pb.DESCRIPTOR.services_by_name['RobotService']


def answers(reply_type, wrap=None):
    """Turn Refused/StoreError into a normal "not possible" answer instead of a gRPC error.

    wrap: name of the Ack field when the reply is not an Ack itself.
    """
    def decorate(method):
        @functools.wraps(method)
        def call(self, request, context):
            try:
                reply = method(self, request, context)
                if reply is None:
                    reply = pb.Ack(ok=True) if wrap is None else reply_type(**{wrap: pb.Ack(ok=True)})
                return reply
            except (Refused, StoreError) as e:
                ack = pb.Ack(ok=False, message=str(e))
            except Exception as e:
                self.app.log(f'{method.__name__}: {e!r}')
                ack = pb.Ack(ok=False, message='サーバーで問題が起きました。もう一度試してください。')
            return ack if wrap is None else reply_type(**{wrap: ack})
        return call
    return decorate


class RobotService(nav_pb2_grpc.RobotServiceServicer):
    def __init__(self, app):
        self.app = app

    # ---- live view
    def Subscribe(self, request, context):
        if self.app.hub.count() >= MAX_SCREENS:
            context.abort(grpc.StatusCode.RESOURCE_EXHAUSTED, '同時に開ける画面の数を超えました。')
        scan_gap = 1.0 / min(max(request.scan_rate or 5.0, 0.2), 5.0)
        pose_gap = 1.0 / min(max(request.pose_rate or 10.0, 0.2), 10.0)
        sub = self.app.hub.add(self.app.snapshot())
        last = {'scan': 0.0, 'pose': 0.0}
        try:
            while context.is_active() and not sub.overflow:
                try:
                    event = sub.queue.get(timeout=1.0)
                except queue.Empty:
                    continue
                kind = event.WhichOneof('kind')
                if kind in last:        # thin out to what this screen asked for
                    now = time.monotonic()
                    if now - last[kind] < (scan_gap if kind == 'scan' else pose_gap) * 0.9:
                        continue
                    last[kind] = now
                yield event
        finally:
            self.app.hub.remove(sub)

    def GetStatus(self, request, context):
        return self.app.status()

    # ---- connection to the robot
    def GetRobotLink(self, request, context):
        link = self.app.robot_link()
        programs = {'running': pb.RobotLink.PROGRAMS_RUNNING, 'starting': pb.RobotLink.PROGRAMS_STARTING,
                    'stopped': pb.RobotLink.PROGRAMS_STOPPED, 'failed': pb.RobotLink.PROGRAMS_FAILED}
        link['programs'] = programs.get(link['programs'], pb.RobotLink.PROGRAMS_UNSPECIFIED)
        return pb.RobotLink(**link)

    @answers(pb.Ack)
    def RestartRobot(self, request, context):
        self.app.restart_robot()

    # ---- manual driving
    def Drive(self, request, context):
        try:
            linear, angular = self.app.drive(request.linear, request.angular, request.speed_scale)
            return pb.DriveReply(accepted=True, linear=linear, angular=angular)
        except Refused as e:
            return pb.DriveReply(accepted=False, message=str(e))

    @answers(pb.Ack)
    def Stop(self, request, context):
        self.app.stop()

    # ---- mode
    @answers(pb.Ack)
    def StartMapping(self, request, context):
        self.app.start_mapping(request.recording, request.replay_rate)

    @answers(pb.Ack)
    def FinishMapping(self, request, context):
        self.app.finish_mapping(request.map_name)

    @answers(pb.Ack)
    def StartNavigation(self, request, context):
        self.app.start_navigation(request.map_name)

    @answers(pb.Ack)
    def GoIdle(self, request, context):
        self.app.go_idle()

    # ---- maps
    def ListMaps(self, request, context):
        return pb.MapList(maps=[pb.MapInfo(
            name=m['name'], created=m['created'], width=m['info'].width, height=m['info'].height,
            resolution=m['info'].resolution, place_count=m['place_count'], route_count=m['route_count'],
            edited=m['edited'],
            thumbnail_png=mapimage.png_encode(mapimage.thumbnail(mapimage.grey_image(m['grid']))))
            for m in self.app.store.list_maps()])

    def GetMap(self, request, context):
        try:
            grid, info = self.app.store.load_map(request.map_name)
        except StoreError as e:
            context.abort(grpc.StatusCode.NOT_FOUND, str(e))
        return map_image_pb(grid, info, name=request.map_name)

    @answers(pb.Ack)
    def RenameMap(self, request, context):
        self.app.rename_map(request.map_name, request.new_name)

    @answers(pb.Ack)
    def DeleteMap(self, request, context):
        self.app.delete_map(request.map_name)

    @answers(pb.Ack)
    def SaveMapImage(self, request, context):
        self.app.save_map_image(request.map_name, request.width, request.height, request.grey)

    @answers(pb.Ack)
    def RestoreMap(self, request, context):
        self.app.restore_map(request.map_name)

    # ---- places
    def ListPlaces(self, request, context):
        try:
            return self.app.places_pb(request.map_name)
        except StoreError as e:
            context.abort(grpc.StatusCode.NOT_FOUND, str(e))

    @answers(pb.SavePlaceReply, wrap='ack')
    def SavePlace(self, request, context):
        stored = self.app.save_place(request.map_name, place_from_pb(request.place))
        return pb.SavePlaceReply(ack=pb.Ack(ok=True), place=place_to_pb(stored))

    @answers(pb.Ack)
    def DeletePlace(self, request, context):
        self.app.delete_place(request.map_name, request.place_id)

    # ---- routes
    def ListRoutes(self, request, context):
        try:
            return self.app.routes_pb(request.map_name)
        except StoreError as e:
            context.abort(grpc.StatusCode.NOT_FOUND, str(e))

    @answers(pb.SaveRouteReply, wrap='ack')
    def SaveRoute(self, request, context):
        stored = self.app.save_route(request.map_name, route_from_pb(request.route))
        return pb.SaveRouteReply(ack=pb.Ack(ok=True), route=route_to_pb(stored))

    @answers(pb.Ack)
    def DeleteRoute(self, request, context):
        self.app.delete_route(request.map_name, request.route_id)

    # ---- navigation
    @answers(pb.Ack)
    def SetInitialPose(self, request, context):
        return pb.Ack(ok=True, message=self.app.set_initial_pose(request.x, request.y, request.yaw) or '')

    @answers(pb.Ack)
    def GoTo(self, request, context):
        target = request.WhichOneof('target')
        if target == 'place_id':
            self.app.go_to_place(request.place_id)
        elif target == 'pose':
            self.app.go_to_pose(request.pose.x, request.pose.y, request.pose.yaw, request.ignore_yaw)
        else:
            raise Refused('行き先が指定されていません。')

    @answers(pb.Ack)
    def FollowRoute(self, request, context):
        self.app.follow_route(request.route_id, request.loop)

    @answers(pb.Ack)
    def ReturnToCharger(self, request, context):
        self.app.return_to_charger()

    @answers(pb.Ack)
    def CancelNavigation(self, request, context):
        self.app.cancel_navigation()

    # ---- recordings
    def ListRecordings(self, request, context):
        return pb.RecordingList(recordings=[pb.RecordingInfo(**r) for r in self.app.list_recordings()])

    @answers(pb.Ack)
    def StartRecording(self, request, context):
        self.app.start_recording(request.name)

    @answers(pb.Ack)
    def StopRecording(self, request, context):
        self.app.stop_recording()

    @answers(pb.Ack)
    def DeleteRecording(self, request, context):
        self.app.delete_recording(request.name)


def serve(app, grpc_port, http_port, web_dir, host='0.0.0.0'):
    """Start the gRPC server and the HTTP gateway; returns (server, gateway)."""
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=MAX_SCREENS + 16), options=[
        ('grpc.max_send_message_length', 64 * 1024 * 1024),
        ('grpc.so_reuseport', 0)])      # a second server must fail to start, not share the port
    nav_pb2_grpc.add_RobotServiceServicer_to_server(RobotService(app), server)
    try:
        bound = server.add_insecure_port(f'{host}:{grpc_port}')
    except RuntimeError:        # newer grpc raises, older returns 0
        bound = 0
    if bound == 0:
        raise OSError(f'port {grpc_port} is in use')
    server.start()
    streaming = [f'/{SERVICE.full_name}/{m.name}' for m in SERVICE.methods if m.server_streaming]
    try:
        gateway = Gateway(f'127.0.0.1:{bound}', web_dir, streaming, http_port, host)
    except OSError:
        server.stop(0)
        raise OSError(f'port {http_port} is in use')
    gateway.start()
    return server, gateway


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--data', default=os.path.expanduser('~/brickpi_nav_data'),
                        help='maps, places and recordings are kept here (default: %(default)s)')
    parser.add_argument('--grpc-port', type=int, default=5001)
    parser.add_argument('--http-port', type=int, default=5050)
    parser.add_argument('--web', default=None, help='directory of the built web app')
    parser.add_argument('--robot', default='', help='network address of the robot, for the connect / reconnect buttons')
    args, ros_args = parser.parse_known_args()

    web_dir = args.web or os.path.join(get_package_share_directory('brickpi_navigation2'), 'web')
    # No core files: a crash of this server or of a program it runs would leave hundreds of MB in
    # whatever directory it was started from. The programs inherit the limit.
    resource.setrlimit(resource.RLIMIT_CORE, (0, resource.getrlimit(resource.RLIMIT_CORE)[1]))
    stop = threading.Event()
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):     # SIGHUP: the terminal was closed
        signal.signal(sig, lambda *_: stop.set())

    rclpy.init(args=ros_args, signal_handler_options=rclpy.signals.SignalHandlerOptions.NO)
    robot = Robot()
    executor = spin_in_thread(robot)
    log = robot.get_logger()
    app = App(robot, Store(args.data), os.path.join(args.data, 'log'), log=lambda text: log.info(text),
              agent=robotlink.Agent(args.robot))
    server = gateway = None
    code = 0
    try:
        server, gateway = serve(app, args.grpc_port, args.http_port, web_dir)
        log.info(f'data: {args.data}')
        log.info(f'operator screen: http://<this PC>:{gateway.port}/   gRPC: port {args.grpc_port}')
        stop.wait()
        log.info('stopping')
    except OSError as e:
        log.error(f'cannot start: {e}. Is the server running already?')
        code = 1
    finally:
        app.shutdown()          # stop the robot and the programs this server started
        if gateway is not None:
            gateway.stop()
        if server is not None:
            server.stop(1.0)
        executor.shutdown()
        robot.destroy_node()
        rclpy.try_shutdown()
    sys.exit(code)


if __name__ == '__main__':
    main()
