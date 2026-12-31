"""App logic with a scripted robot: driving, navigation tasks, places -> planning map."""
import math
import threading
import time

import numpy as np
import pytest
from brickpi_nav_api import nav_pb2 as pb

from test_scanmatch import TRUTH, off, room, see

from brickpi_navigation2 import app as app_module
from brickpi_navigation2 import scanmatch
from brickpi_navigation2.app import App, Refused
from brickpi_navigation2.mapimage import MapInfo
from brickpi_navigation2.store import Store, StoreError


class FakeRobot:
    def __init__(self):
        self.replay = False
        self.on_map = None
        self.is_online = True
        self.has_lidar = True
        self.has_imu = True
        self.has_motors = True
        self.pose = (0.0, 0.0, 0.0)
        self.driven, self.stops, self.goals, self.maps = [], 0, [], []
        self.results = []               # per goal: 'succeeded' | 'failed' | 'hang' (until cancelled)
        self.accept = True
        self.no_path_to = set()         # (x, y) the planner finds no way to
        self.scan = []                  # lidar points on the map: x0, y0, x1, y1, ...
        self.seen = []                  # the same in the robot's own frame: [[x, y], ...]
        self.moving = (0.0, 0.0)
        self.cleared = 0
        self.asked = []
        self.costs = None               # the planner's map (costs, resolution, origin x, origin y); None = no answer

    def online(self): return self.is_online
    def lidar_ok(self): return self.has_lidar
    def imu_ok(self): return self.has_imu
    def motors_ok(self): return self.has_motors
    def data_ages(self): return 0.0, 9.0, 60.0
    def link(self): return 40.0, 0.05
    def speed(self): return self.moving
    def path(self): return [(0.0, 0.0), (1.0, 0.5)]
    def clear_path(self): pass
    def replay_time(self): return 0.0
    def reset_replay(self): pass
    def map_pose(self): return self.pose
    def scan_points(self, frame='map', every=None):
        return np.asarray(self.scan if frame == 'map' else self.seen, dtype=np.float32).ravel()
    def drive(self, linear, angular): self.driven.append((linear, angular))
    def stop(self): self.stops += 1
    def unpublish_maps(self): pass
    def publish_maps(self, base, keep_out, info): self.maps.append((base, keep_out))
    def clear_costmaps(self): self.cleared += 1
    def planning_costs(self): return self.costs
    def call_service(self, *args): return None
    def navigation_active(self): return True

    def set_initial_pose(self, x, y, yaw, spread=None):
        self.initial, self.spread = (x, y, yaw), spread
        self.pose = (x, y, yaw)         # AMCL takes it over

    def has_path(self, x, y, yaw):
        self.asked.append((x, y))
        return (x, y) not in self.no_path_to

    def send_goal(self, x, y, yaw, on_feedback):
        if not self.accept:
            return None
        self.goals.append((x, y, yaw))
        on_feedback(type('Feedback', (), {'distance_remaining': 1.25})())
        return len(self.goals) - 1

    def goal_result(self, handle, poll, timeout=None):
        result = self.results[handle] if handle < len(self.results) else 'succeeded'
        if result != 'hang':
            poll()
            return result
        while not poll():
            time.sleep(0.01)
        return 'canceled'


@pytest.fixture
def setup(tmp_path):
    store = Store(str(tmp_path))
    store.new_map('家', np.zeros((200, 200), dtype=np.int8), MapInfo(200, 200, 0.03, -3.0, -3.0))
    robot = FakeRobot()
    app = App(robot, store, str(tmp_path / 'log'), log=lambda text: None)
    app_module.COSTMAP_REFRESH = 0.0
    app.mode, app.active_map = pb.MODE_NAVIGATION, '家'
    app._matcher, app._located = scanmatch.ScanMatcher(*store.load_map('家')), True      # a map without walls
    events = []
    app.hub.publish = lambda **kind: events.append(pb.Event(**kind))
    yield app, robot, store, events
    app.shutdown()


def nav_states(events):
    return [(e.nav.state, e.nav.waypoint_index) for e in events if e.WhichOneof('kind') == 'nav']


def wait_task(app):
    app._task.join(5.0)
    assert not app._task.is_alive()


def test_drive_scales_and_limits(setup):
    app, robot, _, _ = setup
    assert app.drive(1.0, -1.0, 0.0) == pytest.approx((0.075, -0.5))        # default scale 0.5
    assert app.drive(5.0, 0.5, 1.0) == pytest.approx((0.15, 0.5))           # stick clamped to 1
    assert app.drive(-1.0, 0.0, 9.0) == pytest.approx((-0.15, 0.0))         # scale clamped to 1
    assert robot.driven[-1] == pytest.approx((-0.15, 0.0))


def test_drive_is_refused_without_robot_or_during_replay(setup):
    app, robot, _, _ = setup
    robot.is_online = False
    with pytest.raises(Refused, match='通信できません'):
        app.drive(1, 0, 1)
    robot.is_online, app.mode = True, pb.MODE_REPLAY_MAPPING
    with pytest.raises(Refused, match='録画データ'):
        app.drive(1, 0, 1)
    assert robot.driven == []


def test_go_to_waypoint_reports_progress_and_success(setup):
    app, robot, store, events = setup
    place = store.save_place('家', {'name': '窓', 'kind': 'waypoint', 'x': 1.0, 'y': 2.0, 'yaw': 0.5})
    app.go_to_place(place['id'])
    wait_task(app)
    assert robot.goals == [(1.0, 2.0, 0.5)]
    assert nav_states(events) == [(pb.NAV_MOVING, 0), (pb.NAV_SUCCEEDED, 0)]
    moving = next(e.nav for e in events if e.WhichOneof('kind') == 'nav')
    assert moving.task == '「窓」へ移動' and moving.target_place_id == place['id']
    assert moving.distance_remaining == 1.25 and list(moving.path_xy) == [0.0, 0.0, 1.0, 0.5]


def test_furniture_goal_is_in_front_of_it_unless_an_approach_is_set(setup):
    app, robot, store, _ = setup
    sofa = store.save_place('家', {'name': 'ソファ', 'kind': 'furniture', 'x': 1.0, 'y': 0.0, 'yaw': math.pi,
                                  'size_x': 0.8, 'size_y': 1.6})
    app.go_to_place(sofa['id'])
    wait_task(app)
    x, y, yaw = robot.goals[-1]
    assert (x, y) == pytest.approx((1.0 - 0.4 - 0.35, 0.0)) and abs(yaw) < 1e-9     # facing the sofa
    store.save_place('家', {**sofa, 'approach': [0.2, 0.3, 1.0]})
    app.go_to_place(sofa['id'])
    wait_task(app)
    assert robot.goals[-1] == (0.2, 0.3, 1.0)


def test_refusals(setup):
    app, robot, store, _ = setup
    zone = store.save_place('家', {'name': '階段', 'kind': 'no_go', 'x': 0, 'y': 0, 'size_x': 1, 'size_y': 1})
    with pytest.raises(Refused, match='立入禁止'):
        app.go_to_place(zone['id'])
    with pytest.raises(Refused, match='充電台が登録されていません'):
        app.return_to_charger()
    robot.pose = None
    with pytest.raises(Refused, match='地図のどこにいるか分かりません'):
        app.go_to_pose(1, 1, 0, False)
    app.mode = pb.MODE_IDLE
    with pytest.raises(Refused, match='移動する'):
        app.go_to_pose(1, 1, 0, False)
    assert robot.goals == []


def test_route_visits_stops_in_order_and_fails_with_the_stop_name(setup):
    app, robot, store, events = setup
    ids = [store.save_place('家', {'name': n, 'kind': 'waypoint', 'x': float(i), 'y': 0.0})['id']
           for i, n in enumerate(['玄関', '台所', '寝室'])]
    route = store.save_route('家', {'name': '見回り', 'stops': [{'place_id': i} for i in ids]})
    robot.results = ['succeeded', 'failed']
    app.follow_route(route['id'], False)
    wait_task(app)
    assert [g[0] for g in robot.goals] == [0.0, 1.0]
    assert nav_states(events) == [(pb.NAV_MOVING, 0), (pb.NAV_MOVING, 1), (pb.NAV_FAILED, 1)]
    failed = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert '台所' in failed.message and failed.task == '巡回「見回り」 2/3' and failed.waypoint_count == 3


def test_route_loops_until_cancelled_and_waits_at_stops(setup):
    app, robot, store, events = setup
    ids = [store.save_place('家', {'name': n, 'kind': 'waypoint', 'x': float(i), 'y': 0.0})['id']
           for i, n in enumerate('AB')]
    route = store.save_route('家', {'name': 'r', 'stops': [{'place_id': ids[0], 'wait': 0.05},
                                                           {'place_id': ids[1]}]})
    robot.results = ['succeeded', 'succeeded', 'succeeded', 'hang']
    app.follow_route(route['id'], True)
    deadline = time.monotonic() + 5
    while len(robot.goals) < 4 and time.monotonic() < deadline:
        time.sleep(0.01)
    assert [g[0] for g in robot.goals] == [0.0, 1.0, 0.0, 1.0]
    app.cancel_navigation()
    assert not app._task.is_alive()
    states = nav_states(events)
    assert (pb.NAV_WAITING, 0) in states and states[-1] == (pb.NAV_CANCELED, 1)


def test_last_stop_of_a_single_run_does_not_wait(setup):
    app, robot, store, events = setup
    place = store.save_place('家', {'name': 'A', 'kind': 'waypoint', 'x': 0.5, 'y': 0.0})
    route = store.save_route('家', {'name': 'r', 'stops': [{'place_id': place['id'], 'wait': 60}]})
    app.follow_route(route['id'], False)
    wait_task(app)          # would time out if it waited the 60 s
    assert nav_states(events)[-1] == (pb.NAV_SUCCEEDED, 0)


def test_new_goal_and_manual_driving_cancel_the_running_task(setup):
    app, robot, _, events = setup
    robot.results = ['hang', 'hang']
    app.go_to_pose(1.0, 0.0, 0.0, False)
    first = app._task
    app.go_to_pose(2.0, 0.0, 0.0, False)
    assert not first.is_alive() and app._task.is_alive()
    app.drive(0.5, 0.0, 1.0)
    assert robot.driven                     # the stick is obeyed at once ...
    wait_task(app)                          # ... and the trip winds down by itself
    assert [s for s, _ in nav_states(events)].count(pb.NAV_CANCELED) == 2


def test_stop_stops_the_robot_before_it_waits_for_the_trip_to_end(setup):
    app, robot, _, _ = setup
    robot.results = ['hang']
    app.go_to_pose(1.0, 0.0, 0.0, False)
    trip_alive, plain = [], robot.stop
    robot.stop = lambda: (trip_alive.append(app._task.is_alive()), plain())
    app.stop()
    assert trip_alive == [True] and not app._task.is_alive()


def test_stop_cancels_and_stops(setup):
    app, robot, _, _ = setup
    robot.results = ['hang']
    app.go_to_pose(1.0, 0.0, 0.0, False)
    app.stop()
    assert not app._task.is_alive() and robot.stops == 1


def test_nav2_not_answering_is_a_failure_not_a_hang(setup):
    app, robot, _, events = setup
    robot.accept = False
    app.go_to_pose(1.0, 0.0, 0.0, False)
    wait_task(app)
    assert nav_states(events) == [(pb.NAV_FAILED, 0)]


def test_ignore_yaw_faces_the_direction_of_travel(setup):
    app, robot, _, _ = setup
    robot.pose = (1.0, 1.0, 3.0)
    app.go_to_pose(1.0, 3.0, 0.0, True)
    wait_task(app)
    assert robot.goals[-1][2] == pytest.approx(math.pi / 2)


def test_places_are_drawn_into_the_keep_out_map_only(setup):
    app, robot, store, events = setup
    store_place = {'name': '棚', 'kind': 'furniture', 'x': 0.0, 'y': 0.0, 'yaw': 0.0, 'size_x': 0.3, 'size_y': 0.6}
    app.save_place('家', store_place)
    base, keep_out = robot.maps[-1]
    assert base is None                                     # the map AMCL uses is not touched
    rows, cols = np.where(keep_out == 100)
    assert len(rows) == 10 * 20                             # 0.3 x 0.6 m at 0.03 m per cell
    assert (keep_out == -1).sum() == keep_out.size - 200    # and nothing else: the walls are not Nav2's to keep
    assert (app._plan_map[0] == 100).sum() == 200           # the server's own checks see walls and furniture
    assert {e.WhichOneof('kind') for e in events} >= {'places', 'routes'}
    app.save_place('家', {'name': '点', 'kind': 'waypoint', 'x': 1.0, 'y': 1.0})
    assert (robot.maps[-1][1] == 100).sum() == 200          # a waypoint is not an obstacle
    app.mode = pb.MODE_IDLE
    count = len(robot.maps)
    app.save_place('家', {**store_place, 'name': '机'})
    assert len(robot.maps) == count                         # editing while idle publishes nothing


def test_active_map_cannot_be_deleted_and_rename_follows(setup):
    app, _, store, _ = setup
    with pytest.raises(Refused, match='使用中'):
        app.delete_map('家')
    app.rename_map('家', '自宅')
    assert app.active_map == '自宅' and store.has_map('自宅')


def test_snapshot_starts_with_status_and_map_then_places(setup):
    app, _, _, _ = setup
    kinds = [e.WhichOneof('kind') for e in app.snapshot()]
    assert kinds == ['status', 'map', 'nav', 'places', 'routes']
    app.active_map = ''
    assert [e.WhichOneof('kind') for e in app.snapshot()] == ['status', 'map', 'nav']


def test_place_proto_round_trip():
    place = {'id': 'p1', 'name': 'ソファ', 'kind': 'furniture', 'x': 1.0, 'y': -2.0, 'yaw': 0.5,
             'size_x': 0.8, 'size_y': 1.6, 'icon': 'sofa', 'approach': [0.1, 0.2, 0.3]}
    assert app_module.place_from_pb(app_module.place_to_pb(place)) == place
    place['approach'] = None
    assert app_module.place_from_pb(app_module.place_to_pb(place)) == place


def test_no_lidar_blocks_mapping_and_goals_but_not_manual_driving(setup):
    app, robot, _, _ = setup
    robot.has_lidar = False
    for call in (lambda: app.start_mapping(), lambda: app.start_navigation('家'),
                 lambda: app.go_to_pose(1, 1, 0, False)):
        with pytest.raises(Refused, match='LiDAR'):
            call()
    assert app.drive(1, 0, 1)[0] == pytest.approx(0.15)
    assert [w[:5] for w in app.status().warnings] == ['LiDAR']
    robot.has_lidar = True
    assert not app.status().warnings and app.status().mode_detail == ''


def test_warnings_name_every_silent_sensor_while_the_robot_is_reachable(setup):
    app, robot, _, _ = setup
    robot.has_lidar = robot.has_imu = False
    assert len(app.status().warnings) == 2
    robot.has_lidar = True
    assert len(app.status().warnings) == 1 and 'IMU' in app.status().warnings[0]
    app.go_to_pose(1, 1, 0, False)          # no IMU: less accurate, but not refused
    app._task.join(5.0)
    app.mode = pb.MODE_REPLAY_MAPPING       # working from a recording: the robot does not matter
    assert not app.status().warnings
    app.mode = pb.MODE_NAVIGATION
    robot.is_online = False                 # nothing arrives at all: that is one problem, not three
    assert not app.status().warnings


def test_a_silent_motor_board_is_named_and_nothing_is_sent_to_the_wheels(setup):
    app, robot, _, _ = setup
    robot.has_motors = False                # the position estimate still arrives: the robot is 'online'
    assert app.status().robot_online and ['BrickPi' in w for w in app.status().warnings] == [True]
    for call in (lambda: app.drive(1, 0, 1), lambda: app.go_to_pose(1, 1, 0, False)):
        with pytest.raises(Refused, match='モーターの基板'):
            call()
    assert robot.driven == [] and robot.goals == []
    robot.has_motors = True
    assert not app.status().warnings and app.drive(1, 0, 1)[0] == pytest.approx(0.15)


def test_a_trip_ends_at_once_with_the_reason_when_the_motor_board_falls_silent(setup):
    app, robot, _, events = setup
    robot.results = ['hang']                # Nav2 would go on trying
    app.go_to_pose(1, 1, 0, False)
    time.sleep(0.2)
    assert app._task.is_alive()
    robot.has_motors = False
    app._task.join(5.0)
    last = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert not app._task.is_alive() and last.state == pb.NAV_FAILED and 'モーターの基板' in last.message


def test_start_pose_prefers_last_pose_then_charger_then_map_start(setup):
    app, _, store, _ = setup
    assert app._start_pose('家', store.list_places('家')) == (0.0, 0.0, 0.0)
    store.save_place('家', {'name': '充電台', 'kind': 'charger', 'x': 1.0, 'y': 0.5, 'yaw': 1.5})
    assert app._start_pose('家', store.list_places('家')) == (1.0, 0.5, 1.5)
    app.ready = True
    app.robot.pose = (2.0, -1.0, 0.25)
    app._remember_pose()
    assert app._start_pose('家', store.list_places('家')) == [2.0, -1.0, 0.25]
    app.mode = pb.MODE_IDLE             # not navigating: the pose on screen is not on this map
    app.robot.pose = (9.0, 9.0, 0.0)
    app._remember_pose()
    assert store.last_pose('家') == [2.0, -1.0, 0.25]


def test_a_goal_without_a_path_is_refused_before_anything_moves(setup):
    app, robot, store, events = setup
    grid = np.zeros((200, 200), dtype=np.int8)          # 6 m x 6 m around the origin, cells of 3 cm
    grid[:, 150:] = -1                                  # unknown beyond x = 1.5
    grid[100:120, 120] = 100                            # a wall at x = 0.6, y = 0 .. 0.6
    app._plan_map = (grid, MapInfo(200, 200, 0.03, -3.0, -3.0))
    robot.results = ['hang']
    app.go_to_pose(-1.0, -1.0, 0.0, False)              # on its way somewhere
    robot.no_path_to = {(1.0, 1.0), (2.0, 0.0), (0.5, 0.3)}
    with pytest.raises(Refused, match='道が見つかりません'):
        app.go_to_pose(1.0, 1.0, 0.0, False)
    assert not app._task.is_alive()                     # the old trip was stopped for the new request
    with pytest.raises(Refused, match='地図の外'):
        app.go_to_pose(2.0, 0.0, 0.0, False)
    with pytest.raises(Refused, match='壁・家具・立入禁止エリアに近すぎます。30 cm'):
        app.go_to_pose(0.5, 0.3, 0.0, False)
    robot.no_path_to = {(1.0, 1.0)}
    with pytest.raises(Refused, match='近すぎます。30 cm'):     # 25 cm from the wall: a way there, no room to turn
        app.go_to_pose(0.35, 0.3, 0.0, False)
    with pytest.raises(Refused, match='地図の外'):               # whatever the planner would make of it
        app.go_to_pose(2.0, 0.0, 0.0, False)
    assert len(robot.goals) == 1
    robot.results = ['hang']
    app.go_to_pose(0.25, 0.3, 0.0, False)                       # 35 cm from the wall is fine
    assert robot.goals[-1] == (0.25, 0.3, 0.0)
    app.cancel_navigation()
    robot.pose = (0.75, 0.3, 0.0)                       # the robot itself stands 14 cm from the wall
    with pytest.raises(Refused, match='すぐそばに壁や物'):
        app.go_to_pose(1.0, 1.0, 0.0, False)
    robot.pose = (-1.0, -1.0, 0.0)                      # in the open, but a box stands 15 cm from it
    robot.scan = [-0.85, -1.0, -0.85, -0.98, -0.85, -1.02, 2.0, 2.0]
    with pytest.raises(Refused, match='すぐそばに壁や物'):
        app.go_to_pose(1.0, 1.0, 0.0, False)
    robot.scan = [-0.85, -1.0, 2.0, 2.0]                # one stray point is not a box
    with pytest.raises(Refused, match='道が見つかりません'):
        app.go_to_pose(1.0, 1.0, 0.0, False)
    assert len(robot.goals) == 2                        # nothing but the two good trips was ever sent


def test_only_what_the_planner_still_counts_hems_the_robot_in(setup):
    app, robot, store, events = setup
    grid = np.zeros((200, 200), dtype=np.int8)
    grid[95:105, 105] = 100                             # on the saved map, a wall 15 cm in front of the robot
    app._plan_map = (grid, MapInfo(200, 200, 0.03, -3.0, -3.0))
    robot.no_path_to = {(1.0, 1.0)}

    def refused(reason):
        with pytest.raises(Refused, match=reason):
            app.go_to_pose(1.0, 1.0, 0.0, False)
    refused('すぐそばに壁や物があって、動き出せません')      # Nav2 does not say: the saved map is all there is to go by
    costs = np.zeros((200, 200), dtype=np.uint8)
    robot.costs = (costs, 0.03, -3.0, -3.0)             # the lidars look through that wall: not on the planner's map
    refused('道が見つかりません')
    costs[90:111, 90:111] = 253                         # the planner has something on every side of the robot
    refused('すぐそばに壁や物があって、動き出せません')
    costs[99:102, 99:102] = 0                           # ... and leaves it a pocket of 9 cm
    refused('すぐそばに壁や物があって、動き出せません')
    costs[100, 100:140] = 0                             # a way out of the pocket: the trouble is further on
    refused('道が見つかりません')
    robot.costs = (costs, 0.03, 5.0, 5.0)               # a map the robot is not on tells nothing: the saved map again
    refused('すぐそばに壁や物があって、動き出せません')
    assert robot.goals == []


def test_furniture_with_no_room_in_front_says_so(setup):
    app, robot, store, events = setup
    grid = np.zeros((200, 200), dtype=np.int8)
    grid[100:140, 120] = 100                            # a wall at x = 0.6, y = 0 .. 1.2
    app._plan_map = (grid, MapInfo(200, 200, 0.03, -3.0, -3.0))
    shelf = store.save_place('家', {'name': '棚', 'kind': 'furniture', 'x': 0.0, 'y': 0.6, 'yaw': 0.0,
                                   'size_x': 0.2, 'size_y': 0.4})          # its front is 50 cm from the wall
    with pytest.raises(Refused, match='「棚」の手前（ロボットが止まる場所）は壁・家具・立入禁止エリアに近すぎます'):
        app.go_to_place(shelf['id'])                    # the robot would stop 15 cm from the wall
    assert robot.goals == []
    store.save_place('家', dict(shelf, yaw=math.pi))    # turned round, the room in front is open
    app.go_to_place(shelf['id'])
    wait_task(app)
    assert robot.goals == [pytest.approx((-0.45, 0.6, 0.0))]


def test_a_trip_that_fails_says_why_if_the_planner_knows(setup):
    app, robot, store, events = setup
    place = store.save_place('家', {'name': '窓', 'kind': 'waypoint', 'x': 1.0, 'y': 2.0, 'yaw': 0.0})
    robot.results = ['failed']
    asked = []

    def has_path(x, y, yaw):                            # a way at first, none after the robot gave up
        asked.append((x, y))
        return len(asked) == 1
    robot.has_path = has_path
    robot.scan = [0.15, 0.0, 0.15, 0.02, 0.15, -0.02]   # it stopped right in front of something
    app.go_to_place(place['id'])
    wait_task(app)
    failed = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert failed.state == pb.NAV_FAILED and 'すぐそばに壁や物' in failed.message
    robot.results = ['failed', 'failed']
    robot.has_path = lambda x, y, yaw: True             # the planner still sees a way, but it stands too near
    app.go_to_place(place['id'])
    wait_task(app)
    failed = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert '進めなくなりました' in failed.message
    robot.results, robot.scan = ['failed'] * 3, []      # nothing near, a way exists: the plain message
    app.go_to_place(place['id'])
    wait_task(app)
    failed = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert 'たどり着けませんでした' in failed.message


def test_a_trip_that_ends_at_its_goal_without_the_last_turn_has_arrived(setup):
    app, robot, store, events = setup
    a = store.save_place('家', {'name': '窓', 'kind': 'waypoint', 'x': 1.0, 'y': 0.0, 'yaw': 1.5})
    b = store.save_place('家', {'name': '棚', 'kind': 'waypoint', 'x': 2.0, 'y': 0.0, 'yaw': 0.0})
    route = store.save_route('家', {'name': '見回り', 'stops': [{'place_id': a['id'], 'wait': 0.0},
                                                             {'place_id': b['id'], 'wait': 0.0}]})
    robot.results = ['failed']                          # Nav2 gave up ...
    robot.pose = (0.93, 0.05, 0.2)                      # ... 9 cm from the first stop, facing another way
    app.follow_route(route['id'], False)
    wait_task(app)
    assert robot.goals == [(1.0, 0.0, 1.5), (2.0, 0.0, 0.0)]       # the route went on
    assert nav_states(events)[-1] == (pb.NAV_SUCCEEDED, 1)
    notices = [e.notice for e in events if e.WhichOneof('kind') == 'notice']
    assert len(notices) == 1 and notices[0].level == pb.Notice.WARNING
    assert '窓' in notices[0].text and '向きは合わせられませんでした' in notices[0].text
    robot.results, robot.pose = ['failed'] * 3, (0.8, 0.0, 0.0)    # 20 cm short is not there
    app.go_to_place(a['id'])
    wait_task(app)
    assert nav_states(events)[-1] == (pb.NAV_FAILED, 0)


def test_planner_that_cannot_be_asked_does_not_block_a_goal(setup):
    app, robot, _, events = setup
    robot.has_path = lambda x, y, yaw: None
    app.go_to_pose(1.0, 1.0, 0.0, False)
    wait_task(app)
    assert robot.goals == [(1.0, 1.0, 0.0)]


def test_route_stops_at_the_first_stop_that_cannot_be_reached(setup):
    app, robot, store, events = setup
    a = store.save_place('家', {'name': '窓', 'kind': 'waypoint', 'x': 1.0, 'y': 0.0, 'yaw': 0.0})
    b = store.save_place('家', {'name': '物置', 'kind': 'waypoint', 'x': 2.0, 'y': 0.0, 'yaw': 0.0})
    route = store.save_route('家', {'name': '見回り', 'stops': [{'place_id': a['id'], 'wait': 0.0},
                                                             {'place_id': b['id'], 'wait': 0.0}]})
    robot.no_path_to = {(2.0, 0.0)}
    app.follow_route(route['id'], False)
    wait_task(app)
    assert robot.goals == [(1.0, 0.0, 0.0)]             # drove to the first stop only
    assert nav_states(events) == [(pb.NAV_MOVING, 0), (pb.NAV_FAILED, 1)]
    failed = [e.nav for e in events if e.WhichOneof('kind') == 'nav'][-1]
    assert '物置' in failed.message and '道が見つかりません' in failed.message


# ---------------------------------------------------------------------- where the robot is on the map
@pytest.fixture
def home(setup):
    """The robot stands at TRUTH in the furnished room of test_scanmatch.py and sees it."""
    app, robot, store, events = setup
    grid, info = room()
    store.new_map('部屋', grid, info)
    app.active_map, app._matcher = '部屋', scanmatch.ScanMatcher(grid, info)
    robot.pose, robot.seen = TRUTH, see(grid, info, TRUTH)
    return app, robot, store, events


class FakeProcess:
    name = 'navigation'
    def running(self): return True
    def stop(self): return True
    def log_tail(self): return ''


def start_navigation(app, name):
    """Start navigation with the launch replaced; returns the launch command."""
    commands = []
    app._launch = lambda _, command: commands.append(command) or FakeProcess()
    app.start_navigation(name)
    deadline = time.monotonic() + 10.0
    while not (app.ready and commands) and time.monotonic() < deadline:
        time.sleep(0.02)
    assert app.ready and app.mode == pb.MODE_NAVIGATION
    return {k: float(v) for k, v in (word.split(':=') for word in commands[0] if ':=' in word)}


def test_navigation_starts_where_the_lidars_see_the_robot_not_where_it_was_remembered(home):
    app, robot, store, _ = home
    app.mode = pb.MODE_IDLE
    store.save_last_pose('部屋', (-1.5, 1.0, 2.0))             # it was carried since
    start = start_navigation(app, '部屋')
    assert off((start['initial_x'], start['initial_y'], start['initial_yaw']), TRUTH) == pytest.approx((0, 0), abs=1.0)
    assert math.hypot(start['initial_x'] - TRUTH[0], start['initial_y'] - TRUTH[1]) < 0.03
    assert app.status().localized


def test_navigation_asks_the_user_when_the_lidars_cannot_tell(setup):
    app, robot, store, _ = setup
    grid, info = room(plain=True)                               # four bare walls look the same from two places
    store.new_map('空き部屋', grid, info)
    robot.seen, app.mode = see(grid, info, (0.6, 0.15, 0.35)), pb.MODE_IDLE
    start = start_navigation(app, '空き部屋')
    assert (start['initial_x'], start['initial_y'], start['initial_yaw']) == (0.0, 0.0, 0.0)   # nothing better known
    assert not app.status().localized
    with pytest.raises(Refused, match='地図のどこにいるか分かりません'):
        app.go_to_pose(1.0, 0.0, 0.0, False)
    app.set_initial_pose(0.8, 0.0, 0.6)                         # the user knows which of the two it is
    assert app.status().localized and off(robot.initial, (0.6, 0.15, 0.35))[0] < 0.03
    app.go_to_pose(1.0, 0.0, 0.0, False)
    wait_task(app)
    assert robot.goals == [(1.0, 0.0, 0.0)]


def test_the_place_where_mapping_ended_is_remembered_for_navigation(setup):
    app, robot, store, _ = setup
    grid, info = room()
    app.mode, app._map, robot.pose = pb.MODE_MAPPING, (grid, info), (0.8, -0.4, 0.7)
    name = app.finish_mapping('できたて')
    assert store.last_pose(name) == pytest.approx((0.8, -0.4, 0.7))
    app.mode, app._map = pb.MODE_REPLAY_MAPPING, (grid, info)   # a recording ends where it was made, not here
    assert app._switching.acquire(timeout=5.0)                  # (the first save has returned to idle)
    app._switching.release()
    app.mode, app._map = pb.MODE_REPLAY_MAPPING, (grid, info)
    assert store.last_pose(app.finish_mapping('録画から')) is None


def test_a_position_the_user_points_at_is_settled_by_the_lidars(home):
    app, robot, _, events = home
    app._located = False
    app.set_initial_pose(TRUTH[0] + 0.35, TRUTH[1] - 0.30, TRUTH[2] + 0.7)     # a finger on a small picture
    assert off(robot.initial, TRUTH)[0] < 0.03 and off(robot.initial, TRUTH)[1] < 1.0
    assert robot.spread == app_module.FOUND and robot.cleared == 1
    assert app.status().localized
    assert [e.status.localized for e in events if e.WhichOneof('kind') == 'status'][-1]


def test_pointing_at_a_wrong_place_when_the_lidars_know_better(home):
    app, robot, _, _ = home
    app._located = False
    said = app.set_initial_pose(-2.0, 1.2, 0.0)
    assert '指定とは違う場所' in said and off(robot.initial, TRUTH)[0] < 0.03 and app.status().localized
    said = app.set_initial_pose(TRUTH[0], TRUTH[1], TRUTH[2] + math.pi)         # the right place, facing backwards
    assert '指定とは違う場所' in said and off(robot.initial, TRUTH)[1] < 1.0
    assert app.set_initial_pose(TRUTH[0] + 0.1, TRUTH[1], TRUTH[2]) is None      # pointed at well enough: no remark
    robot.has_lidar = False
    with pytest.raises(Refused, match='LiDAR'):
        app.set_initial_pose(*TRUTH)


def test_a_position_that_fits_nowhere_near_is_refused_and_changes_nothing(setup):
    app, robot, store, _ = setup
    grid, info = room(plain=True)                               # two places fit; the one pointed at is neither
    app._matcher, app._located = scanmatch.ScanMatcher(grid, info), False
    robot.seen = see(grid, info, (0.6, 0.15, 0.35))
    with pytest.raises(Refused, match='レーザーの見え方が地図と合いません'):
        app.set_initial_pose(-2.0, -1.2, 1.6)
    assert not hasattr(robot, 'initial') and robot.cleared == 0 and not app.status().localized


def test_where_the_lidars_see_too_little_the_user_is_taken_at_their_word(home):
    app, robot, _, _ = home
    app._located, robot.seen = False, robot.seen[:20]
    app.set_initial_pose(1.0, 0.5, 0.3)
    assert robot.initial == (1.0, 0.5, 0.3) and robot.spread == app_module.POINTED_SPREAD
    assert app.status().localized


def test_before_a_trip_a_carried_robot_is_found_again(home):
    app, robot, _, events = home
    robot.pose = (-1.5, 1.0, 2.0)                               # what AMCL still believes
    app.go_to_pose(1.5, -1.0, 0.0, False)
    wait_task(app)
    assert off(robot.initial, TRUTH)[0] < 0.03 and robot.spread == app_module.FOUND and robot.cleared == 1
    assert robot.goals == [(1.5, -1.0, 0.0)]
    notices = [e.notice for e in events if e.WhichOneof('kind') == 'notice']
    assert [n.level for n in notices] == [pb.Notice.INFO] and '合わせ直しました' in notices[0].text


def test_before_a_trip_small_differences_are_left_alone_and_a_rolling_robot_is_not_checked(home):
    app, robot, _, events = home
    robot.pose = (TRUTH[0] + 0.05, TRUTH[1] - 0.04, TRUTH[2] + 0.05)
    app.go_to_pose(1.5, -1.0, 0.0, False)
    wait_task(app)
    robot.pose, robot.moving = (-1.5, 1.0, 2.0), (0.1, 0.0)     # what it saw a moment ago is elsewhere by now
    app.go_to_pose(1.5, -1.0, 0.0, False)
    wait_task(app)
    assert not hasattr(robot, 'initial') and len(robot.goals) == 2
    assert not [e for e in events if e.WhichOneof('kind') == 'notice']


def test_before_a_trip_a_drift_is_put_right_without_a_word(home):
    app, robot, _, events = home
    robot.pose = (TRUTH[0] + 0.14, TRUTH[1] + 0.10, TRUTH[2] - 0.15)
    app.go_to_pose(1.5, -1.0, 0.0, False)
    wait_task(app)
    assert off(robot.initial, TRUTH)[0] < 0.03 and robot.goals == [(1.5, -1.0, 0.0)]
    assert not [e for e in events if e.WhichOneof('kind') == 'notice']


def test_a_trip_does_not_start_when_the_lidars_contradict_the_position(setup):
    app, robot, store, events = setup
    grid, info = room(plain=True)
    app._matcher = scanmatch.ScanMatcher(grid, info)
    robot.seen, robot.pose = see(grid, info, (0.6, 0.15, 0.35)), (-2.0, -1.2, 1.6)    # fits neither of the two
    with pytest.raises(Refused, match='地図のどこにいるか分かりません'):
        app.go_to_pose(1.0, 0.0, 0.0, False)
    assert robot.goals == [] and not hasattr(robot, 'initial')
    assert not app.status().localized
    assert not [e.status.localized for e in events if e.WhichOneof('kind') == 'status'][-1]


def test_cleaned_up_map_picture_is_checked_and_saved(setup):
    app, _, store, _ = setup
    grey = np.full((200, 200), 254, dtype=np.uint8)
    grey[0, :] = 0                                  # top row of the picture: a wall
    grey[5:8, 5:8] = 205
    with pytest.raises(Refused, match='使用中'):
        app.save_map_image('家', 200, 200, grey.tobytes())
    app.mode, app.active_map = pb.MODE_IDLE, ''
    with pytest.raises(Refused, match='大きさ'):
        app.save_map_image('家', 200, 199, grey.tobytes())
    with pytest.raises(StoreError, match='大きさ'):
        app.save_map_image('家', 100, 400, grey.tobytes())
    bad = grey.copy()
    bad[3, 3] = 100
    with pytest.raises(Refused, match='読み取れません'):
        app.save_map_image('家', 200, 200, bad.tobytes())
    app.save_map_image('家', 200, 200, grey.tobytes())
    grid, _ = store.load_map('家')
    assert (grid[199, :] == 100).all() and (grid[192:195, 5:8] == -1).all() and grid[100, 100] == 0
    app.restore_map('家')
    assert (store.load_map('家')[0] == 0).all()
    with pytest.raises(Refused, match='変更されていません'):
        app.restore_map('家')


# ------------------------------------------------------------------ connection to the robot
class FakeAgent:
    address = '10.0.0.5'

    def __init__(self):
        self.state = {'programs': 'running', 'motor_board': True, 'lidar_front': True, 'lidar_rear': True,
                      'imu': True}
        self.restarts = 0
        self.asked = []
        self.parts_alone = True     # False: the robot restarts everything although parts were named

    def status(self):
        return self.state

    def restart(self, parts=()):
        self.restarts += 1
        self.asked.append(list(parts) or 'all')
        return ','.join(parts) if parts and self.parts_alone else 'all'


def test_robot_link_and_restart_when_idle(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    link = app.robot_link()
    assert link['reachable'] and link['can_restart'] and link['advice'] == ''
    app.restart_robot()
    assert app.agent.restarts == 1


def test_restart_also_works_when_no_data_arrives(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.agent.state = dict(app.agent.state, programs='stopped')
    robot.is_online = False
    assert app.robot_link()['can_restart']
    app.restart_robot()
    assert app.agent.restarts == 1


def test_restart_is_refused_when_the_robot_does_not_answer(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.agent.state = None
    assert not app.robot_link()['can_restart']
    with pytest.raises(Refused, match='届かない'):
        app.restart_robot()
    assert app.agent.restarts == 0


def test_restart_is_refused_while_mapping(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.mode = pb.MODE_MAPPING
    link = app.robot_link()
    assert not link['can_restart'] and '地図を作っている間' in link['restart_blocked']
    with pytest.raises(Refused, match='地図を作っている間'):
        app.restart_robot()
    assert app.agent.restarts == 0


def test_restart_during_navigation_ends_navigation_first(setup):
    app, robot, _, events = setup
    app.agent = FakeAgent()
    app.restart_robot()
    assert app.agent.restarts == 1
    assert app.mode == pb.MODE_IDLE
    assert any(e.WhichOneof('kind') == 'notice' and '移動モードを終了' in e.notice.text for e in events)


def test_after_a_restart_programs_without_data_count_as_starting(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.mode = pb.MODE_IDLE
    robot.is_online = False
    assert app.robot_link()['programs'] == 'running'            # long after any restart: a real problem
    app.restart_robot()
    link = app.robot_link()
    assert link['programs'] == 'starting' and '起動して' in link['advice']
    robot.is_online = True
    assert app.robot_link()['programs'] == 'running'


def test_only_the_part_that_is_down_is_restarted_and_navigation_goes_on(setup):
    app, robot, _, events = setup
    app.agent = FakeAgent()
    robot.has_motors = False
    link = app.robot_link()
    assert link['can_restart'] and 'モーター）だけ' in link['restart_plan']
    app.restart_robot()
    assert app.agent.asked == [['motors']]
    assert app.mode == pb.MODE_NAVIGATION and robot.stops >= 1
    link = app.robot_link()
    assert link['programs'] == 'starting' and not link['data_arriving'] and 'モーター' in link['advice']
    robot.has_motors = True
    app._restart_asked -= 3.0               # the two seconds in which old data may still arrive are over
    link = app.robot_link()
    assert link['programs'] == 'running' and link['data_arriving']


def test_parts_can_be_restarted_while_mapping(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.mode = pb.MODE_MAPPING
    robot.has_imu = False
    assert app.robot_link()['can_restart']
    app.restart_robot()
    assert app.agent.asked == [['imu']]


def test_a_lidar_without_power_is_not_restarted(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.agent.state = dict(app.agent.state, lidar_front=False, lidar_rear=False)
    robot.has_lidar = False
    link = app.robot_link()
    assert not link['can_restart'] and '電源' in link['restart_blocked']
    with pytest.raises(Refused, match='電源'):
        app.restart_robot()
    assert app.agent.restarts == 0
    robot.has_motors = False                # the motors are restarted, the lidar is left alone
    app.restart_robot()
    assert app.agent.asked == [['motors']]


def test_an_imu_that_is_gone_from_usb_needs_everything_restarted(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.agent.state = dict(app.agent.state, imu=False)
    robot.has_imu = False
    app.restart_robot()
    assert app.agent.asked == ['all'] and app.mode == pb.MODE_IDLE


def test_navigation_ends_when_the_robot_restarts_everything_instead_of_the_parts(setup):
    app, robot, _, _ = setup
    app.agent = FakeAgent()
    app.agent.parts_alone = False
    robot.has_motors = False
    app.restart_robot()
    assert app.agent.asked == [['motors']] and app.mode == pb.MODE_IDLE
