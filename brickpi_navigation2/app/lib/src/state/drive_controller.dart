import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/robot_api.dart';

/// Turns "the stick is held at (linear, angular)" into `Drive` calls.
///
/// While a stick (on-screen joystick or keyboard) is held and has left its
/// centre once, the newest stick position is sent every [period] (10 times a
/// second). When it is released exactly one command with zero speed follows.
/// The robot also stops by itself when the calls stop coming, so a lost
/// release (closed tab, dead network) is not dangerous.
///
/// At most one command is under way at a time: on a slow connection commands
/// are skipped instead of queued, so the robot never acts on old positions.
class DriveController extends ChangeNotifier {
  DriveController(this._api, {this.period = const Duration(milliseconds: 100)});

  final RobotApi _api;
  final Duration period;

  static const double minSpeedScale = 0.1;
  static const double maxSpeedScale = 1.0;

  double _speedScale = 0.5;
  double _linear = 0;
  double _angular = 0;
  bool _held = false;
  bool _sending = false;
  bool _inhibited = false;
  Timer? _timer;
  int _inFlight = 0;
  bool _skipped = false;
  bool _zeroOwed = false;
  bool _disposed = false;
  String? _problem;
  double _commandedLinear = 0;
  double _commandedAngular = 0;

  /// The speed limit chosen by the user, 0.1 .. 1.0 (`speed_scale`).
  double get speedScale => _speedScale;
  set speedScale(double value) {
    // Whole percent: a slider hands over values like 0.9999999999999999.
    final v = (value.clamp(minSpeedScale, maxSpeedScale) * 100).roundToDouble() / 100;
    if (v == _speedScale) return;
    _speedScale = v;
    notifyListeners();
  }

  /// Whether commands are being sent right now.
  bool get isSending => _sending;

  /// Why the robot does not obey (the server's sentence), or null.
  String? get problem => _problem;

  /// The speed the server last said it commanded, m/s and rad/s.
  double get commandedLinear => _commandedLinear;
  double get commandedAngular => _commandedAngular;

  /// The stick is held at this position: [linear] -1 (back) .. 1 (forward),
  /// [angular] -1 (turn right) .. 1 (turn left). Call it when the stick is
  /// touched and whenever it moves.
  void setStick(double linear, double angular) {
    if (_disposed) return;
    _held = true;
    _linear = linear.clamp(-1.0, 1.0);
    _angular = angular.clamp(-1.0, 1.0);
    if (_inhibited || _sending) return;
    // Merely touching the stick sends nothing: a Drive call would cancel a
    // running navigation.
    if (_linear == 0 && _angular == 0) return;
    _sending = true;
    _send(_linear, _angular);
    _timer = Timer.periodic(period, (_) => _onTick());
    notifyListeners();
  }

  /// The stick was let go.
  void release() {
    if (_disposed) return;
    _held = false;
    _inhibited = false;
    _linear = 0;
    _angular = 0;
    if (!_sending) return;
    _stopSending();
    // Commands may overtake each other on the network. If one is still under
    // way, a second zero follows it so that the last word is "stop".
    _zeroOwed = _inFlight > 0;
    _send(0, 0);
    notifyListeners();
  }

  /// Called by the emergency stop: nothing more is sent until the stick has
  /// been let go, so a finger still resting on it cannot restart the robot.
  void emergencyStop() {
    if (_disposed) return;
    _inhibited = _held;
    _linear = 0;
    _angular = 0;
    _zeroOwed = false;
    if (_sending) {
      _stopSending();
      notifyListeners();
    }
  }

  void _stopSending() {
    _sending = false;
    _skipped = false;
    _timer?.cancel();
    _timer = null;
  }

  void _onTick() {
    if (_inFlight > 0) {
      _skipped = true; // sent as soon as the answer is in
      return;
    }
    _send(_linear, _angular);
  }

  void _send(double linear, double angular) {
    _inFlight++;
    _api
        .drive(linear: linear, angular: angular, speedScale: _speedScale)
        .then<void>(
          (reply) {
            if (_disposed) return;
            _commandedLinear = reply.linear;
            _commandedAngular = reply.angular;
            _setProblem(reply.accepted ? null : (reply.message.isEmpty ? 'いまは動かせません' : reply.message));
          },
          onError: (Object e) {
            if (_disposed) return;
            _setProblem(e is ApiException ? e.userMessage : 'サーバーに接続できません');
          },
        )
        .whenComplete(() {
          _inFlight--;
          if (_disposed) return;
          if (_sending && _skipped) {
            _skipped = false;
            _send(_linear, _angular);
          } else if (!_sending && _zeroOwed && _inFlight == 0) {
            _zeroOwed = false;
            _send(0, 0);
          }
        });
  }

  void _setProblem(String? text) {
    if (text == _problem) return;
    _problem = text;
    notifyListeners();
  }

  /// Forgets the last refusal (when its message is no longer relevant).
  void clearProblem() => _setProblem(null);

  @override
  void dispose() {
    if (_sending) {
      _stopSending();
      // Best effort; the robot's own timeout covers the rest.
      unawaited(_api.drive(linear: 0, angular: 0, speedScale: _speedScale).then<void>((_) {}, onError: (Object _) {}));
    }
    _disposed = true;
    super.dispose();
  }
}
