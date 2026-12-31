import 'dart:async';

import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/state/robot_session.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server whose live stream is steered by the test.
class _ScriptedApi implements RobotApi {
  /// One entry per call of [subscribe], with the virtual time of the call.
  final List<Duration> subscribeTimes = [];
  final List<StreamController<pb.Event>> streams = [];
  int cancelled = 0;

  /// When true, every new stream fails at once (server not reachable).
  bool refuse = false;

  /// What a stream that fails at once fails with.
  ApiException failure = const ApiException(ApiFailure.unreachable);

  late Duration Function() elapsed;

  StreamController<pb.Event> get current => streams.last;

  @override
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0}) {
    subscribeTimes.add(elapsed());
    final controller = StreamController<pb.Event>(onCancel: () => cancelled++);
    streams.add(controller);
    if (refuse) {
      controller.addError(failure);
      controller.close();
    }
    return controller.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

pb.Event _status({pb.Mode mode = pb.Mode.MODE_IDLE}) =>
    pb.Event(status: pb.SystemStatus(mode: mode, modeReady: true, robotOnline: true));

const _ms = Duration(milliseconds: 1);
const _s = Duration(seconds: 1);

void main() {
  late _ScriptedApi api;
  late RobotSession session;

  void run(void Function(FakeAsync async) body) {
    fakeAsync((async) {
      api = _ScriptedApi()..elapsed = () => async.elapsed;
      session = RobotSession(api, now: () => DateTime(2026).add(async.elapsed));
      body(async);
      session.dispose();
      async.flushMicrotasks();
    });
  }

  test('connecting, then online with the first event', () {
    run((async) {
      expect(session.link.value, LinkState.connecting);
      session.start();
      session.start(); // a second call changes nothing
      async.elapse(_ms);
      expect(api.subscribeTimes, hasLength(1));
      expect(session.link.value, LinkState.connecting);
      api.current.add(_status(mode: pb.Mode.MODE_MAPPING));
      async.elapse(_ms);
      expect(session.link.value, LinkState.online);
      expect(session.status.value.mode, pb.Mode.MODE_MAPPING);
      expect(session.failedAttempts, 0);
    });
  });

  test('a broken stream means offline; retries wait 1, 2, 4, 8, 10, 10 s', () {
    run((async) {
      session.start();
      async.elapse(_ms);
      api.current.add(_status());
      async.elapse(_ms);
      expect(session.link.value, LinkState.online);

      api.refuse = true;
      final lostAt = async.elapsed;
      api.current.addError(const ApiException(ApiFailure.unreachable));
      async.elapse(_ms);
      expect(session.link.value, LinkState.offline);

      async.elapse(_s * 50);
      final waits = <int>[];
      var previous = lostAt;
      for (final t in api.subscribeTimes.skip(1)) {
        waits.add((t - previous).inMilliseconds);
        previous = t;
      }
      expect(waits, [1000, 2000, 4000, 8000, 10000, 10000, 10000]);
      expect(session.link.value, LinkState.offline);
      expect(session.failedAttempts, greaterThanOrEqualTo(6));
    });
  });

  test('a successful reconnect resets the waiting times', () {
    run((async) {
      api.refuse = true;
      session.start();
      async.elapse(_s * 8); // attempts at 0, 1, 3, 7 s
      expect(api.subscribeTimes.map((t) => t.inSeconds), [0, 1, 3, 7]);
      expect(session.link.value, LinkState.offline);

      // The server comes back; the next attempt (at 15 s) succeeds.
      api.refuse = false;
      async.elapse(_s * 8);
      expect(api.subscribeTimes, hasLength(5));
      expect(session.link.value, LinkState.offline); // nothing received yet
      api.current.add(_status());
      async.elapse(_ms);
      expect(session.link.value, LinkState.online);
      expect(session.failedAttempts, 0);

      // The next loss starts again with a wait of one second.
      final lostAt = async.elapsed;
      api.current.close();
      async.elapse(_ms);
      expect(session.link.value, LinkState.offline);
      async.elapse(_s * 2);
      expect(api.subscribeTimes, hasLength(6));
      expect((api.subscribeTimes.last - lostAt).inMilliseconds, 1000);
    });
  });

  test('the end of the stream (server closed it) is a loss too', () {
    run((async) {
      session.start();
      async.elapse(_ms);
      api.current.add(_status());
      async.elapse(_ms);
      api.current.close();
      async.elapse(_ms);
      expect(session.link.value, LinkState.offline);
      async.elapse(_s);
      expect(api.subscribeTimes, hasLength(2));
    });
  });

  test('silence for six seconds counts as a dead connection', () {
    run((async) {
      session.start();
      async.elapse(_ms);
      api.current.add(_status());
      // Events keep the connection alive ...
      for (var i = 0; i < 10; i++) {
        async.elapse(_s * 5);
        api.current.add(_status());
      }
      async.elapse(_ms);
      expect(session.link.value, LinkState.online);
      expect(api.cancelled, 0);
      // ... silence does not.
      async.elapse(_s * 5 + _ms * 900);
      expect(session.link.value, LinkState.online);
      async.elapse(_ms * 200);
      expect(session.link.value, LinkState.offline);
      expect(api.cancelled, 1); // the silent stream was given up
      async.elapse(_s);
      expect(api.subscribeTimes, hasLength(2));
    });
  });

  test('an attempt that never answers is given up and repeated', () {
    run((async) {
      session.start(); // the stream stays silent
      async.elapse(_s * 5);
      expect(session.link.value, LinkState.connecting);
      async.elapse(_s * 2);
      expect(session.link.value, LinkState.offline);
      expect(api.cancelled, 1);
      async.elapse(_s);
      expect(api.subscribeTimes, hasLength(2));
    });
  });

  test('"reconnect now" does not wait and does not double the stream', () {
    run((async) {
      api.refuse = true;
      session.start();
      async.elapse(_s * 4); // attempts at 0, 1, 3; next would be at 7
      expect(api.subscribeTimes, hasLength(3));
      api.refuse = false;
      session.retryNow();
      async.elapse(_ms);
      expect(api.subscribeTimes, hasLength(4));
      api.current.add(_status());
      async.elapse(_s * 5);
      // The attempt that had been scheduled for 7 s was cancelled.
      expect(api.subscribeTimes, hasLength(4));
      expect(session.link.value, LinkState.online);
      // While online the button does nothing.
      session.retryNow();
      async.elapse(_ms);
      expect(api.subscribeTimes, hasLength(4));
    });
  });

  test('going offline forgets what was live, keeps the rest', () {
    run((async) {
      session.start();
      async.elapse(_ms);
      api.current
        ..add(_status(mode: pb.Mode.MODE_NAVIGATION))
        ..add(pb.Event(pose: pb.RobotPose(valid: true, pose: pb.Pose2D(x: 1, y: 2))))
        ..add(pb.Event(scan: pb.Scan(xy: [1, 2, 3, 4])))
        ..add(pb.Event(nav: pb.NavStatus(state: pb.NavState.NAV_MOVING)))
        ..add(
          pb.Event(
            map: pb.MapImage(name: 'm', width: 2, height: 2, resolution: 0.05, png: [1, 2, 3]),
          ),
        )
        ..add(
          pb.Event(
            places: pb.PlaceList(
              mapName: 'm',
              places: [pb.Place(id: 'p1')],
            ),
          ),
        );
      async.elapse(_ms);
      expect(session.pose.value.valid, isTrue);
      expect(session.scan.value, hasLength(4));
      expect(session.nav.value.state, pb.NavState.NAV_MOVING);
      expect(session.mapImage.value!.name, 'm');

      api.current.addError(const ApiException(ApiFailure.unreachable));
      async.elapse(_ms);
      expect(session.link.value, LinkState.offline);
      expect(session.pose.value.valid, isFalse);
      expect(session.scan.value, isEmpty);
      expect(session.nav.value.state, pb.NavState.NAV_STATE_UNSPECIFIED);
      expect(session.status.value.mode, pb.Mode.MODE_NAVIGATION);
      expect(session.mapImage.value!.name, 'm');
      expect(session.places.value!.places, hasLength(1));
    });
  });

  test('an empty map event clears the map', () {
    run((async) {
      session.start();
      async.elapse(_ms);
      api.current.add(
        pb.Event(
          map: pb.MapImage(name: 'm', width: 2, height: 2, png: [1]),
        ),
      );
      async.elapse(_ms);
      expect(session.mapImage.value, isNotNull);
      api.current.add(pb.Event(map: pb.MapImage()));
      async.elapse(_ms);
      expect(session.mapImage.value, isNull);
    });
  });

  test('notices are passed on; an immediate repetition is dropped', () {
    run((async) {
      final seen = <String>[];
      session.notices.listen((n) => seen.add(n.text));
      session.start();
      async.elapse(_ms);
      pb.Event notice(String text) => pb.Event(
        notice: pb.Notice(level: pb.Notice_Level.WARNING, text: text),
      );
      api.current
        ..add(notice('a'))
        ..add(notice('a')) // the same one again, from an overlapping stream
        ..add(notice('b'));
      async.elapse(_ms);
      expect(seen, ['a', 'b']);
      async.elapse(_s * 2);
      api.current.add(notice('b')); // later: a new occurrence
      async.elapse(_ms);
      expect(seen, ['a', 'b', 'b']);
    });
  });

  test('dispose stops everything', () {
    fakeAsync((async) {
      api = _ScriptedApi()
        ..elapsed = (() => async.elapsed)
        ..refuse = true;
      session = RobotSession(api);
      session.start();
      async.elapse(_s * 2);
      final attempts = api.subscribeTimes.length;
      session.dispose();
      async.elapse(_s * 60);
      expect(api.subscribeTimes, hasLength(attempts));
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a server that answers but does not let the screen in: its sentence is kept', () {
    run((async) {
      const tooMany = '同時に開ける画面の数を超えました。';
      api
        ..refuse = true
        ..failure = const ApiException(ApiFailure.refused, tooMany);
      session.start();
      async.elapse(_ms);
      expect(session.link.value, LinkState.offline);
      expect(session.refusal.value, tooMany);

      // It keeps trying like for any other failure ...
      async.elapse(_s * 4);
      expect(api.subscribeTimes.length, greaterThanOrEqualTo(3));
      expect(session.refusal.value, tooMany);

      // ... and a plain "cannot be reached" replaces the sentence.
      api.failure = const ApiException(ApiFailure.unreachable);
      async.elapse(_s * 5);
      expect(session.link.value, LinkState.offline);
      expect(session.refusal.value, isNull);

      // Once it is let in, nothing of it is left.
      api
        ..failure = const ApiException(ApiFailure.refused, tooMany)
        ..refuse = true;
      async.elapse(_s * 10);
      expect(session.refusal.value, tooMany);
      api.refuse = false;
      async.elapse(_s * 11);
      api.current.add(_status());
      async.elapse(_ms);
      expect(session.link.value, LinkState.online);
      expect(session.refusal.value, isNull);
    });
  });
}
