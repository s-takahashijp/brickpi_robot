import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';

import '../../generated/nav.pb.dart' as pb;
import '../../geometry/map_geometry.dart';
import '../pb_ext.dart';
import '../robot_api.dart';
import 'fake_world.dart';
import 'png_encoder.dart';

/// A complete stand-in for the navigation server, living in memory.
///
/// It simulates a small robot in a two-room home ([FakeWorld.demoHome]): the
/// robot moves when it is driven or sent to a goal, its lidar sees the walls,
/// a map grows while "mapping", switching modes takes about two seconds, and
/// maps, places, routes and recordings can be created, changed and deleted.
///
/// Used for the demo mode (`?demo=1`) and by the widget tests. It follows the
/// rules written in nav.proto, and answers with `Ack.ok == false` plus a
/// sentence where the real server would.
class FakeRobotApi implements RobotApi {
  FakeRobotApi({
    FakeWorld? world,
    this.tick = const Duration(milliseconds: 50),
    this.switchTime = const Duration(seconds: 2),
    this.latency = const Duration(milliseconds: 20),
    DateTime Function()? now,
    int seed = 7,
    bool withDemoContent = true,
    this.lidarSilent = false,
  }) : world = world ?? FakeWorld.demoHome(),
       _now = now ?? DateTime.now,
       _random = math.Random(seed) {
    if (withDemoContent) _addDemoContent();
  }

  /// The sentence the server reports in `SystemStatus.warnings` while the
  /// lidar delivers nothing.
  static const String lidarWarning = 'LiDAR のデータが届いていません。LiDAR の電源とケーブルを確認してください。';

  /// Simulates a lidar that is switched off: the status carries
  /// [lidarWarning], no lidar points arrive, and everything that needs the
  /// lidar (making a map, moving on a map) is refused with that sentence.
  /// Driving by hand keeps working.
  bool lidarSilent;

  /// What the server answers while the robot does not respond.
  static const String robotOfflineMessage = 'ロボットが応答していません。電源と Wi-Fi を確認してください';

  /// False simulates a robot that is switched off or out of reach of the
  /// Wi-Fi: the status says so, no lidar points arrive, it cannot be driven,
  /// and making a map or moving on one is refused with
  /// [robotOfflineMessage]. Warnings are only reported while it is online.
  bool robotOnline = true;

  /// True simulates a robot whose computer runs but whose programs are
  /// stopped: no data arrives until [restartRobot] starts them.
  bool programsStopped = false;

  /// True simulates a motor board that does not answer: the data of the
  /// sensors still arrives, the status carries [motorBoardWarning].
  bool motorBoardSilent = false;

  /// When not empty, the server does not offer a restart
  /// (`RobotLink.can_restart` is false) and gives this sentence as the
  /// reason; [restartRobot] is refused with it.
  String restartBlocked = '';

  /// When not empty, [restartRobot] is refused with this sentence although
  /// `RobotLink.can_restart` is true (tests).
  String restartRefusal = '';

  /// How long the robot's programs take to start in [restartRobot].
  Duration restartTime = const Duration(seconds: 4);

  /// The network address the simulated robot is said to have.
  static const String robotAddress = '192.168.1.50';

  /// The sentences of `RobotLink.advice` and of the warnings.
  static const String unreachableAdvice = 'ロボットのコンピューターが応答していません。ロボットの電源が入っているか、Wi-Fi につながっているか確認してください。';
  static const String stoppedAdvice = 'ロボットのプログラムが止まっています。「接続する」を押すと起動します。';
  static const String startingAdvice = 'ロボットのプログラムを起動しています。30 秒ほどお待ちください。';
  static const String motorBoardWarning = 'モーターの基板が応答していません。ロボットの電池と基板のケーブルを確認してください。';
  static const String unreachableBlocked = 'ロボットのコンピューターに届かないため、プログラムを起動できません。';

  /// The robot's data arrives this many seconds later than usual (a slow
  /// wireless link). For tests.
  double extraLinkDelay = 0;

  final FakeWorld world;

  /// Step of the simulation.
  final Duration tick;

  /// How long a change of mode takes.
  final Duration switchTime;

  /// Delay of every answer, like a network would add.
  final Duration latency;

  final DateTime Function() _now;
  final math.Random _random;

  // ---- the robot -----------------------------------------------------------
  static const double _length = 0.24;
  static const double _width = 0.18;
  static const double _originToFront = 0.15;
  static const double _maxLinear = 0.30;
  static const double _maxAngular = 1.6;
  static const double _bodyRadius = 0.13;
  static const double _bodyCenterAhead = _originToFront - _length / 2;

  /// Distance the planned paths keep from walls and furniture.
  static const double _planRadius = _bodyRadius + 0.08;

  /// Shorter than a real lidar sees, so that in the demo the map visibly
  /// grows while the robot is driven through the home.
  static const double _lidarRange = 3.5;
  static const int _lidarBeams = 180;

  /// Distance between the front edge of furniture and the robot's origin when
  /// it is sent to the furniture without a hand-picked stopping point.
  static const double approachClearance = _originToFront + 0.12;

  double _x = 0;
  double _y = 0;
  double _yaw = 0;
  double _v = 0;
  double _w = 0;
  double _cmdV = 0;
  double _cmdW = 0;
  double _sinceDrive = double.infinity;

  // ---- time and subscribers ------------------------------------------------
  Timer? _timer;
  double _t = 0;
  int _ticks = 0;
  bool _closed = false;
  bool _reachable = true;
  final Set<StreamController<pb.Event>> _subscribers = {};

  // ---- mode ----------------------------------------------------------------
  pb.Mode _mode = pb.Mode.MODE_IDLE;
  bool _ready = true;
  String _detail = '';
  double _switchEnd = 0;
  String _switchLateDetail = '';
  void Function()? _onSwitched;
  String _activeMap = '';
  bool _localized = false;
  double? _localizeAt;

  // ---- mapping -------------------------------------------------------------
  ExploredMap? _explored;
  int _publishedRevision = -1;
  int _mapRevision = 0;
  String _replayName = '';
  double _replayPos = 0;
  double _replayDuration = 0;
  double _replayRate = 1;
  bool _replayFinished = false;

  // ---- navigation ----------------------------------------------------------
  _NavTask? _task;
  pb.NavStatus _nav = pb.NavStatus(state: pb.NavState.NAV_IDLE);
  bool _navDirty = false;

  // ---- storage -------------------------------------------------------------
  final Map<String, _StoredMap> _maps = {};
  final List<pb.RecordingInfo> _recordings = [];
  pb.RecordingInfo? _recording;
  int _nextId = 1;
  bool _statusDirty = false;

  // ---- connection to the robot ---------------------------------------------
  /// While the robot's programs are starting: the time at which they are up.
  double? _restartEnd;

  /// Whether the robot's data arrives: it is switched on and in reach, its
  /// programs run and are not just being started.
  bool get _online => robotOnline && !programsStopped && _restartEnd == null;

  // ===========================================================================
  // Hooks for tests and for the demo
  // ===========================================================================

  /// The simulated robot's true pose.
  MapPose get robotPose => MapPose(_x, _y, _yaw);

  pb.Mode get mode => _mode;
  bool get modeReady => _ready;
  pb.NavStatus get navStatus => _nav;
  int get subscriberCount => _subscribers.length;

  /// Simulates a server that cannot be reached: live streams break and every
  /// call fails until it is set back to true.
  set reachable(bool value) {
    if (_reachable == value) return;
    _reachable = value;
    if (!value) {
      for (final s in _subscribers.toList()) {
        s.addError(const ApiException(ApiFailure.unreachable, 'demo'));
        unawaited(s.close());
      }
      _subscribers.clear();
    }
  }

  bool get reachable => _reachable;

  /// Puts the robot somewhere else (tests).
  void debugPlaceRobot(MapPose pose) {
    _x = pose.x;
    _y = pose.y;
    _yaw = pose.yaw;
  }

  /// More sentences for `SystemStatus.warnings`, reported with the next
  /// status (tests).
  final List<String> extraWarnings = [];

  /// Lets the move that is under way fail with [message], as when the robot
  /// finds its way blocked (tests).
  void debugFailNavigation(String message) => _failTask(message);

  // ===========================================================================
  // Simulation
  // ===========================================================================

  double get _dt => tick.inMicroseconds / 1e6;

  void _ensureRunning() {
    if (_closed || _timer != null) return;
    _timer = Timer.periodic(tick, (_) => _step());
  }

  void _step() {
    final dt = _dt;
    _t += dt;
    _ticks++;
    _sinceDrive += dt;

    if (!_ready && _t >= _switchEnd) {
      _ready = true;
      _detail = '';
      final done = _onSwitched;
      _onSwitched = null;
      done?.call();
      _statusDirty = true;
    } else if (!_ready && _switchLateDetail.isNotEmpty && _t >= _switchEnd - switchTime.inMicroseconds / 2e6) {
      _detail = _switchLateDetail;
      _switchLateDetail = '';
      _statusDirty = true;
    }

    if (_restartEnd != null && _t >= _restartEnd!) {
      _restartEnd = null;
      _statusDirty = true;
    }

    if (_localizeAt != null && _t >= _localizeAt!) {
      _localizeAt = null;
      _localized = true;
      _statusDirty = true;
    }

    if (!_online) {
      // A robot that is gone neither drives nor follows a path.
      _cmdV = 0;
      _cmdW = 0;
      if (_task != null && _task!.running) _failTask('ロボットが応答しなくなりました');
    }

    if (_ready) {
      switch (_mode) {
        case pb.Mode.MODE_REPLAY_MAPPING:
          _stepReplay(dt);
        case pb.Mode.MODE_NAVIGATION:
          if (_task != null && _task!.running) {
            _stepNavigation(dt);
          } else {
            _stepManual(dt);
          }
        default:
          _stepManual(dt);
      }
    } else {
      _v = 0;
      _w = 0;
    }

    final rec = _recording;
    if (rec != null) {
      rec.duration += dt;
      rec.sizeBytes += Int64((180000 * dt).round());
    }

    final ticksPerSecond = math.max(1, (1 / dt).round());
    if (_ticks % math.max(1, ticksPerSecond ~/ 10) == 0) _emitPose();
    if (_ticks % math.max(1, ticksPerSecond ~/ 5) == 0) _scanAndEmit();
    if (_statusDirty || _ticks % ticksPerSecond == 0) _emitStatus();
    if (_ticks % ticksPerSecond == 0) _emitBuildingMap();
    if (_navDirty || (_task != null && _task!.running && _ticks % ticksPerSecond == 0)) {
      _emitNav();
    }
  }

  bool get _poseKnown => switch (_mode) {
    pb.Mode.MODE_MAPPING || pb.Mode.MODE_REPLAY_MAPPING => _ready,
    pb.Mode.MODE_NAVIGATION => _ready && _localized,
    _ => false,
  };

  void _stepManual(double dt) {
    if (_sinceDrive > 0.4) {
      _cmdV = 0;
      _cmdW = 0;
    }
    _integrate(_cmdV, _cmdW, dt);
  }

  void _integrate(double v, double w, double dt) {
    final yaw = normalizeAngle(_yaw + w * dt);
    final nx = _x + v * math.cos(yaw) * dt;
    final ny = _y + v * math.sin(yaw) * dt;
    var moved = v;
    if (v != 0) {
      final bx = nx + _bodyCenterAhead * math.cos(yaw);
      final by = ny + _bodyCenterAhead * math.sin(yaw);
      if (world.canStand(bx, by, _bodyRadius)) {
        _x = nx;
        _y = ny;
      } else {
        moved = 0; // bumped into something: turning is still possible
      }
    }
    _yaw = yaw;
    _v = moved;
    _w = w;
  }

  // ---- lidar and map building ----------------------------------------------

  void _scanAndEmit() {
    // A recording brings its own lidar data.
    final silent = (lidarSilent || !_online) && _mode != pb.Mode.MODE_REPLAY_MAPPING;
    if (!_poseKnown || silent) {
      _emit(pb.Event(scan: pb.Scan()));
      return;
    }
    final xy = <double>[];
    final explored = _explored;
    for (var i = 0; i < _lidarBeams; i++) {
      final a = _yaw + i * 2 * math.pi / _lidarBeams;
      final d = world.castRay(_x, _y, a, _lidarRange);
      final hit = d < _lidarRange;
      if (hit) {
        final noisy = d + (_random.nextDouble() - 0.5) * 0.02;
        xy
          ..add(_x + noisy * math.cos(a))
          ..add(_y + noisy * math.sin(a));
      }
      explored?.addBeam(_x, _y, a, d, hit);
    }
    _emit(pb.Event(scan: pb.Scan(xy: xy)));
  }

  void _emitBuildingMap() {
    final explored = _explored;
    if (explored == null || explored.revision == _publishedRevision) return;
    _publishedRevision = explored.revision;
    _emit(pb.Event(map: _buildingMapImage()));
  }

  pb.MapImage _buildingMapImage() {
    final snap = _explored!.snapshot();
    return _mapImage('', snap.geometry, snap.pixels, building: true);
  }

  pb.MapImage _mapImage(String name, MapGeometry g, Uint8List pixels, {required bool building}) => pb.MapImage(
    name: name,
    width: g.width,
    height: g.height,
    resolution: g.resolution,
    originX: g.originX,
    originY: g.originY,
    png: encodeGreyPng(g.width, g.height, pixels),
    revision: Int64(++_mapRevision),
    building: building,
  );

  // ---- replay of a recording -----------------------------------------------

  static const List<MapPoint> _replayRoute = [
    MapPoint(0, 0),
    MapPoint(1.9, -0.05),
    MapPoint(3.0, -0.05),
    MapPoint(3.0, -0.6),
    MapPoint(2.9, 0.1),
    MapPoint(1.9, -0.05),
    MapPoint(-0.8, -0.6),
    MapPoint(-0.8, 1.0),
    MapPoint(0, 0),
  ];

  void _stepReplay(double dt) {
    if (_replayFinished) {
      _v = 0;
      _w = 0;
      return;
    }
    _replayPos = math.min(_replayDuration, _replayPos + dt * _replayRate);
    final fraction = _replayDuration <= 0 ? 1.0 : _replayPos / _replayDuration;
    var total = 0.0;
    for (var i = 1; i < _replayRoute.length; i++) {
      total += _replayRoute[i].distanceTo(_replayRoute[i - 1]);
    }
    var left = total * fraction;
    for (var i = 1; i < _replayRoute.length; i++) {
      final a = _replayRoute[i - 1];
      final b = _replayRoute[i];
      final len = a.distanceTo(b);
      if (left <= len || i == _replayRoute.length - 1) {
        final p = a + (b - a) * (len == 0 ? 0 : math.min(1, left / len));
        _x = p.x;
        _y = p.y;
        _yaw = (b - a).direction;
        break;
      }
      left -= len;
    }
    _v = total / math.max(_replayDuration, 1e-6) * _replayRate;
    _w = 0;
    if (_replayPos >= _replayDuration) {
      _replayFinished = true;
      _statusDirty = true;
      _emit(
        pb.Event(
          notice: pb.Notice(level: pb.Notice_Level.INFO, text: '録画データの再生が終わりました。地図を保存できます'),
        ),
      );
    }
  }

  // ---- autonomous navigation -----------------------------------------------

  void _stepNavigation(double dt) {
    final task = _task!;
    if (task.waitLeft > 0) {
      _v = 0;
      _w = 0;
      task.waitLeft -= dt;
      if (task.waitLeft <= 0) _nextTarget(task);
      return;
    }
    final target = task.targets[task.index];
    final path = task.path;
    final goal = path.last;
    final here = MapPoint(_x, _y);
    final distToGoal = here.distanceTo(goal);

    if (distToGoal < 0.04 || task.turningAtGoal) {
      // Arrived: turn to the wanted heading, then finish this target.
      task.turningAtGoal = true;
      final err = target.ignoreYaw ? 0.0 : normalizeAngle(target.pose.yaw - _yaw);
      if (err.abs() < 0.03) {
        _v = 0;
        _w = 0;
        task.turningAtGoal = false;
        _arrived(task, target);
      } else {
        _integrate(0, (2.5 * err).clamp(-1.2, 1.2), dt);
      }
      return;
    }

    // Pure pursuit: steer towards a point a little ahead on the path.
    while (task.pathIndex < path.length - 1 && here.distanceTo(path[task.pathIndex]) < 0.18) {
      task.pathIndex++;
    }
    final aim = path[task.pathIndex];
    final err = normalizeAngle((aim - here).direction - _yaw);
    final w = (3.0 * err).clamp(-1.4, 1.4);
    var v = 0.26 * math.max(0.0, math.cos(err));
    if (err.abs() > 1.0) v = 0;
    v = math.min(v, 0.8 * distToGoal + 0.03);
    final before = MapPoint(_x, _y);
    _integrate(v, w, dt);
    if (v > 0.02 && before.distanceTo(MapPoint(_x, _y)) < 1e-9) {
      task.stuck += dt;
      if (task.stuck > 2) {
        _failTask('障害物があって進めません');
      }
    } else {
      task.stuck = 0;
    }
  }

  void _arrived(_NavTask task, _NavTarget target) {
    if (target.wait > 0) {
      task.waitLeft = target.wait;
      _nav = _navMessage(task, pb.NavState.NAV_WAITING);
      _navDirty = true;
      return;
    }
    _nextTarget(task);
  }

  void _nextTarget(_NavTask task) {
    task.waitLeft = 0;
    var next = task.index + 1;
    if (next >= task.targets.length) {
      if (!task.loop) {
        task.running = false;
        _nav = pb.NavStatus(
          state: pb.NavState.NAV_SUCCEEDED,
          task: task.label(task.index),
          waypointIndex: task.index,
          waypointCount: task.isRoute ? task.targets.length : 0,
          targetPlaceId: task.targets[task.index].placeId,
        );
        _navDirty = true;
        return;
      }
      next = 0;
    }
    task.index = next;
    _planCurrent(task);
  }

  bool _planCurrent(_NavTask task) {
    final target = task.targets[task.index];
    final path = world.planPath(MapPoint(_x, _y), target.pose.position, _planRadius, blocked: task.blocked);
    if (path == null) {
      _failTask('「${target.name}」までの道が見つかりません');
      return false;
    }
    task
      ..path = path
      ..pathIndex = 0
      ..stuck = 0
      ..turningAtGoal = false;
    _nav = _navMessage(task, pb.NavState.NAV_MOVING);
    _navDirty = true;
    return true;
  }

  void _failTask(String message) {
    final task = _task;
    if (task == null) return;
    task.running = false;
    _v = 0;
    _w = 0;
    _nav = pb.NavStatus(
      state: pb.NavState.NAV_FAILED,
      task: task.label(task.index),
      message: message,
      targetPlaceId: task.targets[task.index].placeId,
    );
    _navDirty = true;
  }

  void _cancelTask() {
    final task = _task;
    if (task == null || !task.running) return;
    task.running = false;
    _v = 0;
    _w = 0;
    _nav = pb.NavStatus(
      state: pb.NavState.NAV_CANCELED,
      task: task.label(task.index),
      targetPlaceId: task.targets[task.index].placeId,
    );
    _navDirty = true;
  }

  pb.NavStatus _navMessage(_NavTask task, pb.NavState state) {
    final target = task.targets[task.index];
    final here = MapPoint(_x, _y);
    final rest = <double>[here.x, here.y];
    for (var i = task.pathIndex; i < task.path.length; i++) {
      rest
        ..add(task.path[i].x)
        ..add(task.path[i].y);
    }
    return navStatusWithGoal(
      pb.NavStatus(
        state: state,
        task: task.label(task.index),
        goal: toPose2D(target.pose),
        pathXy: state == pb.NavState.NAV_MOVING ? rest : const <double>[],
        distanceRemaining: state == pb.NavState.NAV_MOVING ? polylineLength(rest) : 0,
        waypointIndex: task.index,
        waypointCount: task.isRoute ? task.targets.length : 0,
        targetPlaceId: target.placeId,
      ),
      goalIsSet: true,
    );
  }

  void _emitNav() {
    final task = _task;
    if (task != null && task.running && task.waitLeft <= 0 && _nav.state == pb.NavState.NAV_MOVING) {
      // Refresh the remaining path and distance.
      _nav = _navMessage(task, pb.NavState.NAV_MOVING);
    }
    _navDirty = false;
    _emit(pb.Event(nav: _nav.deepCopy()));
  }

  // ---- events ----------------------------------------------------------------

  void _emit(pb.Event e) {
    for (final s in _subscribers.toList()) {
      if (!s.isClosed) s.add(e);
    }
  }

  void _emitPose() {
    _emit(pb.Event(pose: _poseMessage()));
  }

  pb.RobotPose _poseMessage() => _poseKnown
      ? pb.RobotPose(
          valid: true,
          pose: pb.Pose2D(x: _x, y: _y, yaw: _yaw),
          linear: _v,
          angular: _w,
        )
      : pb.RobotPose(valid: false);

  void _emitStatus() {
    _statusDirty = false;
    _emit(pb.Event(status: _statusMessage()));
  }

  pb.SystemStatus _statusMessage() {
    final rec = _recording;
    return pb.SystemStatus(
      mode: _mode,
      modeReady: _ready,
      modeDetail: _detail,
      robotOnline: _online,
      activeMap: _mode == pb.Mode.MODE_NAVIGATION ? _activeMap : '',
      localized: _mode == pb.Mode.MODE_NAVIGATION && _ready && _localized,
      recording: rec == null
          ? pb.RecordingStatus()
          : pb.RecordingStatus(active: true, name: rec.name, duration: rec.duration, sizeBytes: rec.sizeBytes),
      replay: _mode == pb.Mode.MODE_REPLAY_MAPPING
          ? pb.ReplayStatus(
              recording: _replayName,
              position: _replayPos,
              duration: _replayDuration,
              finished: _replayFinished,
            )
          : null,
      robot: pb.RobotInfo(
        length: _length,
        width: _width,
        originToFront: _originToFront,
        maxLinear: _maxLinear,
        maxAngular: _maxAngular,
      ),
      scanRate: lidarSilent || !_online ? 0 : 35 + 3 * math.sin(_t / 5),
      linkDelay: extraLinkDelay + 0.08 + 0.03 * math.sin(_t / 3),
      warnings: [
        if (_online) ...[if (lidarSilent) lidarWarning, if (motorBoardSilent) motorBoardWarning, ...extraWarnings],
      ],
    );
  }

  /// What a new subscriber is told first: status, map, places, routes.
  void _sendSnapshot(StreamController<pb.Event> s) {
    s.add(pb.Event(status: _statusMessage()));
    if (_mode == pb.Mode.MODE_NAVIGATION && _ready) {
      final m = _maps[_activeMap];
      if (m != null) {
        s
          ..add(pb.Event(map: _mapImage(m.name, m.geometry, m.pixels, building: false)))
          ..add(pb.Event(places: _placeList(m)))
          ..add(pb.Event(routes: _routeList(m)));
      }
    } else if (_explored != null && _ready) {
      s.add(pb.Event(map: _buildingMapImage()));
    }
    s
      ..add(pb.Event(nav: _nav.deepCopy()))
      ..add(pb.Event(pose: _poseMessage()));
  }

  pb.PlaceList _placeList(_StoredMap m) => pb.PlaceList(mapName: m.name, places: m.places.map((p) => p.deepCopy()));

  pb.RouteList _routeList(_StoredMap m) => pb.RouteList(mapName: m.name, routes: m.routes.map((r) => r.deepCopy()));

  void _placesChanged(_StoredMap m) {
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == m.name) {
      _emit(pb.Event(places: _placeList(m)));
    }
  }

  void _routesChanged(_StoredMap m) {
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == m.name) {
      _emit(pb.Event(routes: _routeList(m)));
    }
  }

  // ===========================================================================
  // RobotApi
  // ===========================================================================

  static pb.Ack _ok([String message = '']) => pb.Ack(ok: true, message: message);
  static pb.Ack _no(String message) => pb.Ack(ok: false, message: message);

  Future<T> _answer<T>(T Function() compute) {
    _ensureRunning();
    return Future<T>.delayed(latency, () {
      if (_closed || !_reachable) {
        throw const ApiException(ApiFailure.unreachable, 'demo');
      }
      return compute();
    });
  }

  @override
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0}) {
    late final StreamController<pb.Event> controller;
    controller = StreamController<pb.Event>(
      onListen: () {
        if (_closed || !_reachable) {
          controller.addError(const ApiException(ApiFailure.unreachable, 'demo'));
          unawaited(controller.close());
          return;
        }
        _ensureRunning();
        _subscribers.add(controller);
        _sendSnapshot(controller);
      },
      onCancel: () {
        _subscribers.remove(controller);
      },
    );
    return controller.stream;
  }

  @override
  Future<pb.SystemStatus> getStatus() => _answer(_statusMessage);

  pb.RobotLink _linkMessage() {
    final starting = _restartEnd != null;
    final running = robotOnline && !programsStopped && !starting;
    final String advice;
    if (!robotOnline) {
      advice = unreachableAdvice;
    } else if (starting) {
      advice = startingAdvice;
    } else if (programsStopped) {
      advice = stoppedAdvice;
    } else if (motorBoardSilent) {
      advice = motorBoardWarning;
    } else if (lidarSilent) {
      advice = lidarWarning;
    } else {
      advice = '';
    }
    final blocked = restartBlocked.isNotEmpty ? restartBlocked : (robotOnline ? '' : unreachableBlocked);
    return pb.RobotLink(
      address: robotAddress,
      reachable: robotOnline,
      programs: !robotOnline
          ? pb.RobotLink_Programs.PROGRAMS_UNSPECIFIED
          : starting
          ? pb.RobotLink_Programs.PROGRAMS_STARTING
          : programsStopped
          ? pb.RobotLink_Programs.PROGRAMS_STOPPED
          : pb.RobotLink_Programs.PROGRAMS_RUNNING,
      dataArriving: _online,
      motorBoard: running && !motorBoardSilent,
      lidarFront: running && !lidarSilent,
      lidarRear: running && !lidarSilent,
      imu: running,
      advice: advice,
      canRestart: blocked.isEmpty,
      restartBlocked: blocked,
    );
  }

  @override
  Future<pb.RobotLink> getRobotLink() => _answer(_linkMessage);

  @override
  Future<pb.Ack> restartRobot() => _answer(() {
    if (restartBlocked.isNotEmpty) return _no(restartBlocked);
    if (!robotOnline) return _no(unreachableBlocked);
    if (restartRefusal.isNotEmpty) return _no(restartRefusal);
    // The programs stop at once and are up again after [restartTime]. On a
    // map the position has to be found again afterwards.
    _cancelTask();
    _cmdV = 0;
    _cmdW = 0;
    programsStopped = false;
    _restartEnd = _t + restartTime.inMicroseconds / 1e6;
    if (_mode == pb.Mode.MODE_NAVIGATION && (_localized || _localizeAt != null)) {
      _localized = false;
      _localizeAt = _restartEnd! + 1.0;
    }
    _statusDirty = true;
    return _ok();
  });

  @override
  Future<pb.DriveReply> drive({required double linear, required double angular, required double speedScale}) =>
      _answer(() {
        if (!_online) {
          return pb.DriveReply(accepted: false, message: robotOfflineMessage);
        }
        if (!_ready) {
          return pb.DriveReply(accepted: false, message: '準備中です。少しお待ちください');
        }
        if (_mode == pb.Mode.MODE_REPLAY_MAPPING) {
          return pb.DriveReply(accepted: false, message: '録画データから地図を作っている間は動かせません');
        }
        _cancelTask();
        final scale = speedScale <= 0 ? 0.5 : speedScale.clamp(0.0, 1.0);
        _cmdV = linear.clamp(-1.0, 1.0) * scale * _maxLinear;
        _cmdW = angular.clamp(-1.0, 1.0) * scale * _maxAngular;
        _sinceDrive = 0;
        return pb.DriveReply(accepted: true, linear: _cmdV, angular: _cmdW);
      });

  @override
  Future<pb.Ack> stop() => _answer(() {
    _cmdV = 0;
    _cmdW = 0;
    _v = 0;
    _w = 0;
    _cancelTask();
    return _ok();
  });

  void _beginSwitch(pb.Mode target, String detail, String lateDetail, void Function() onReady) {
    _cancelTask();
    _cmdV = 0;
    _cmdW = 0;
    _mode = target;
    _ready = false;
    _detail = detail;
    _switchLateDetail = lateDetail;
    _switchEnd = _t + switchTime.inMicroseconds / 1e6;
    _onSwitched = onReady;
    _localized = false;
    _localizeAt = null;
    _statusDirty = true;
  }

  @override
  Future<pb.Ack> startMapping({String recording = '', double replayRate = 0}) => _answer(() {
    if (!_online && recording.isEmpty) return _no(robotOfflineMessage);
    if (lidarSilent && recording.isEmpty) return _no(lidarWarning);
    if (!_ready) return _no('切り替え中です。少しお待ちください');
    if (_mode != pb.Mode.MODE_IDLE) {
      return _no('先にいまの作業(${_modeName(_mode)})を終了してください');
    }
    if (recording.isNotEmpty) {
      final rec = _recordings.where((r) => r.name == recording).firstOrNull;
      if (rec == null) return _no('録画データ「$recording」が見つかりません');
      _replayName = recording;
      _replayDuration = rec.duration;
      _replayRate = replayRate <= 0 ? 1 : replayRate;
      _replayPos = 0;
      _replayFinished = false;
      _beginSwitch(pb.Mode.MODE_REPLAY_MAPPING, '録画データを読み込んでいます', '地図づくりを始めています', _startExploring);
    } else {
      _beginSwitch(pb.Mode.MODE_MAPPING, 'センサーを確認しています', '地図づくりを始めています', _startExploring);
    }
    return _ok();
  });

  void _startExploring() {
    _explored = ExploredMap(world);
    _publishedRevision = -1;
    if (_mode == pb.Mode.MODE_REPLAY_MAPPING) {
      _x = _replayRoute.first.x;
      _y = _replayRoute.first.y;
      _yaw = 0;
    }
    // The first look around, so that a map is there at once.
    _scanAndEmit();
    _emitBuildingMap();
  }

  @override
  Future<pb.Ack> finishMapping(String mapName) => _answer(() {
    final name = mapName.trim();
    if (_mode != pb.Mode.MODE_MAPPING && _mode != pb.Mode.MODE_REPLAY_MAPPING) {
      return _no('地図を作っていません');
    }
    if (!_ready) return _no('切り替え中です。少しお待ちください');
    if (name.isEmpty) return _no('地図の名前を入力してください');
    if (_maps.containsKey(name)) return _no('「$name」という地図はすでにあります。別の名前にしてください');
    final explored = _explored;
    if (explored == null || explored.isEmpty) return _no('まだ地図ができていません');
    final snap = explored.snapshot();
    _maps[name] = _StoredMap(
      name: name,
      geometry: snap.geometry,
      pixels: snap.pixels,
      created: _now().millisecondsSinceEpoch ~/ 1000,
    );
    _explored = null;
    _beginSwitch(pb.Mode.MODE_IDLE, '地図を保存しています', '', () {});
    return _ok('地図「$name」を保存しました');
  });

  @override
  Future<pb.Ack> startNavigation(String mapName) => _answer(() {
    if (!_online) return _no(robotOfflineMessage);
    if (lidarSilent) return _no(lidarWarning);
    if (!_ready) return _no('切り替え中です。少しお待ちください');
    if (_mode == pb.Mode.MODE_MAPPING || _mode == pb.Mode.MODE_REPLAY_MAPPING) {
      return _no('先に地図づくりを終了してください');
    }
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    _activeMap = mapName;
    _explored = null;
    _nav = pb.NavStatus(state: pb.NavState.NAV_IDLE);
    _navDirty = true;
    _beginSwitch(pb.Mode.MODE_NAVIGATION, '地図「$mapName」を読み込んでいます', '現在地を調べる準備をしています', () {
      final map = _maps[_activeMap];
      if (map == null) return;
      _emit(pb.Event(map: _mapImage(map.name, map.geometry, map.pixels, building: false)));
      _emit(pb.Event(places: _placeList(map)));
      _emit(pb.Event(routes: _routeList(map)));
    });
    return _ok();
  });

  @override
  Future<pb.Ack> goIdle() => _answer(() {
    if (_mode == pb.Mode.MODE_IDLE && _ready) return _ok();
    _explored = null;
    _activeMap = '';
    _nav = pb.NavStatus(state: pb.NavState.NAV_IDLE);
    _navDirty = true;
    _beginSwitch(pb.Mode.MODE_IDLE, '終了しています', '', () {});
    return _ok();
  });

  // ---- maps ----

  @override
  Future<List<pb.MapInfo>> listMaps() => _answer(() {
    final list = _maps.values.map((m) {
      final thumb = shrinkMap(m.geometry.width, m.geometry.height, m.pixels);
      return pb.MapInfo(
        name: m.name,
        created: Int64(m.created),
        width: m.geometry.width,
        height: m.geometry.height,
        resolution: m.geometry.resolution,
        placeCount: m.places.length,
        routeCount: m.routes.length,
        thumbnailPng: encodeGreyPng(thumb.width, thumb.height, thumb.pixels),
        edited: m.original != null,
      );
    }).toList()..sort((a, b) => b.created.compareTo(a.created));
    return list;
  });

  @override
  Future<pb.MapImage> getMap(String mapName) => _answer(() {
    final m = _maps[mapName];
    if (m == null) {
      throw ApiException(ApiFailure.refused, '地図「$mapName」が見つかりません');
    }
    return _mapImage(m.name, m.geometry, m.pixels, building: false);
  });

  @override
  Future<pb.Ack> renameMap(String mapName, String newName) => _answer(() {
    final name = newName.trim();
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    if (name.isEmpty) return _no('地図の名前を入力してください');
    if (name == mapName) return _ok();
    if (_maps.containsKey(name)) return _no('「$name」という地図はすでにあります');
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == mapName) {
      return _no('使用中の地図の名前は変えられません。先に移動モードを終了してください');
    }
    _maps.remove(mapName);
    m.name = name;
    _maps[name] = m;
    return _ok();
  });

  @override
  Future<pb.Ack> deleteMap(String mapName) => _answer(() {
    if (!_maps.containsKey(mapName)) return _no('地図「$mapName」が見つかりません');
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == mapName) {
      return _no('使用中の地図は削除できません。先に移動モードを終了してください');
    }
    _maps.remove(mapName);
    return _ok();
  });

  @override
  Future<pb.Ack> saveMapImage(String mapName, int width, int height, List<int> grey) => _answer(() {
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == mapName) return _no(mapInUseMessage);
    if (width != m.geometry.width || height != m.geometry.height || grey.length != width * height) {
      return _no('地図の大きさが合いません。画面を開き直してください。');
    }
    if (grey.any((v) => v != kMapWall && v != kMapFree && v != kMapUnknown)) {
      return _no('地図のデータが正しくありません。');
    }
    // The picture as it was mapped is kept until it is asked back.
    m.original ??= m.pixels;
    m.pixels = Uint8List.fromList(grey);
    return _ok();
  });

  @override
  Future<pb.Ack> restoreMap(String mapName) => _answer(() {
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    if (_mode == pb.Mode.MODE_NAVIGATION && _activeMap == mapName) return _no(mapInUseMessage);
    final original = m.original;
    if (original == null) return _no(mapNotEditedMessage);
    m.pixels = original;
    m.original = null;
    return _ok();
  });

  // ---- places ----

  @override
  Future<pb.PlaceList> listPlaces(String mapName) => _answer(() {
    final m = _maps[mapName];
    return m == null ? pb.PlaceList(mapName: mapName) : _placeList(m);
  });

  @override
  Future<pb.SavePlaceReply> savePlace(String mapName, pb.Place place) => _answer(() {
    pb.SavePlaceReply no(String message) => pb.SavePlaceReply(ack: _no(message));
    final m = _maps[mapName];
    if (m == null) return no('地図「$mapName」が見つかりません');
    final p = place.deepCopy()..name = place.name.trim();
    if (p.name.isEmpty) return no('名前を入力してください');
    if (p.kind == pb.PlaceKind.PLACE_KIND_UNSPECIFIED) return no('種類がわかりません');
    final isRect = p.kind == pb.PlaceKind.PLACE_FURNITURE || p.kind == pb.PlaceKind.PLACE_NO_GO;
    if (isRect && (p.sizeX < 0.05 || p.sizeY < 0.05)) return no('大きさが小さすぎます');
    if (p.kind == pb.PlaceKind.PLACE_CHARGER &&
        m.places.any((q) => q.kind == pb.PlaceKind.PLACE_CHARGER && q.id != p.id)) {
      return no('充電台は1つの地図に1つだけ置けます');
    }
    if (p.id.isEmpty) {
      p.id = 'p${_nextId++}';
      m.places.add(p);
    } else {
      final i = m.places.indexWhere((q) => q.id == p.id);
      if (i < 0) return no('この場所はすでに削除されています');
      m.places[i] = p;
    }
    _placesChanged(m);
    return pb.SavePlaceReply(ack: _ok(), place: p.deepCopy());
  });

  @override
  Future<pb.Ack> deletePlace(String mapName, String placeId) => _answer(() {
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    final before = m.places.length;
    m.places.removeWhere((p) => p.id == placeId);
    if (m.places.length == before) return _no('この場所はすでに削除されています');
    var routesTouched = false;
    for (final r in m.routes) {
      final n = r.stops.length;
      r.stops.removeWhere((s) => s.placeId == placeId);
      routesTouched |= r.stops.length != n;
    }
    _placesChanged(m);
    if (routesTouched) _routesChanged(m);
    return _ok();
  });

  // ---- routes ----

  @override
  Future<pb.RouteList> listRoutes(String mapName) => _answer(() {
    final m = _maps[mapName];
    return m == null ? pb.RouteList(mapName: mapName) : _routeList(m);
  });

  @override
  Future<pb.SaveRouteReply> saveRoute(String mapName, pb.Route route) => _answer(() {
    pb.SaveRouteReply no(String message) => pb.SaveRouteReply(ack: _no(message));
    final m = _maps[mapName];
    if (m == null) return no('地図「$mapName」が見つかりません');
    final r = route.deepCopy()..name = route.name.trim();
    if (r.name.isEmpty) return no('ルートの名前を入力してください');
    for (final s in r.stops) {
      final place = m.places.where((p) => p.id == s.placeId).firstOrNull;
      if (place == null) return no('ルートに、もうない場所が入っています');
      if (place.kind == pb.PlaceKind.PLACE_NO_GO) {
        return no('立入禁止の場所はルートに入れられません');
      }
      if (s.wait < 0) s.wait = 0;
    }
    if (r.id.isEmpty) {
      r.id = 'r${_nextId++}';
      m.routes.add(r);
    } else {
      final i = m.routes.indexWhere((q) => q.id == r.id);
      if (i < 0) return no('このルートはすでに削除されています');
      m.routes[i] = r;
    }
    _routesChanged(m);
    return pb.SaveRouteReply(ack: _ok(), route: r.deepCopy());
  });

  @override
  Future<pb.Ack> deleteRoute(String mapName, String routeId) => _answer(() {
    final m = _maps[mapName];
    if (m == null) return _no('地図「$mapName」が見つかりません');
    final before = m.routes.length;
    m.routes.removeWhere((r) => r.id == routeId);
    if (m.routes.length == before) return _no('このルートはすでに削除されています');
    _routesChanged(m);
    return _ok();
  });

  // ---- navigation ----

  pb.Ack? _navigationNotPossible() {
    if (!_online) return _no(robotOfflineMessage);
    if (lidarSilent) return _no(lidarWarning);
    if (_mode != pb.Mode.MODE_NAVIGATION) {
      return _no('移動モードではありません。先に「移動する」で地図を選んでください');
    }
    if (!_ready) return _no('準備中です。少しお待ちください');
    if (!_localized) return _no('現在地がわかりません。先に現在地を合わせてください');
    return null;
  }

  @override
  Future<pb.Ack> setInitialPose(pb.Pose2D pose) => _answer(() {
    if (_mode != pb.Mode.MODE_NAVIGATION) return _no('移動モードではありません');
    if (!_ready) return _no('準備中です。少しお待ちください');
    final bx = pose.x + _bodyCenterAhead * math.cos(pose.yaw);
    final by = pose.y + _bodyCenterAhead * math.sin(pose.yaw);
    if (!world.canStand(bx, by, _bodyRadius * 0.6)) {
      return _no('その場所は壁や家具の中です。ロボットがいる場所を選んでください');
    }
    _cancelTask();
    _x = pose.x;
    _y = pose.y;
    _yaw = normalizeAngle(pose.yaw);
    _localized = false;
    _localizeAt = _t + 1.0;
    _statusDirty = true;
    return _ok();
  });

  _NavTarget? _targetFor(pb.Place place) {
    switch (place.kind) {
      case pb.PlaceKind.PLACE_WAYPOINT:
      case pb.PlaceKind.PLACE_CHARGER:
        return _NavTarget(place.mapPose, place.name, place.id);
      case pb.PlaceKind.PLACE_FURNITURE:
        final pose = place.hasApproach
            ? place.approachPose.mapPose
            : defaultApproach(place.mapPose, place.sizeX, approachClearance);
        return _NavTarget(pose, place.name, place.id);
      default:
        return null;
    }
  }

  List<BlockedRect> _blockedAreas(_StoredMap m) => [
    for (final p in m.places)
      if (p.kind == pb.PlaceKind.PLACE_NO_GO || p.kind == pb.PlaceKind.PLACE_FURNITURE)
        BlockedRect(p.mapPose, p.sizeX, p.sizeY),
  ];

  /// Starts [task] when a way to its first target exists. Otherwise nothing
  /// changes and the answer says why.
  pb.Ack _startTask(_NavTask task) {
    final previousTask = _task;
    final previousNav = _nav;
    _cancelTask();
    _task = task;
    if (_planCurrent(task)) return _ok();
    final message = _nav.message;
    _task = previousTask;
    _nav = previousTask == null || !previousTask.running ? previousNav : _nav;
    if (previousTask != null && previousTask.running) {
      // The earlier task was cancelled above; say so.
      previousTask.running = false;
    }
    _navDirty = true;
    return _no(message);
  }

  @override
  Future<pb.Ack> goToPlace(String placeId) => _answer(() {
    final refusal = _navigationNotPossible();
    if (refusal != null) return refusal;
    final m = _maps[_activeMap]!;
    final place = m.places.where((p) => p.id == placeId).firstOrNull;
    if (place == null) return _no('その場所は見つかりません');
    final target = _targetFor(place);
    if (target == null) return _no('立入禁止の場所には移動できません');
    return _startTask(
      _NavTask(
        targets: [target],
        blocked: _blockedAreas(m),
        title: place.kind == pb.PlaceKind.PLACE_CHARGER ? '充電台へ戻る' : '${place.name}へ移動',
      ),
    );
  });

  @override
  Future<pb.Ack> goToPose(pb.Pose2D pose, {bool ignoreYaw = false}) => _answer(() {
    final refusal = _navigationNotPossible();
    if (refusal != null) return refusal;
    if (!world.canStand(pose.x, pose.y, _bodyRadius * 0.6)) {
      return _no('その場所には行けません。床の上を選んでください');
    }
    return _startTask(
      _NavTask(
        targets: [_NavTarget(pose.mapPose, '選んだ場所', '', ignoreYaw: ignoreYaw)],
        blocked: _blockedAreas(_maps[_activeMap]!),
        title: '地図上の点へ移動',
      ),
    );
  });

  @override
  Future<pb.Ack> followRoute(String routeId, {bool loop = false}) => _answer(() {
    final refusal = _navigationNotPossible();
    if (refusal != null) return refusal;
    final m = _maps[_activeMap]!;
    final route = m.routes.where((r) => r.id == routeId).firstOrNull;
    if (route == null) return _no('そのルートは見つかりません');
    if (route.stops.isEmpty) return _no('このルートには行き先がありません');
    final targets = <_NavTarget>[];
    for (final s in route.stops) {
      final place = m.places.where((p) => p.id == s.placeId).firstOrNull;
      final t = place == null ? null : _targetFor(place);
      if (t == null) return _no('ルートに、行けない場所が入っています');
      targets.add(t..wait = s.wait);
    }
    return _startTask(
      _NavTask(targets: targets, blocked: _blockedAreas(m), title: '巡回: ${route.name}', isRoute: true, loop: loop),
    );
  });

  @override
  Future<pb.Ack> returnToCharger() => _answer(() {
    final refusal = _navigationNotPossible();
    if (refusal != null) return refusal;
    final m = _maps[_activeMap]!;
    final charger = m.places.where((p) => p.kind == pb.PlaceKind.PLACE_CHARGER).firstOrNull;
    if (charger == null) return _no('この地図には充電台が登録されていません。「部屋を編集」で置いてください');
    return _startTask(_NavTask(targets: [_targetFor(charger)!], blocked: _blockedAreas(m), title: '充電台へ戻る'));
  });

  @override
  Future<pb.Ack> cancelNavigation() => _answer(() {
    _cancelTask();
    return _ok();
  });

  // ---- recordings ----

  @override
  Future<List<pb.RecordingInfo>> listRecordings() => _answer(() {
    final list = [for (final r in _recordings) r.deepCopy(), if (_recording != null) _recording!.deepCopy()]
      ..sort((a, b) => b.started.compareTo(a.started));
    return list;
  });

  @override
  Future<pb.Ack> startRecording({String name = ''}) => _answer(() {
    if (_recording != null) return _no('すでに録画中です');
    if (_mode == pb.Mode.MODE_REPLAY_MAPPING) return _no('録画データの再生中は録画できません');
    final now = _now();
    var n = name.trim();
    if (n.isEmpty) {
      String two(int v) => v.toString().padLeft(2, '0');
      n =
          '${now.year}-${two(now.month)}-${two(now.day)}_'
          '${two(now.hour)}-${two(now.minute)}-${two(now.second)}';
    }
    if (_recordings.any((r) => r.name == n)) return _no('「$n」という録画データはすでにあります');
    _recording = pb.RecordingInfo(name: n, started: Int64(now.millisecondsSinceEpoch ~/ 1000), active: true);
    _statusDirty = true;
    return _ok();
  });

  @override
  Future<pb.Ack> stopRecording() => _answer(() {
    final rec = _recording;
    if (rec == null) return _no('録画していません');
    rec.active = false;
    _recordings.add(rec);
    _recording = null;
    _statusDirty = true;
    return _ok('録画データ「${rec.name}」を保存しました');
  });

  @override
  Future<pb.Ack> deleteRecording(String name) => _answer(() {
    if (_recording?.name == name) return _no('録画中のデータは削除できません。先に録画を止めてください');
    if (_mode == pb.Mode.MODE_REPLAY_MAPPING && _replayName == name) {
      return _no('再生中の録画データは削除できません');
    }
    final before = _recordings.length;
    _recordings.removeWhere((r) => r.name == name);
    return _recordings.length == before ? _no('録画データ「$name」が見つかりません') : _ok();
  });

  @override
  Future<void> close() async {
    _closed = true;
    _timer?.cancel();
    _timer = null;
    for (final s in _subscribers.toList()) {
      unawaited(s.close());
    }
    _subscribers.clear();
  }

  // ===========================================================================
  // Demo content
  // ===========================================================================

  static String _modeName(pb.Mode mode) => switch (mode) {
    pb.Mode.MODE_MAPPING => '地図づくり',
    pb.Mode.MODE_REPLAY_MAPPING => '録画データからの地図づくり',
    pb.Mode.MODE_NAVIGATION => '移動モード',
    _ => '待機',
  };

  /// What the server answers when the picture of the map in use is to be changed.
  static const String mapInUseMessage = '使用中の地図は変更できません。先に移動を終了してください。';

  /// What the server answers when a map that was never cleaned up is to be restored.
  static const String mapNotEditedMessage = 'この地図は変更されていません。';

  /// The name of the map that exists from the start.
  static const String demoMapName = 'わが家';

  void _addDemoContent() {
    final now = _now();
    final m = _StoredMap(
      name: demoMapName,
      geometry: world.geometry,
      pixels: world.renderFullMap(),
      created: now.subtract(const Duration(days: 3)).millisecondsSinceEpoch ~/ 1000,
    );
    pb.Place furniture(String name, String icon, double x, double y, double yaw, double sx, double sy) => pb.Place(
      id: 'p${_nextId++}',
      name: name,
      kind: pb.PlaceKind.PLACE_FURNITURE,
      pose: pb.Pose2D(x: x, y: y, yaw: yaw),
      sizeX: sx,
      sizeY: sy,
      icon: icon,
    );
    final sofa = furniture('ソファ', 'sofa', 0.3, 2.05, -math.pi / 2, 0.8, 1.8);
    final table = furniture('テーブル', 'table', 1.3, 0.9, math.pi, 0.9, 0.6);
    final tv = furniture('テレビ', 'tv', 0.5, -1.325, math.pi / 2, 0.35, 1.2);
    final bed = furniture('ベッド', 'bed', 3.9, 1.5, math.pi, 1.0, 1.9);
    final desk = furniture('机', 'desk', 3.6, -1.2, math.pi / 2, 0.5, 1.2);
    final plant = furniture('観葉植物', 'plant', 2.2, 2.2, -3 * math.pi / 4, 0.3, 0.3);
    final door = pb.Place(
      id: 'p${_nextId++}',
      name: 'ドアの前',
      kind: pb.PlaceKind.PLACE_WAYPOINT,
      pose: pb.Pose2D(x: 1.9, y: -0.05, yaw: 0),
    );
    final window = pb.Place(
      id: 'p${_nextId++}',
      name: '窓ぎわ',
      kind: pb.PlaceKind.PLACE_WAYPOINT,
      pose: pb.Pose2D(x: -1.0, y: 0.9, yaw: math.pi),
    );
    final charger = pb.Place(
      id: 'p${_nextId++}',
      name: '充電台',
      kind: pb.PlaceKind.PLACE_CHARGER,
      pose: pb.Pose2D(x: -1.15, y: -1.0, yaw: math.pi),
    );
    final noGo = pb.Place(
      id: 'p${_nextId++}',
      name: 'コードのまわり',
      kind: pb.PlaceKind.PLACE_NO_GO,
      pose: pb.Pose2D(x: -1.15, y: 2.05, yaw: 0),
      sizeX: 0.6,
      sizeY: 0.8,
    );
    m.places.addAll([sofa, table, tv, bed, desk, plant, door, window, charger, noGo]);
    m.routes.add(
      pb.Route(
        id: 'r${_nextId++}',
        name: '見回り',
        stops: [
          pb.RouteStop(placeId: sofa.id, wait: 2),
          pb.RouteStop(placeId: door.id),
          pb.RouteStop(placeId: bed.id, wait: 3),
          pb.RouteStop(placeId: charger.id),
        ],
      ),
    );
    _maps[m.name] = m;

    _recordings.addAll([
      pb.RecordingInfo(
        name: 'リビング一周',
        started: Int64(now.subtract(const Duration(days: 3, hours: 1)).millisecondsSinceEpoch ~/ 1000),
        duration: 40,
        sizeBytes: Int64(7400000),
      ),
      pb.RecordingInfo(
        name: '2026-12-20_10-15-00',
        started: Int64(now.subtract(const Duration(days: 9)).millisecondsSinceEpoch ~/ 1000),
        duration: 95,
        sizeBytes: Int64(17600000),
      ),
    ]);

    // The robot waits on its charger.
    _x = -1.15;
    _y = -1.0;
    _yaw = math.pi;
  }
}

class _StoredMap {
  _StoredMap({required this.name, required this.geometry, required this.pixels, required this.created});

  String name;
  final MapGeometry geometry;
  Uint8List pixels;

  /// The picture as it was mapped, kept once the map was cleaned up by hand.
  Uint8List? original;
  final int created;
  final List<pb.Place> places = [];
  final List<pb.Route> routes = [];
}

class _NavTarget {
  _NavTarget(this.pose, this.name, this.placeId, {this.ignoreYaw = false});

  final MapPose pose;
  final String name;
  final String placeId;
  final bool ignoreYaw;
  double wait = 0;
}

class _NavTask {
  _NavTask({
    required this.targets,
    required this.blocked,
    required this.title,
    this.isRoute = false,
    this.loop = false,
  });

  final List<_NavTarget> targets;
  final List<BlockedRect> blocked;
  final String title;
  final bool isRoute;
  final bool loop;

  int index = 0;
  List<MapPoint> path = const [];
  int pathIndex = 0;
  double waitLeft = 0;
  double stuck = 0;
  bool turningAtGoal = false;
  bool running = true;

  String label(int i) => isRoute ? '$title ${i + 1}/${targets.length}' : title;
}
