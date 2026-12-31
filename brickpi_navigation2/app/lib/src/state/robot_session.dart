import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;

/// The connection to the server as the user needs to know it.
enum LinkState {
  /// The first attempt is under way, nothing has arrived yet.
  connecting,

  /// Events are arriving.
  online,

  /// The live stream broke (or never started). A new attempt is scheduled.
  offline,
}

/// Keeps the live stream (`Subscribe`) open and holds the newest of everything
/// it carries. Screens listen to the individual notifiers, so a new pose only
/// repaints the map and does not rebuild whole screens.
///
/// When the stream ends, fails, or stays silent for [staleAfter], the session
/// becomes [LinkState.offline] and subscribes again after a growing pause
/// ([retryDelays], the last one repeats). The first event of a new stream
/// makes it [LinkState.online] again and resets the pauses.
class RobotSession {
  RobotSession(
    this.api, {
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
      Duration(seconds: 10),
    ],
    this.staleAfter = const Duration(seconds: 6),
    DateTime Function()? now,
  }) : assert(retryDelays.isNotEmpty),
       _now = now ?? DateTime.now;

  final RobotApi api;
  final List<Duration> retryDelays;

  /// The server reports its status about once a second. No event at all for
  /// this long means the connection is dead even if the browser has not
  /// noticed yet.
  final Duration staleAfter;

  final DateTime Function() _now;

  final ValueNotifier<LinkState> link = ValueNotifier(LinkState.connecting);

  /// While [LinkState.offline]: the server's own sentence when it could be
  /// reached but did not let this screen in (for example because too many
  /// screens are open); null when it simply cannot be reached.
  final ValueNotifier<String?> refusal = ValueNotifier(null);
  final ValueNotifier<pb.SystemStatus> status = ValueNotifier(pb.SystemStatus());
  final ValueNotifier<pb.RobotPose> pose = ValueNotifier(pb.RobotPose());

  /// Lidar points x0, y0, x1, y1, ... in the map frame.
  final ValueNotifier<Float32List> scan = ValueNotifier(Float32List(0));

  /// The map the server is showing (being built, or in use); null when none.
  final ValueNotifier<pb.MapImage?> mapImage = ValueNotifier(null);
  final ValueNotifier<pb.NavStatus> nav = ValueNotifier(pb.NavStatus());
  final ValueNotifier<pb.PlaceList?> places = ValueNotifier(null);
  final ValueNotifier<pb.RouteList?> routes = ValueNotifier(null);

  final StreamController<pb.Notice> _notices = StreamController.broadcast();

  /// Things the server wants the user to read now.
  Stream<pb.Notice> get notices => _notices.stream;

  StreamSubscription<pb.Event>? _subscription;
  Timer? _retryTimer;
  Timer? _watchdog;
  int _failures = 0;
  bool _started = false;
  bool _disposed = false;
  pb.Notice? _lastNotice;
  DateTime? _lastNoticeAt;

  /// How many attempts in a row have failed (0 while online).
  int get failedAttempts => _failures;

  bool get isOnline => link.value == LinkState.online;

  /// Opens the live stream. Safe to call more than once.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    _connect();
  }

  /// Tries again at once instead of waiting for the scheduled attempt.
  void retryNow() {
    if (_disposed || !_started || link.value == LinkState.online) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    _dropSubscription();
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    _armWatchdog();
    try {
      _subscription = api.subscribe().listen(
        _onEvent,
        onError: (Object error, StackTrace _) => _onLost(error),
        onDone: _onLost,
        cancelOnError: true,
      );
    } catch (_) {
      _onLost();
    }
  }

  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(staleAfter, _onLost);
  }

  void _dropSubscription() {
    _watchdog?.cancel();
    _watchdog = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void _onLost([Object? error]) {
    if (_disposed) return;
    _dropSubscription();
    if (_retryTimer != null) return; // already waiting for the next attempt
    refusal.value = error is ApiException && error.failure == ApiFailure.refused ? error.userMessage : null;
    link.value = LinkState.offline;
    // What was live is not any more.
    pose.value = pb.RobotPose();
    scan.value = Float32List(0);
    nav.value = pb.NavStatus();
    final delay = retryDelays[_failures < retryDelays.length ? _failures : retryDelays.length - 1];
    _failures++;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      _connect();
    });
  }

  void _onEvent(pb.Event event) {
    if (_disposed) return;
    _armWatchdog();
    if (link.value != LinkState.online) {
      _failures = 0;
      refusal.value = null;
      link.value = LinkState.online;
    }
    switch (event.whichKind()) {
      case pb.Event_Kind.status:
        status.value = event.status;
      case pb.Event_Kind.pose:
        pose.value = event.pose;
      case pb.Event_Kind.scan:
        scan.value = Float32List.fromList(event.scan.xy);
      case pb.Event_Kind.map:
        final m = event.map;
        mapImage.value = m.width == 0 || m.height == 0 || m.png.isEmpty ? null : m;
      case pb.Event_Kind.nav:
        nav.value = event.nav;
      case pb.Event_Kind.places:
        places.value = event.places;
      case pb.Event_Kind.routes:
        routes.value = event.routes;
      case pb.Event_Kind.notice:
        _onNotice(event.notice);
      case pb.Event_Kind.notSet:
        break;
    }
  }

  void _onNotice(pb.Notice notice) {
    // When the stream is opened anew right after a notice was sent, the
    // same notice can arrive twice.
    final now = _now();
    final last = _lastNotice;
    if (last != null &&
        last.text == notice.text &&
        last.level == notice.level &&
        now.difference(_lastNoticeAt!).abs() < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastNotice = notice;
    _lastNoticeAt = now;
    _notices.add(notice);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _retryTimer?.cancel();
    _dropSubscription();
    unawaited(_notices.close());
    link.dispose();
    refusal.dispose();
    status.dispose();
    pose.dispose();
    scan.dispose();
    mapImage.dispose();
    nav.dispose();
    places.dispose();
    routes.dispose();
  }
}
