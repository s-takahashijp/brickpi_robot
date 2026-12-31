import 'dart:async';

import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/state/drive_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

class _Call {
  _Call(this.at, this.linear, this.angular, this.speedScale);
  final Duration at;
  final double linear;
  final double angular;
  final double speedScale;
  final Completer<pb.DriveReply> completer = Completer();

  bool get isZero => linear == 0 && angular == 0;

  @override
  String toString() => '(${at.inMilliseconds} ms: $linear, $angular)';
}

/// Records Drive calls. Answers at once unless [hold] is set.
class _DriveApi implements RobotApi {
  final List<_Call> calls = [];
  bool hold = false;
  pb.DriveReply reply = pb.DriveReply(accepted: true);
  Object? failure;
  late Duration Function() elapsed;

  @override
  Future<pb.DriveReply> drive({required double linear, required double angular, required double speedScale}) {
    final call = _Call(elapsed(), linear, angular, speedScale);
    calls.add(call);
    if (!hold) {
      if (failure != null) {
        call.completer.completeError(failure!);
      } else {
        call.completer.complete(reply);
      }
    }
    return call.completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _ms = Duration(milliseconds: 1);

void main() {
  late _DriveApi api;
  late DriveController drive;

  void run(void Function(FakeAsync async) body) {
    fakeAsync((async) {
      api = _DriveApi()..elapsed = () => async.elapsed;
      drive = DriveController(api);
      body(async);
      drive.dispose();
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
    });
  }

  test('about ten commands a second while the stick is held', () {
    run((async) {
      drive.setStick(0.8, -0.3);
      async.elapse(_ms * 1000);
      // One at once, then one every 100 ms.
      expect(api.calls.length, inInclusiveRange(10, 11));
      for (var i = 1; i < api.calls.length; i++) {
        expect((api.calls[i].at - api.calls[i - 1].at).inMilliseconds, 100);
      }
      expect(api.calls.first.at, Duration.zero);
      expect(api.calls.every((c) => c.linear == 0.8 && c.angular == -0.3), isTrue);
      expect(api.calls.every((c) => c.speedScale == 0.5), isTrue);
      expect(drive.isSending, isTrue);
      drive.release();
    });
  });

  test('the newest stick position and speed limit are sent', () {
    run((async) {
      drive.setStick(0.2, 0);
      async.elapse(_ms * 150);
      drive.setStick(1.0, 0.5);
      drive.speedScale = 0.9;
      async.elapse(_ms * 100);
      expect(api.calls.last.linear, 1.0);
      expect(api.calls.last.angular, 0.5);
      expect(api.calls.last.speedScale, 0.9);
      // Moving the stick does not add commands of its own.
      final n = api.calls.length;
      for (var i = 0; i < 50; i++) {
        drive.setStick(0.5, 0.5);
      }
      expect(api.calls.length, n);
      drive.release();
    });
  });

  test('exactly one zero command on release, then silence', () {
    run((async) {
      drive.setStick(1, 0);
      async.elapse(_ms * 350);
      final before = api.calls.length;
      expect(api.calls.any((c) => c.isZero), isFalse);
      drive.release();
      async.elapse(_ms);
      expect(api.calls.length, before + 1);
      expect(api.calls.last.isZero, isTrue);
      expect(drive.isSending, isFalse);
      async.elapse(_ms * 5000);
      expect(api.calls.length, before + 1);
      // Releasing again sends nothing.
      drive.release();
      async.elapse(_ms * 500);
      expect(api.calls.length, before + 1);
    });
  });

  test('values are limited to -1 .. 1; speed limit to 0.1 .. 1', () {
    run((async) {
      drive.speedScale = 7;
      expect(drive.speedScale, 1.0);
      drive.speedScale = 0;
      expect(drive.speedScale, 0.1);
      drive.setStick(3, -9);
      async.elapse(_ms);
      expect(api.calls.single.linear, 1.0);
      expect(api.calls.single.angular, -1.0);
      expect(api.calls.single.speedScale, 0.1);
      drive.release();
    });
  });

  test('touching the stick without moving it sends nothing', () {
    run((async) {
      drive.setStick(0, 0);
      async.elapse(_ms * 500);
      expect(api.calls, isEmpty);
      drive.release();
      async.elapse(_ms * 500);
      expect(api.calls, isEmpty); // and no zero either: nothing to stop

      // Once it has left the centre, zeros are sent while it is still held.
      drive.setStick(0.5, 0);
      async.elapse(_ms * 100);
      drive.setStick(0, 0);
      async.elapse(_ms * 300);
      expect(api.calls.last.isZero, isTrue);
      expect(drive.isSending, isTrue);
      expect(api.calls.where((c) => c.isZero).length, 3);
      drive.release();
      async.elapse(_ms);
      expect(api.calls.where((c) => c.isZero).length, 4);
    });
  });

  test('on a slow connection commands are skipped, not queued', () {
    run((async) {
      api.hold = true;
      drive.setStick(0.3, 0);
      async.elapse(_ms * 450);
      // The first call has not been answered: nothing else was sent.
      expect(api.calls, hasLength(1));
      drive.setStick(0.9, 0.1);
      api.calls[0].completer.complete(pb.DriveReply(accepted: true));
      async.elapse(_ms);
      // The answer is in: the newest position goes out at once.
      expect(api.calls, hasLength(2));
      expect(api.calls[1].linear, 0.9);
      api.hold = false;
      api.calls[1].completer.complete(pb.DriveReply(accepted: true));
      async.elapse(_ms * 200);
      expect(api.calls.length, greaterThanOrEqualTo(3));
      drive.release();
    });
  });

  test('release during a slow call: zero at once and once more after it', () {
    run((async) {
      api.hold = true;
      drive.setStick(1, 0);
      async.elapse(_ms * 50);
      expect(api.calls, hasLength(1));
      drive.release();
      async.elapse(_ms);
      expect(api.calls, hasLength(2));
      expect(api.calls[1].isZero, isTrue);
      // The slow non-zero command and the zero are answered ...
      api.hold = false;
      api.calls[0].completer.complete(pb.DriveReply(accepted: true));
      api.calls[1].completer.complete(pb.DriveReply(accepted: true));
      async.elapse(_ms);
      // ... and a last zero makes sure "stop" is the final word.
      expect(api.calls, hasLength(3));
      expect(api.calls[2].isZero, isTrue);
      async.elapse(_ms * 1000);
      expect(api.calls, hasLength(3));
    });
  });

  test('after an emergency stop nothing is sent until the stick is let go', () {
    run((async) {
      drive.setStick(1, 0);
      async.elapse(_ms * 250);
      final n = api.calls.length;
      drive.emergencyStop();
      expect(drive.isSending, isFalse);
      // The finger is still on the stick and even moves it.
      drive.setStick(1, 0.2);
      async.elapse(_ms * 1000);
      expect(api.calls.length, n);
      // Let go, touch again: driving works again.
      drive.release();
      async.elapse(_ms);
      expect(api.calls.length, n); // no zero needed: the Stop call did that
      drive.setStick(0.4, 0);
      async.elapse(_ms);
      expect(api.calls.length, n + 1);
      expect(api.calls.last.linear, 0.4);
      drive.release();
    });
  });

  test('an emergency stop while no stick is held does not block the next touch', () {
    run((async) {
      drive.emergencyStop();
      drive.setStick(0.6, 0);
      async.elapse(_ms);
      expect(api.calls, hasLength(1));
      drive.release();
    });
  });

  test('a refusal of the server is exposed and cleared by the next success', () {
    run((async) {
      var notified = 0;
      drive.addListener(() => notified++);
      api.reply = pb.DriveReply(accepted: false, message: '準備中です');
      drive.setStick(1, 0);
      async.elapse(_ms * 250);
      expect(drive.problem, '準備中です');
      final afterRefusal = notified;
      async.elapse(_ms * 300);
      expect(notified, afterRefusal); // the same refusal does not notify again
      api.reply = pb.DriveReply(accepted: true, linear: 0.2, angular: -0.4);
      async.elapse(_ms * 100);
      expect(drive.problem, isNull);
      expect(drive.commandedLinear, 0.2);
      expect(drive.commandedAngular, -0.4);
      drive.release();
    });
  });

  test('a network error is shown as a problem and sending goes on', () {
    run((async) {
      api.failure = const ApiException(ApiFailure.unreachable);
      drive.setStick(1, 0);
      async.elapse(_ms * 250);
      expect(drive.problem, 'サーバーに接続できません');
      expect(api.calls.length, 3);
      api.failure = null;
      async.elapse(_ms * 100);
      expect(drive.problem, isNull);
      drive.release();
    });
  });

  test('disposing while driving sends a last zero', () {
    fakeAsync((async) {
      api = _DriveApi()..elapsed = () => async.elapsed;
      drive = DriveController(api);
      drive.setStick(1, 0);
      async.elapse(_ms * 120);
      final n = api.calls.length;
      drive.dispose();
      async.elapse(_ms * 1000);
      expect(api.calls.length, n + 1);
      expect(api.calls.last.isZero, isTrue);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
