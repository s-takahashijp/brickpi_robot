"""What the server does: modes, map building, navigation tasks, recordings, and the event stream.

`App` knows nothing about gRPC transport; `service.py` turns its methods into RPCs. Methods raise
`Refused` (or store.StoreError) with a Japanese sentence when something is not possible right now.
"""
import math
import os
import queue
import threading
import time

import numpy as np
from brickpi_nav_api import nav_pb2 as pb
from cartographer_ros_msgs.srv import WriteState

from . import geometry, mapimage, robotlink, scanmatch
from .procs import ManagedProcess
from .robot import BASE_FRAME, MAX_ANGULAR, MAX_LINEAR, REPLAY
from .store import StoreError

RECORD_TOPICS = ['/scan_front', '/scan_rear', '/odometry/filtered', '/odom', '/imu/data',
                 '/tf', '/tf_static', '/joint_states']
# What Cartographer needs from a recording, replayed under /replay so it cannot mix with the live robot.
REPLAY_TOPICS = ['/scan_front', '/scan_rear', '/odometry/filtered', '/tf', '/tf_static']
KIND_TO_PB = {'waypoint': pb.PLACE_WAYPOINT, 'furniture': pb.PLACE_FURNITURE,
              'charger': pb.PLACE_CHARGER, 'no_go': pb.PLACE_NO_GO}
KIND_FROM_PB = {v: k for k, v in KIND_TO_PB.items()}
MODE_NAMES = {pb.MODE_IDLE: '待機', pb.MODE_MAPPING: '地図作成', pb.MODE_REPLAY_MAPPING: '録画から地図作成',
              pb.MODE_NAVIGATION: '移動'}


# Paths are planned for a round robot of this radius (robot_radius of the global costmap in
# config/nav2.yaml): nearer than this to a wall or to furniture, no path starts or ends.
PLAN_RADIUS = 0.25
# No path starts where the planner cannot get this far from the robot's place on its own map.
ROOM_TO_START = 0.15
# A place to stop at needs more room than a place to pass: on arrival the robot turns on the spot
# to the heading asked for, and its rear corners swing round 0.22 m from the centre of the turn
# (0.26 m with the safety margin of the local costmap, see config/nav2.yaml).
GOAL_CLEARANCE = 0.30
# A trip that ends this near its goal has arrived, even if the last turn did not fit.
ARRIVED = 0.15

# Where the robot is on the map (scanmatch.py compares what the lidars see with the walls of the map):
# the user points at the robot's place on a small picture; the lidars settle where exactly, within this
POINTED = (0.60, math.radians(60))
# a place the lidars confirmed is handed to AMCL as exact to this (metres, radians) ...
FOUND = (0.03, math.radians(2))
# ... and one that rests on the user's word alone (the lidars see too little to tell) to this
POINTED_SPREAD = (0.15, math.radians(15))
# after its costmaps were cleared, Nav2 needs this long to mark again what the lidars see (global costmap: 1 Hz)
COSTMAP_REFRESH = 1.5
# before a trip, the place AMCL holds is put right when the lidars see the robot further from it than this
OFF = (0.10, math.radians(6))
LOST = ('ロボットが地図のどこにいるか分かりません。'
        '「現在地を合わせる」で、ロボットのいる場所と向きを教えてください。')

LIDAR_DOWN = 'LiDAR のデータが届いていません。LiDAR の電源とケーブルを確認してください。'
IMU_DOWN = '向きセンサー（IMU）のデータが届いていません。向きの精度が下がります。USB ケーブルを確認してください。'
RESTART_TAKES = 45.0        # s: this long after a restart, programs without data count as starting
RESTART_PARTS_TAKES = 20.0  # s: the same after a restart of single parts
RESTART_WHILE_MAPPING = ('地図を作っている間は再接続できません（作りかけの地図が使えなくなります）。'
                         '先に地図を保存するか、地図作成を中止してください。')
RESTART_ENDED_NAVIGATION = '再接続のため、移動モードを終了しました。つながったら、もう一度「移動する」から開始してください。'
MOTORS_DOWN = ('モーターの基板（BrickPi）が応答していません。基板の電池を確認してから、'
               'ロボットのプログラムを起動し直してください。')


class Refused(Exception):
    """Not possible right now; the message is shown to the user as it is."""


# ---------------------------------------------------------------------- proto <-> stored dicts
def place_to_pb(place):
    out = pb.Place(id=place['id'], name=place['name'], kind=KIND_TO_PB[place['kind']],
                   pose=pb.Pose2D(x=place['x'], y=place['y'], yaw=place['yaw']),
                   size_x=place['size_x'], size_y=place['size_y'], icon=place.get('icon') or '')
    if place.get('approach'):
        out.has_approach = True
        out.approach.CopyFrom(pb.Pose2D(x=place['approach'][0], y=place['approach'][1],
                                        yaw=place['approach'][2]))
    return out


def place_from_pb(place):
    return {'id': place.id, 'name': place.name, 'kind': KIND_FROM_PB.get(place.kind),
            'x': place.pose.x, 'y': place.pose.y, 'yaw': place.pose.yaw,
            'size_x': place.size_x, 'size_y': place.size_y, 'icon': place.icon,
            'approach': [place.approach.x, place.approach.y, place.approach.yaw]
            if place.has_approach else None}


def route_to_pb(route):
    return pb.Route(id=route['id'], name=route['name'],
                    stops=[pb.RouteStop(place_id=s['place_id'], wait=s['wait']) for s in route['stops']])


def route_from_pb(route):
    return {'id': route.id, 'name': route.name,
            'stops': [{'place_id': s.place_id, 'wait': s.wait} for s in route.stops]}


def place_stop(place, wait=0.0):
    """A stop of a trip at a saved place: {'pose', 'wait', 'name', 'place_id', 'in_front'}."""
    return {'pose': stop_pose(place), 'wait': wait, 'name': place['name'], 'place_id': place['id'],
            'in_front': place['kind'] == 'furniture'}        # the robot stops in front of it, not on it


def stop_pose(place):
    """Where the robot stops when sent to a place: (x, y, yaw)."""
    if place['kind'] == 'furniture':
        if place.get('approach'):
            return tuple(place['approach'])
        return geometry.default_approach(place['x'], place['y'], place['yaw'], place['size_x'])
    return place['x'], place['y'], place['yaw']


def _draw_places(out, info, places):
    for place in places:
        if place['kind'] in ('furniture', 'no_go'):
            mapimage.fill_rectangle(out, info, geometry.rect_corners(
                place['x'], place['y'], place['yaw'], place['size_x'], place['size_y']))
    return out


def nav_grid(grid, info, places):
    """The saved map with furniture and no-go areas drawn in as obstacles: where the robot may stop and pass."""
    return _draw_places(grid.copy(), info, places)


def keep_out_grid(grid, info, places):
    """Furniture and no-go areas alone, unknown everywhere else. Nav2 keeps out of these whatever the
    lidars see; the walls of the saved map it drops where the lidars look through them (config/nav2.yaml)."""
    return _draw_places(np.full(grid.shape, -1, dtype=np.int8), info, places)


def map_image_pb(grid, info, name='', revision=0, building=False):
    return pb.MapImage(name=name, width=info.width, height=info.height, resolution=info.resolution,
                       origin_x=info.origin_x, origin_y=info.origin_y,
                       png=mapimage.png_encode(mapimage.grey_image(grid)),
                       revision=revision, building=building)


# ---------------------------------------------------------------------- event stream
class Subscriber:
    """One open Subscribe stream: a bounded queue. A screen that cannot keep up is disconnected."""

    def __init__(self):
        self.queue = queue.Queue(maxsize=300)
        self.overflow = False


class Hub:
    def __init__(self):
        self._subscribers = set()
        self._lock = threading.Lock()

    def add(self, first_events):
        sub = Subscriber()
        for event in first_events:
            sub.queue.put_nowait(event)
        with self._lock:
            self._subscribers.add(sub)
        return sub

    def remove(self, sub):
        with self._lock:
            self._subscribers.discard(sub)

    def count(self):
        with self._lock:
            return len(self._subscribers)

    def publish(self, **kind):
        event = pb.Event(**kind)
        with self._lock:
            subscribers = list(self._subscribers)
        for sub in subscribers:
            try:
                sub.queue.put_nowait(event)
            except queue.Full:
                sub.overflow = True     # its stream ends; the screen reconnects and starts fresh


# ---------------------------------------------------------------------- navigation tasks
class NavTask(threading.Thread):
    """Drive to one or more stops in order, optionally forever. One task at a time."""

    def __init__(self, app, stops, title, loop=False):
        """stops: [{'pose': (x, y, yaw), 'wait': s, 'name': str, 'place_id': str, 'in_front': bool}]."""
        super().__init__(name='nav-task', daemon=True)
        self.app, self.stops, self.title, self.loop = app, stops, title, loop
        self._cancel = threading.Event()
        self._distance = 0.0

    def cancel(self):
        self._cancel.set()

    def _report(self, state, index, message='', has_goal=True):
        stop = self.stops[index]
        task = self.title if len(self.stops) == 1 else f'{self.title} {index + 1}/{len(self.stops)}'
        self.app.set_nav(pb.NavStatus(
            state=state, task=task, has_goal=has_goal,
            goal=pb.Pose2D(x=stop['pose'][0], y=stop['pose'][1], yaw=stop['pose'][2]),
            distance_remaining=self._distance, waypoint_index=index, waypoint_count=len(self.stops),
            message=message, target_place_id=stop.get('place_id', '')))

    def _feedback(self, feedback):
        self._distance = float(feedback.distance_remaining)

    def run(self):
        robot = self.app.robot
        index = 0
        checked = True              # the way to the first stop was checked before the task started
        try:
            while True:
                stop = self.stops[index]
                self._distance = 0.0
                robot.clear_path()
                problem = None if checked else self.app.path_problem(stop)
                checked = False
                if problem:
                    self._report(pb.NAV_FAILED, index, problem, has_goal=False)
                    return
                handle = robot.send_goal(*stop['pose'], self._feedback)
                if handle is None:
                    self._report(pb.NAV_FAILED, index, '移動の準備ができていません。少し待ってからもう一度試してください。')
                    return
                self._report(pb.NAV_MOVING, index)
                last = time.monotonic()
                motors = True

                def poll():
                    nonlocal last, motors
                    if time.monotonic() - last > 1.0:       # keep the screen's distance and path fresh
                        last = time.monotonic()
                        self._report(pb.NAV_MOVING, index)
                    motors = robot.motors_ok()
                    return not motors or self._cancel.is_set()

                result = robot.goal_result(handle, poll)
                if not motors:              # nothing turns the wheels any more: Nav2 need not try on
                    self.app.log('trip ended, no wheel data: position estimate %.1f s old, wheel data '
                                 '%.1f s old, in reach for %.1f s' % robot.data_ages())
                    self._report(pb.NAV_FAILED, index, MOTORS_DOWN, has_goal=False)
                    return
                if result == 'canceled':
                    self._report(pb.NAV_CANCELED, index, has_goal=False)
                    return
                here = robot.map_pose()
                if (result == 'failed' and here is not None
                        and math.hypot(here[0] - stop['pose'][0], here[1] - stop['pose'][1]) <= ARRIVED):
                    # It stands there; only the turn to the heading asked for was refused (something
                    # is too near for the rear to swing round). The place counts as reached.
                    self.app.notice(pb.Notice.WARNING, f'「{stop["name"]}」に着きましたが、壁や物が近くて向きは合わせられませんでした。')
                    result = 'succeeded'
                if result == 'failed':
                    # Say why, if the planner can tell now; it stood still and tried again before giving up.
                    why = self.app.path_problem(stop)
                    if not why and self.app.something_beside():
                        why = ('ロボットのすぐそばに壁や物があって、進めなくなりました。'
                               '物をどけるか、手動で少し離してから、もう一度試してください。')
                    self._report(pb.NAV_FAILED, index, why or
                                 f'「{stop["name"]}」にたどり着けませんでした。通り道がふさがっていないか確認してください。',
                                 has_goal=False)
                    return
                last_stop = index == len(self.stops) - 1
                if stop['wait'] > 0 and not (last_stop and not self.loop):
                    self._report(pb.NAV_WAITING, index)
                    if self._cancel.wait(stop['wait']):
                        self._report(pb.NAV_CANCELED, index, has_goal=False)
                        return
                if last_stop and not self.loop:
                    self._report(pb.NAV_SUCCEEDED, index, has_goal=False)
                    return
                index = (index + 1) % len(self.stops)
        except Exception as e:      # a dead Nav2 must not leave the screen saying "moving"
            self.app.log(f'navigation task failed: {e!r}')
            self._report(pb.NAV_FAILED, index, '移動中に問題が起きました。', has_goal=False)
        finally:
            robot.clear_path()


# ---------------------------------------------------------------------- the application
class App:
    def __init__(self, robot, store, log_dir, log=print, agent=None):
        self.robot, self.store, self.log_dir, self.log = robot, store, log_dir, log
        self.agent = agent or robotlink.Agent('')      # the robot's own computer (connect / reconnect)
        self._restart_asked = -1e9                     # when the screen last asked for a restart
        self._restart_parts = 'all'                    # and of what: 'all' or a list of parts
        self.hub = Hub()
        self._state = threading.RLock()         # protects the fields below
        self._switching = threading.Lock()      # held while a mode change or a map save runs
        self.mode, self.ready, self.detail = pb.MODE_IDLE, True, ''
        self.active_map = ''
        self._procs = {}                        # programs of the current mode
        self._map = None                        # (grid, info) shown now: live or the active map
        self._map_revision = 0
        self._nav = pb.NavStatus(state=pb.NAV_IDLE)
        self._task = None
        self._plan_map = None                   # (grid, info) the active map with furniture and no-go areas
        self._matcher = None                    # scanmatch.ScanMatcher of the active map
        self._located = False                   # the lidars (or the user and the lidars) confirmed the position
        self._record = None                     # (ManagedProcess, name, start time)
        self._replay = None                     # {'name', 'duration', 'start', 'finished'}
        self._first_map = threading.Event()
        robot.on_map = self._on_live_map
        self._stopping = threading.Event()
        threading.Thread(target=self._ticker, name='ticker', daemon=True).start()

    # ------------------------------------------------------------------ status and events
    def status(self):
        rate, delay = self.robot.link()
        online = self.robot.online()
        with self._state:
            status = pb.SystemStatus(
                mode=self.mode, mode_ready=self.ready, mode_detail=self.detail,
                robot_online=online, active_map=self.active_map,
                localized=(self.mode == pb.MODE_NAVIGATION and self._located
                           and self.robot.map_pose() is not None),
                robot=pb.RobotInfo(length=geometry.ROBOT_FRONT + geometry.ROBOT_REAR,
                                   width=2 * geometry.ROBOT_HALF_WIDTH,
                                   origin_to_front=geometry.ROBOT_FRONT,
                                   max_linear=MAX_LINEAR, max_angular=MAX_ANGULAR),
                scan_rate=rate, link_delay=delay)
            if self._record:
                proc, name, since = self._record
                size = sum(os.path.getsize(os.path.join(root, f))
                           for root, _, files in os.walk(self.store.recording_dir(name, False))
                           for f in files)
                status.recording.CopyFrom(pb.RecordingStatus(
                    active=True, name=name, duration=time.time() - since, size_bytes=size))
            if online and self.mode != pb.MODE_REPLAY_MAPPING:     # a replay does not need the robot
                if not self.robot.motors_ok():
                    status.warnings.append(MOTORS_DOWN)
                if not self.robot.lidar_ok():
                    status.warnings.append(LIDAR_DOWN)
                if not self.robot.imu_ok():
                    status.warnings.append(IMU_DOWN)
            if self._replay:
                r = self._replay
                position = self.robot.replay_time() - r['start'] if r['start'] else 0.0
                status.replay.CopyFrom(pb.ReplayStatus(
                    recording=r['name'], duration=r['duration'], finished=r['finished'],
                    position=r['duration'] if r['finished'] else max(0.0, min(position, r['duration']))))
        return status

    def snapshot(self):
        """The events a new screen needs first."""
        events = [pb.Event(status=self.status()), pb.Event(map=self._map_event())]
        with self._state:
            name = self.active_map
            events.append(pb.Event(nav=self._nav))
        if name:
            events.append(pb.Event(places=self.places_pb(name)))
            events.append(pb.Event(routes=self.routes_pb(name)))
        return events

    def _map_event(self):
        with self._state:
            if self._map is None:
                return pb.MapImage(revision=self._map_revision)
            return map_image_pb(*self._map, name=self.active_map, revision=self._map_revision,
                                building=self.mode in (pb.MODE_MAPPING, pb.MODE_REPLAY_MAPPING))

    def _set_map(self, shown):
        with self._state:
            self._map = shown
            self._map_revision += 1
        self.hub.publish(map=self._map_event())

    def notice(self, level, text):
        self.log(f'notice: {text}')
        self.hub.publish(notice=pb.Notice(level=level, text=text))

    def set_nav(self, nav):
        nav.path_xy.extend(v for p in self.robot.path() for v in p)
        with self._state:
            self._nav = nav
        self.hub.publish(nav=nav)

    def _set_mode(self, mode=None, ready=None, detail=None):
        with self._state:
            if mode is not None:
                self.mode = mode
            if ready is not None:
                self.ready = ready
            if detail is not None:
                self.detail = detail
        self.hub.publish(status=self.status())

    def _ticker(self):
        """Pose 10 Hz, lidar 5 Hz, status 1 Hz; and notice programs that died."""
        n = 0
        while not self._stopping.wait(0.1):
            n += 1
            try:
                self._tick(n)
            except Exception as e:      # one bad cycle must not end the stream for good
                self.log(f'ticker: {e!r}')

    def _tick(self, n):
        if self.hub.count():
            pose = self.robot.map_pose()
            linear, angular = (0.0, 0.0) if self.robot.replay else self.robot.speed()
            self.hub.publish(pose=pb.RobotPose(
                valid=pose is not None, linear=linear, angular=angular,
                pose=pb.Pose2D(x=pose[0], y=pose[1], yaw=pose[2]) if pose else None))
            if n % 2 == 0:
                self.hub.publish(scan=pb.Scan(xy=self.robot.scan_points().tolist()))
            if n % 10 == 0:
                self.hub.publish(status=self.status())
        if n % 10 == 0:
            self._watch()
        if n % 50 == 0:
            self._remember_pose()

    def _remember_pose(self):
        with self._state:
            name = self.active_map if self.mode == pb.MODE_NAVIGATION and self.ready and self._located else ''
        pose = self.robot.map_pose() if name else None
        if pose:
            try:
                self.store.save_last_pose(name, pose)
            except (StoreError, OSError):
                pass                    # the map was just renamed or deleted

    def _watch(self):
        with self._state:
            replay, record = self._replay, self._record
            dead = [p.name for p in self._procs.values() if not p.running() and p.name != 'replay']
            play = self._procs.get('replay')
        if replay and not replay['start'] and self.robot.replay_time():
            replay['start'] = self.robot.replay_time()
        if replay and not replay['finished'] and play and not play.running():
            replay['finished'] = True
            self.notice(pb.Notice.INFO, '録画データの再生が終わりました。地図を保存できます。')
        if record and not record[0].running():
            with self._state:
                self._record = None
            self.notice(pb.Notice.ERROR, '録画が途中で止まりました。')
        if dead and self.ready and self._switching.acquire(blocking=False):
            try:
                self.log('died: ' + ', '.join(dead) + '\n' + self._procs[dead[0]].log_tail())
                self.notice(pb.Notice.ERROR, f'{MODE_NAMES[self.mode]}のプログラムが止まったため、待機に戻します。')
                self._enter_idle()
            finally:
                self._switching.release()

    # ------------------------------------------------------------------ mode changes
    def _begin_switch(self):
        if not self._switching.acquire(blocking=False):
            raise Refused('切り替え中です。少し待ってからもう一度試してください。')

    def _run_switch(self, work):
        """Run `work` in the background with the switch lock held (already acquired)."""
        def run():
            try:
                work()
            except (Refused, StoreError) as e:
                self.notice(pb.Notice.ERROR, str(e))
                self._enter_idle()
            except Exception as e:
                self.log(f'mode change failed: {e!r}')
                self.notice(pb.Notice.ERROR, '切り替えに失敗しました。待機に戻します。')
                self._enter_idle()
            finally:
                self._switching.release()
        threading.Thread(target=run, name='switch', daemon=True).start()

    def _launch(self, name, command):
        proc = ManagedProcess(name, command, self.log_dir)
        proc.start()
        with self._state:
            self._procs[name] = proc
        return proc

    def _stop_mode(self):
        """Stop moving and stop every program of the current mode."""
        self.cancel_navigation()
        self.robot.stop()
        with self._state:
            procs, self._procs = self._procs, {}
        for proc in procs.values():
            if not proc.stop():
                self.log(f'{proc.name} did not stop')
        self.robot.unpublish_maps()
        self._plan_map = None
        with self._state:
            self._matcher, self._located = None, False

    def _enter_idle(self):
        self._set_mode(ready=False, detail='停止しています')
        self._stop_mode()
        self.robot.replay = False
        with self._state:
            self.active_map, self._replay = '', None
        self._set_map(None)
        self._set_mode(pb.MODE_IDLE, True, '')

    def _wait_for(self, condition, timeout, procs, what):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if condition():
                return
            for proc in procs:
                if not proc.running():
                    self.log(f'{proc.name} exited:\n{proc.log_tail()}')
                    raise Refused(f'{what}を開始できませんでした。')
            time.sleep(0.2)
        raise Refused(f'{what}の準備が時間内に終わりませんでした。')

    def _require_robot(self):
        if not self.robot.online():
            raise Refused('ロボットと通信できません。ロボットの電源と Wi-Fi を確認してください。')

    def _require_lidar(self):
        self._require_robot()
        if not self.robot.lidar_ok():
            raise Refused(LIDAR_DOWN)

    def _require_motors(self):
        self._require_robot()
        if not self.robot.motors_ok():
            raise Refused(MOTORS_DOWN)

    def go_idle(self):
        self._begin_switch()
        self._run_switch(self._enter_idle)

    def start_mapping(self, recording='', rate=0.0):
        if recording:
            meta = self.store.recording_metadata(recording)
            directory = self.store.recording_dir(recording)
            if meta is None:
                raise Refused('この録画データは最後まで保存されていないため、使えません。')
            if self._record and self._record[1] == recording:
                raise Refused('録画中のデータは使えません。先に録画を止めてください。')
            if not 0 <= rate <= 10:
                raise Refused('再生の速さは 10 倍までにしてください。')
        else:
            self._require_lidar()
        self._begin_switch()

        def work():
            self._set_mode(ready=False, detail='前の動作を止めています')
            self._stop_mode()
            with self._state:
                self.active_map = ''
            self.robot.replay = bool(recording)
            self.robot.reset_replay()
            self._first_map.clear()
            self._set_map(None)
            mode = pb.MODE_REPLAY_MAPPING if recording else pb.MODE_MAPPING
            self._set_mode(mode, False, '地図作成のプログラムを起動しています')
            procs = [self._launch('mapping', ['ros2', 'launch', 'brickpi_navigation2', 'mapping.launch.py',
                                              f'replay:={"true" if recording else "false"}'])]
            if recording:
                time.sleep(4.0)         # Cartographer must be listening before the first message
                with self._state:
                    self._replay = {'name': recording, 'duration': meta['duration'], 'start': 0.0,
                                    'finished': False}
                remaps = [f'{t}:={REPLAY}{t}' for t in REPLAY_TOPICS + ['/clock']]
                self._launch('replay', ['ros2', 'bag', 'play', directory, '--clock', '100',
                                        '--rate', str(rate or 1.0), '--disable-keyboard-controls',
                                        '--topics', *REPLAY_TOPICS, '--remap', *remaps])
            self._wait_for(lambda: self._first_map.is_set() and self.robot.map_pose() is not None,
                           60.0, procs, '地図作成')
            self._set_mode(ready=True, detail='')
        self._run_switch(work)

    def _on_live_map(self, grid, info, replay):
        with self._state:
            if self.mode not in (pb.MODE_MAPPING, pb.MODE_REPLAY_MAPPING):
                return                  # our own /map while navigating
        self._first_map.set()
        self._set_map((grid, info))

    def finish_mapping(self, map_name):
        """Save the map being built under `map_name`, then return to idle."""
        with self._state:
            if self.mode not in (pb.MODE_MAPPING, pb.MODE_REPLAY_MAPPING) or self._map is None:
                raise Refused('保存できる地図がまだありません。')
            grid, info = self._map
            replay = self.mode == pb.MODE_REPLAY_MAPPING
        here = None if replay else self.robot.map_pose()        # a replay ends where the recording did, not the robot
        if self.store.has_map(map_name.strip()):
            raise Refused(f'「{map_name.strip()}」という地図はすでにあります。別の名前にしてください。')
        self._begin_switch()
        try:
            self.robot.stop()
            self._set_mode(ready=False, detail='地図を保存しています')
            grid, info = mapimage.crop_to_known(mapimage.trinary(grid), info)
            if not (grid == 0).any():
                raise Refused('地図に使えるデータがまだ足りません。ロボットをもう少し動かしてから保存してください。')

            def pbstream(directory):
                # Cartographer's own state, for later use (e.g. continuing this map); not essential
                request = WriteState.Request(filename=os.path.join(directory, 'map.pbstream'),
                                             include_unfinished_submaps=True)
                if self.robot.call_service(WriteState, (REPLAY if replay else '') + '/write_state',
                                           request, 15.0) is None:
                    self.log('Cartographer did not write its state; the map itself is saved')

            name = self.store.new_map(map_name, grid, info, pbstream)
            if here is not None:
                self.store.save_last_pose(name, here)       # navigation on this map begins where mapping ended
        except Exception:
            self._set_mode(ready=True, detail='')
            self._switching.release()
            raise
        self._run_switch(self._enter_idle)
        return name

    def start_navigation(self, map_name):
        self._require_lidar()
        grid, info = self.store.load_map(map_name)
        self._begin_switch()

        def work():
            self._set_mode(ready=False, detail='前の動作を止めています')
            self._stop_mode()
            self.robot.replay = False
            with self._state:
                self.active_map, self._replay = map_name, None
            self._set_map((grid, info))
            self._set_mode(pb.MODE_NAVIGATION, False, '移動のプログラムを起動しています')
            self.hub.publish(places=self.places_pb(map_name))
            self.hub.publish(routes=self.routes_pb(map_name))
            places = self.store.list_places(map_name)
            self._plan_map = (nav_grid(grid, info, places), info)
            self.robot.publish_maps(grid, keep_out_grid(grid, info, places), info)
            # AMCL keeps to the position it starts with and never recovers from a wrong one, so the robot
            # is looked for on the map first; if the lidars cannot tell, the user is asked (`localized`).
            self._set_mode(detail='ロボットの現在地を探しています')
            with self._state:
                self._matcher = scanmatch.ScanMatcher(grid, info)
            guess = self._start_pose(map_name, places)
            fix = self._find_robot(guess)
            x, y, yaw = fix.pose if fix.sure else guess
            self.log(f'start on {map_name!r}: {"found" if fix.sure else "not sure"} at ({x:.2f}, {y:.2f}, '
                     f'{math.degrees(yaw):.0f} deg), fit {fix.score:.2f}')
            self._set_mode(detail='移動のプログラムを起動しています')
            procs = [self._launch('navigation', ['ros2', 'launch', 'brickpi_navigation2',
                                                 'navigation.launch.py', f'initial_x:={x:.3f}',
                                                 f'initial_y:={y:.3f}', f'initial_yaw:={yaw:.4f}'])]
            self._wait_for(self.robot.navigation_active, 120.0, procs, '移動')
            if fix.sure:                # the same place again, now as "give or take a little": AMCL starts from
                self.robot.set_initial_pose(x, y, yaw, spread=FOUND)       # one point otherwise and follows poorly
            with self._state:
                self._located = fix.sure
            self._set_mode(ready=True, detail='')
        self._run_switch(work)

    def _start_pose(self, map_name, places):
        """Best guess of where the robot is when navigation starts on this map."""
        last = self.store.last_pose(map_name)
        if last:
            return last                 # where it was the last time this map was in use
        charger = next((p for p in places if p['kind'] == 'charger'), None)
        if charger:
            return stop_pose(charger)   # its home
        return 0.0, 0.0, 0.0            # where the map was started

    # ------------------------------------------------------------------ maps, places, routes
    def rename_map(self, name, new_name):
        new_name = self.store.rename_map(name, new_name)
        with self._state:
            if self.active_map == name:
                self.active_map = new_name
        self.hub.publish(status=self.status())

    # ------------------------------------------------------------------ connection to the robot
    def _parts_down(self):
        """The parts of the robot whose data does not arrive."""
        checks = (('motors', self.robot.motors_ok), ('lidar', self.robot.lidar_ok), ('imu', self.robot.imu_ok))
        return [part for part, ok in checks if not ok()]

    def _restart_blocked(self, plan):
        """Why the restart cannot be done now; '' when it can."""
        with self._state:
            mode = self.mode
        if plan == 'all' and mode in (pb.MODE_MAPPING, pb.MODE_REPLAY_MAPPING):
            return RESTART_WHILE_MAPPING        # parts alone leave the position estimate running
        if plan == []:
            return robotlink.NOTHING_TO_RESTART
        if not self._switching.acquire(blocking=False):
            return '切り替え中です。少し待ってからもう一度試してください。'
        self._switching.release()
        return ''

    def robot_link(self):
        state, online = self.agent.status(), self.robot.online()
        parts, advice = self._restart_parts, None
        running = state is not None and state.get('programs') == 'running'
        since = time.monotonic() - self._restart_asked
        if running and parts == 'all' and not online and since < RESTART_TAKES:
            # systemd calls the programs running from their first moment; their data takes ~20 s more
            state = dict(state, programs='starting')
        elif (running and parts != 'all' and since < RESTART_PARTS_TAKES
              and (since < 2.0 or set(parts) & set(self._parts_down()))):
            # the first two seconds: the part has been asked to end and its data may still be arriving
            state, online = dict(state, programs='starting'), False
            advice = robotlink.STARTING_PARTS.format(parts=robotlink.names(parts))
        link = robotlink.describe(self.agent.address, state, online)
        if advice:
            link['advice'] = advice
        if link['can_restart']:
            plan = robotlink.plan(state, online, self._parts_down())
            if state is not None and state.get('programs') == 'starting':
                plan = 'all'        # under way already; what the button would do is of no interest now
            blocked = self._restart_blocked(plan)
            if blocked:
                link.update(can_restart=False, restart_blocked=blocked)
            elif plan == 'all':
                link['restart_plan'] = robotlink.PLAN_ALL if online else robotlink.PLAN_START
            else:
                link['restart_plan'] = robotlink.PLAN_PARTS.format(parts=robotlink.names(plan))
        return link

    def restart_robot(self):
        """Start the robot's programs: only the parts that are down when the rest runs, else all.

        A restart of everything starts the robot's odometry at zero; parts alone keep it.
        """
        state = self.agent.status()
        if state is None:
            raise Refused(robotlink.CANNOT_RESTART_UNREACHABLE)
        plan = robotlink.plan(state, self.robot.online(), self._parts_down())
        blocked = self._restart_blocked(plan)
        if blocked:
            raise Refused(blocked)
        self.stop()                 # nothing drives while programs of the robot are away
        done = self.agent.restart(() if plan == 'all' else plan)
        if done is None:
            raise Refused(robotlink.CANNOT_RESTART_UNREACHABLE)
        if done == 'all':           # also when the robot could not restart the parts alone
            with self._state:
                navigating = self.mode == pb.MODE_NAVIGATION
            if navigating:
                # The robot forgets how far it has driven: the position on the map is lost with it.
                self.go_idle()
                self.notice(pb.Notice.INFO, RESTART_ENDED_NAVIGATION)
        self._restart_asked = time.monotonic()
        self._restart_parts = 'all' if done == 'all' else done.split(',')
        self.log(f'robot programs: restart asked for from the screen ({done})')

    def _require_map_not_in_use(self, name):
        with self._state:
            if self.active_map == name:
                raise Refused('使用中の地図は変更できません。先に移動を終了してください。')

    def save_map_image(self, name, width, height, grey):
        """The cleaned-up picture of a saved map: bytes of 0 (wall), 254 (floor), 205 (not seen)."""
        self._require_map_not_in_use(name)
        if width <= 0 or height <= 0 or len(grey) != width * height:
            raise Refused('地図の大きさが合いません。画面を開き直してからもう一度試してください。')
        image = np.frombuffer(grey, dtype=np.uint8).reshape(height, width)
        allowed = (image == mapimage.FREE) | (image == mapimage.OCCUPIED) | (image == mapimage.UNKNOWN)
        if not allowed.all():
            raise Refused('地図の内容を読み取れませんでした。')
        self.store.save_map_grid(name, mapimage.grid_from_grey(image))

    def restore_map(self, name):
        self._require_map_not_in_use(name)
        if not self.store.restore_map(name):
            raise Refused('この地図は変更されていません。')

    def delete_map(self, name):
        with self._state:
            if self.active_map == name:
                raise Refused('使用中の地図は削除できません。先に移動を終了してください。')
        self.store.delete_map(name)

    def places_pb(self, map_name):
        return pb.PlaceList(map_name=map_name,
                            places=[place_to_pb(p) for p in self.store.list_places(map_name)])

    def routes_pb(self, map_name):
        return pb.RouteList(map_name=map_name,
                            routes=[route_to_pb(r) for r in self.store.list_routes(map_name)])

    def _places_changed(self, map_name):
        self.hub.publish(places=self.places_pb(map_name))
        self.hub.publish(routes=self.routes_pb(map_name))     # stops of a deleted place are gone
        with self._state:
            active = self.mode == pb.MODE_NAVIGATION and self.active_map == map_name
        if active:      # Nav2 must plan around the furniture as it is now
            grid, info = self.store.load_map(map_name)
            places = self.store.list_places(map_name)
            self._plan_map = (nav_grid(grid, info, places), info)
            self.robot.publish_maps(None, keep_out_grid(grid, info, places), info)

    def save_place(self, map_name, place):
        stored = self.store.save_place(map_name, place)
        self._places_changed(map_name)
        return stored

    def delete_place(self, map_name, place_id):
        self.store.delete_place(map_name, place_id)
        self._places_changed(map_name)

    def save_route(self, map_name, route):
        stored = self.store.save_route(map_name, route)
        self.hub.publish(routes=self.routes_pb(map_name))
        return stored

    def delete_route(self, map_name, route_id):
        self.store.delete_route(map_name, route_id)
        self.hub.publish(routes=self.routes_pb(map_name))

    # ------------------------------------------------------------------ driving
    def drive(self, linear, angular, scale):
        """Stick values -1..1; returns the commanded (m/s, rad/s)."""
        with self._state:
            if self.mode == pb.MODE_REPLAY_MAPPING:
                raise Refused('録画データから地図を作っている間は、ロボットを動かせません。')
        self._require_motors()
        if self._task is not None and self._task.is_alive():
            self._task.cancel()             # the user takes over; the trip winds down by itself
        scale = max(0.0, min(1.0, scale)) or 0.5
        linear = max(-1.0, min(1.0, linear)) * scale * MAX_LINEAR
        angular = max(-1.0, min(1.0, angular)) * scale * MAX_ANGULAR
        self.robot.drive(linear, angular)
        return linear, angular

    def stop(self):
        self.robot.stop()               # first: from here on nothing of Nav2 reaches the robot
        self.cancel_navigation()

    # ------------------------------------------------------------------ navigation
    def _require_navigation(self):
        with self._state:
            if self.mode != pb.MODE_NAVIGATION or not self.ready:
                raise Refused('「移動する」を開始してから使ってください。')
            name = self.active_map
            located = self._located
        self._require_lidar()
        self._require_motors()
        if not located or self.robot.map_pose() is None:
            raise Refused(LOST)
        return name

    # ------------------------------------------------------------------ where the robot is on the map
    def _find_robot(self, guess, *near):
        """Where the lidars place the robot on the active map (scanmatch.locate)."""
        points = self.robot.scan_points(BASE_FRAME, every=1).reshape(-1, 2)
        return scanmatch.locate(self._matcher, points, guess, *near)

    def _place_robot(self, pose, spread=FOUND):
        """Hand AMCL a new position; Nav2 forgets what it marked from the old one."""
        self.robot.set_initial_pose(*pose, spread=spread)
        deadline = time.monotonic() + 3.0
        while time.monotonic() < deadline:
            here = self.robot.map_pose()
            if here is not None and scanmatch.within(here, pose, 0.05, math.radians(3)):
                break
            time.sleep(0.05)
        self.robot.clear_costmaps()
        self.robot.clear_path()
        time.sleep(COSTMAP_REFRESH)     # until the lidars have marked again what they see from the new place

    def set_initial_pose(self, x, y, yaw):
        """The user says where the robot is; the lidars settle where exactly.

        Returns a sentence for the user when the robot was put somewhere else than pointed at.
        """
        with self._state:
            if self.mode != pb.MODE_NAVIGATION or not self.ready:
                raise Refused('「移動する」を開始してから使ってください。')
        self._require_lidar()
        self.cancel_navigation()
        fix = self._find_robot((x, y, yaw), *POINTED)
        self.log('position pointed at (%.2f, %.2f, %.0f deg): %s (%.2f, %.2f, %.0f deg), fit %.2f' % (
            x, y, math.degrees(yaw), 'settled at' if fix.agrees else 'the lidars say' if fix.sure else 'no fit near',
            fix.pose[0], fix.pose[1], math.degrees(fix.pose[2]), fix.score))
        if not (fix.agrees or fix.sure):
            raise Refused('その場所では、レーザーの見え方が地図と合いません。場所と向きを見直して、もう一度合わせてください。'
                          '部屋の様子が地図と大きく変わっているときは、地図を作り直してください。')
        # a fit that is believable by itself is exact; otherwise it is the user's word, give or take a hand's width
        self._place_robot(fix.pose, FOUND if fix.sure else POINTED_SPREAD)
        with self._state:
            self._located = True
        self.hub.publish(status=self.status())
        if not fix.agrees:              # the lidars are certain of another place; it is no use insisting
            return '指定とは違う場所ですが、レーザーの見え方から現在地が分かったので、そこに合わせました。'

    def _check_position(self):
        """Before a trip: does the robot still stand where AMCL holds it?  Put it right, or ask the user."""
        here, (linear, angular) = self.robot.map_pose(), self.robot.speed()
        if self._matcher is None or here is None or abs(linear) > 0.02 or abs(angular) > 0.05:
            return                      # rolling: what the lidars saw a moment ago is somewhere else by now
        points = self.robot.scan_points(BASE_FRAME, every=1).reshape(-1, 2)
        fix = scanmatch.check(self._matcher, points, here)
        if not (fix.sure or fix.agrees):
            self.log(f'position lost: fit {fix.score:.2f} at ({here[0]:.2f}, {here[1]:.2f})')
            with self._state:
                self._located = False
            self.hub.publish(status=self.status())
            raise Refused(LOST)
        if fix.sure and not scanmatch.within(fix.pose, here, *OFF):
            self.log('position put right: (%.2f, %.2f, %.0f deg) -> (%.2f, %.2f, %.0f deg), fit %.2f' % (
                here[0], here[1], math.degrees(here[2]), fix.pose[0], fix.pose[1], math.degrees(fix.pose[2]), fix.score))
            self._place_robot(fix.pose)
            if not fix.agrees:          # somewhere else altogether: the robot was carried
                self.notice(pb.Notice.INFO, 'ロボットの現在地を、レーザーの見え方に合わせ直しました。')

    def something_beside(self):
        """True when the lidars see something right beside the robot now, on the map or not."""
        here = self.robot.map_pose()
        if here is None:
            return False
        points = self.robot.scan_points()
        seen = np.hypot(points[0::2] - here[0], points[1::2] - here[1]) if points.size else np.zeros(0)
        return np.count_nonzero(seen < PLAN_RADIUS + 0.03) >= 3

    def hemmed_in(self):
        """True when no path can start where the robot stands: something is too near on every side - a wall
        or a thing the lidars see, furniture, a no-go area. Walls of the saved map that the lidars look
        through do not count: they are not on the planner's map (see config/nav2.yaml)."""
        here, plan = self.robot.map_pose(), self._plan_map
        if here is None:
            return False
        costs = self.robot.planning_costs()
        room = mapimage.room(*costs, here[0], here[1], ROOM_TO_START) if costs is not None else None
        if room is not None:
            self.log(f'room to start a path at ({here[0]:.2f}, {here[1]:.2f}): {room:.2f} m')
            return room < ROOM_TO_START
        # Nav2 gave no answer: go by the saved map and by what the lidars see now
        near = mapimage.clearance(*plan, here[0], here[1]) if plan is not None else None
        return (near is not None and near < PLAN_RADIUS) or self.something_beside()

    def path_problem(self, stop):
        """Why the robot cannot drive to this stop from where it is, in words for the user; None if it can."""
        pose, name = stop['pose'], stop['name']
        if self._plan_map is not None:
            near = mapimage.clearance(*self._plan_map, pose[0], pose[1])
            where = f'「{name}」の手前（ロボットが止まる場所）' if stop.get('in_front') else f'「{name}」'
            if near is None:
                return f'{where}は地図の外です。地図ができている場所を選んでください。'
            if near < GOAL_CLEARANCE:       # the planner would stop near it instead, and the turn there may not fit
                return (f'{where}は壁・家具・立入禁止エリアに近すぎます。'
                        f'{round(GOAL_CLEARANCE * 100)} cm 以上離れた場所を選んでください。')
        if self.robot.has_path(*pose) is not False:
            return None
        if self.hemmed_in():
            return ('ロボットのすぐそばに壁や物があって、動き出せません。'
                    '物をどけるか、手動で少し離してから、もう一度試してください。')
        return (f'「{name}」へ行く道が見つかりません。通り道がふさがっていないか、'
                f'幅が {round(PLAN_RADIUS * 200)} cm 以上あるか確認してください。')

    def _start_task(self, stops, title, loop=False):
        self.cancel_navigation()
        self._check_position()
        problem = self.path_problem(stops[0])
        if problem:
            raise Refused(problem)      # before anything moves
        self._task = NavTask(self, stops, title, loop)
        self._task.start()

    def go_to_place(self, place_id):
        map_name = self._require_navigation()
        place = self.store.get_place(map_name, place_id)
        if place['kind'] == 'no_go':
            raise Refused('立入禁止エリアには移動できません。')
        self._start_task([place_stop(place)], f'「{place["name"]}」へ移動')

    def go_to_pose(self, x, y, yaw, ignore_yaw):
        self._require_navigation()
        if ignore_yaw:      # arrive facing the way the robot came
            here = self.robot.map_pose()
            yaw = math.atan2(y - here[1], x - here[0])
        self._start_task([{'pose': (x, y, yaw), 'wait': 0.0, 'name': '指定した場所'}], '地図上の点へ移動')

    def follow_route(self, route_id, loop):
        map_name = self._require_navigation()
        route = self.store.get_route(map_name, route_id)
        places = {p['id']: p for p in self.store.list_places(map_name)}
        stops = [place_stop(places[s['place_id']], s['wait']) for s in route['stops'] if s['place_id'] in places]
        if not stops:
            raise Refused('この巡回ルートには行き先がありません。')
        self._start_task(stops, f'巡回「{route["name"]}」', loop)

    def return_to_charger(self):
        map_name = self._require_navigation()
        charger = next((p for p in self.store.list_places(map_name) if p['kind'] == 'charger'), None)
        if charger is None:
            raise Refused('この地図には充電台が登録されていません。「部屋を編集」で充電台を置いてください。')
        self._start_task([place_stop(charger)], '充電台へ戻る')

    def cancel_navigation(self):
        task = self._task
        if task is not None and task.is_alive():
            task.cancel()
            task.join(5.0)

    # ------------------------------------------------------------------ recordings
    def start_recording(self, name):
        with self._state:
            if self._record:
                raise Refused('すでに録画中です。')
            if self.mode == pb.MODE_REPLAY_MAPPING:
                raise Refused('録画データを再生している間は録画できません。')
        self._require_robot()
        name, directory = self.store.new_recording_dir(name)
        proc = ManagedProcess('record', ['ros2', 'bag', 'record', '-s', 'mcap', '-o', directory,
                                         *RECORD_TOPICS], self.log_dir)
        proc.start()
        with self._state:
            self._record = (proc, name, time.time())
        self.hub.publish(status=self.status())
        return name

    def stop_recording(self):
        with self._state:
            record, self._record = self._record, None
        if record is None:
            raise Refused('録画していません。')
        record[0].stop()
        self.hub.publish(status=self.status())

    def list_recordings(self):
        with self._state:
            record = self._record
        return self.store.list_recordings(*(record[1:] if record else (None, None)))

    def delete_recording(self, name):
        with self._state:
            if self._record and self._record[1] == name:
                raise Refused('録画中のデータは削除できません。先に録画を止めてください。')
            if self._replay and self._replay['name'] == name:
                raise Refused('再生中のデータは削除できません。')
        self.store.delete_recording(name)

    # ------------------------------------------------------------------ shutdown
    def shutdown(self):
        self._stopping.set()
        with self._switching:
            self._stop_mode()
            with self._state:
                record, self._record = self._record, None
            if record:
                record[0].stop()
