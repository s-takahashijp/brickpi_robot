import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/app_frame.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

/// `Stop` does not get through the first [failures] times.
class _FailingStop extends SpyApi {
  _FailingStop(super.inner, this.failures);

  int failures;

  @override
  Future<pb.Ack> stop() {
    calls.add(ApiCall('stop'));
    if (failures > 0) {
      failures--;
      return Future.error(const ApiException(ApiFailure.unreachable));
    }
    return inner.stop();
  }
}

/// The server can be reached but lets no further screen in.
class _FullHouse extends SpyApi {
  _FullHouse(super.inner);

  static const sentence = '同時に開ける画面の数を超えました。';

  bool full = true;

  @override
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0}) {
    if (!full) return super.subscribe(scanRate: scanRate, poseRate: poseRate);
    calls.add(ApiCall('subscribe'));
    return Stream.error(const ApiException(ApiFailure.refused, sentence));
  }
}

const _imuWarning = '向きセンサー(IMU)のデータが届いていません。向きの精度が下がります。USB ケーブルを確認してください。';

/// What surrounds every screen: status, emergency stop, warnings, the
/// "cannot connect" banner and the demo marker.
void main() {
  setUpAll(loadAppFonts);

  final strip = find.byType(WarningStrip);
  Finder inStrip(Finder what) => find.descendant(of: strip, matching: what);

  group('emergency stop', () {
    testWidgets('sends Stop and says that it worked', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);

      await tester.tap(find.text('緊急停止'));
      await settle(tester);

      expect(spy.of('stop'), hasLength(1));
      expect(find.text('停止しました'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('stays in reach while a dialog is open', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.recordings);

      await tester.tap(find.text('録画を始める'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('緊急停止'));
      await settle(tester);

      expect(spy.of('stop'), hasLength(1));
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'the dialog is still there');
      await closeApp(tester);
    });

    testWidgets('tries again when Stop does not get through', (tester) async {
      final spy = _FailingStop(newFake(), 2);
      await pumpApp(tester, spy);

      await tester.tap(find.text('緊急停止'));
      await settle(tester, const Duration(seconds: 2));

      expect(spy.of('stop'), hasLength(3));
      expect(find.text('停止しました'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('says so when Stop never gets through', (tester) async {
      final spy = _FailingStop(newFake(), 99);
      await pumpApp(tester, spy);

      await tester.tap(find.text('緊急停止'));
      await settle(tester, const Duration(seconds: 2));

      expect(spy.of('stop'), hasLength(3));
      expect(find.textContaining('停止の指示が届きませんでした'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a held stick sends nothing more after the stop until it is let go', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      final stick = find.byType(Joystick);
      final up = Offset(0, -Joystick.travelFor(tester.getSize(stick).width));

      final finger = await tester.startGesture(tester.getCenter(stick) + up, pointer: 11);
      await settle(tester, const Duration(milliseconds: 500));
      expect(spy.of('drive'), isNotEmpty);

      await tester.tap(find.text('緊急停止'), pointer: 12);
      await settle(tester, const Duration(milliseconds: 200));
      final afterStop = spy.of('drive').length;
      await settle(tester, const Duration(seconds: 1));
      expect(spy.of('drive'), hasLength(afterStop), reason: 'the finger still rests on the stick');

      // Moving the finger does not restart the robot either.
      await finger.moveBy(const Offset(10, 0));
      await settle(tester, const Duration(milliseconds: 500));
      expect(spy.of('drive'), hasLength(afterStop));

      await finger.up();
      await settle(tester);
      final again = await tester.startGesture(tester.getCenter(stick) + up, pointer: 13);
      await settle(tester, const Duration(milliseconds: 500));
      expect(spy.of('drive').length, greaterThan(afterStop), reason: 'a new touch drives again');
      await again.up();
      await settle(tester);
      await closeApp(tester);
    });
  });

  group('demo mode', () {
    testWidgets('is marked on the screen', (tester) async {
      await pumpApp(tester, newFake(), demo: true);
      expect(find.text('デモモード ・ 本物のロボットは動きません'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('no marker with a real server', (tester) async {
      await pumpApp(tester, newFake());
      expect(find.textContaining('デモモード'), findsNothing);
      await closeApp(tester);
    });
  });

  group('status bar', () {
    testWidgets('shows robot, mode, switching progress and recording', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake, route: Routes.recordings);
      final bar = find.byType(StatusBar);
      Finder inBar(Finder what) => find.descendant(of: bar, matching: what);

      expect(inBar(find.text('オンライン')), findsOneWidget);
      expect(inBar(find.text('待機中')), findsOneWidget);

      // Recording: the indicator with the running time.
      fake.startRecording(name: 'テスト').ignore();
      await settle(tester, const Duration(milliseconds: 2500));
      expect(inBar(find.textContaining('録画中 0:0')), findsOneWidget);

      // Switching: the server's progress text.
      fake.startMapping().ignore();
      await settle(tester, const Duration(milliseconds: 150));
      expect(inBar(find.textContaining('切り替え中')), findsOneWidget);
      await settle(tester, const Duration(seconds: 1));
      expect(inBar(find.text('地図を作成中')), findsOneWidget);
      await closeApp(tester);
    });
  });

  group('connection', () {
    testWidgets('says when the server cannot be reached and connects again', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake);
      expect(find.text('オンライン'), findsWidgets);
      expect(find.text('今すぐ再接続'), findsNothing);

      fake.reachable = false;
      await settle(tester, const Duration(milliseconds: 500));
      expect(find.text('サーバーに接続できません'), findsWidgets);
      expect(find.text('今すぐ再接続'), findsOneWidget);
      expect(find.text('緊急停止').hitTestable(), findsOneWidget);

      // The automatic attempts go on failing while the server is away.
      await settle(tester, const Duration(seconds: 5));
      expect(find.text('今すぐ再接続'), findsOneWidget);

      // It comes back by itself at the next attempt (the pause is at most 10 s).
      fake.reachable = true;
      await settle(tester, const Duration(seconds: 11));
      expect(find.text('今すぐ再接続'), findsNothing);
      expect(find.text('オンライン'), findsWidgets);
      await closeApp(tester);
    });

    testWidgets('"今すぐ再接続" does not wait for the next attempt', (tester) async {
      final spy = SpyApi(newFake());
      final fake = spy.inner as FakeRobotApi;
      await pumpApp(tester, spy);
      fake.reachable = false;
      // After several failures the pause between attempts is long.
      await settle(tester, const Duration(seconds: 16));
      expect(find.text('今すぐ再接続'), findsOneWidget);

      fake.reachable = true;
      final attempts = spy.of('subscribe').length;
      await tester.tap(find.text('今すぐ再接続'));
      await settle(tester, const Duration(milliseconds: 300));

      expect(spy.of('subscribe'), hasLength(attempts + 1));
      expect(find.text('今すぐ再接続'), findsNothing);
      expect(find.text('オンライン'), findsWidgets);
      await closeApp(tester);
    });
  });

  group('for screen readers', () {
    // A screen (a route of the navigator) hides from screen readers whatever
    // was painted before it; the frame must not be among that.
    for (final route in [Routes.home, Routes.drive, Routes.maps]) {
      testWidgets('the frame can be read and used on $route', (tester) async {
        final semantics = tester.ensureSemantics();
        final fake = newFake(lidarSilent: true);
        await pumpApp(tester, fake, route: route, demo: true);
        await settle(tester, const Duration(milliseconds: 1500));

        expect(find.bySemanticsLabel(RegExp('緊急停止')), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('デモモード')), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('LiDAR のデータが届いていません')), findsWidgets);
        final stop = tester.getSemantics(find.byType(EmergencyStopButton));
        expect(stop.label, contains('緊急停止'));
        expect(stop.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        // The screen itself is still there as well.
        expect(find.bySemanticsLabel(RegExp(route == Routes.drive ? 'ジョイスティック' : '地図')), findsWidgets);

        fake.reachable = false;
        await settle(tester, const Duration(milliseconds: 500));
        expect(find.bySemanticsLabel(RegExp('サーバーに接続できません')), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('今すぐ再接続')), findsWidgets);

        semantics.dispose();
        await closeApp(tester);
      });
    }

    testWidgets('the frame stays readable while a dialog is open', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, newFake(), route: Routes.recordings);
      await tester.tap(find.text('録画を始める'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('緊急停止')), findsWidgets);
      semantics.dispose();
      await closeApp(tester);
    });
  });

  group('a server that lets no further screen in', () {
    testWidgets('its own sentence is shown instead of "cannot connect"', (tester) async {
      final api = _FullHouse(newFake());
      await pumpApp(tester, api);
      await settle(tester, const Duration(milliseconds: 500));
      expect(find.text(_FullHouse.sentence), findsOneWidget);
      expect(find.text('自動でもう一度試しています'), findsOneWidget);
      expect(find.text('今すぐ再接続'), findsOneWidget);
      expect(find.text('緊急停止').hitTestable(), findsOneWidget);

      // Another screen was closed: the next attempt gets in.
      api.full = false;
      await tester.tap(find.text('今すぐ再接続'));
      await settle(tester, const Duration(milliseconds: 500));
      expect(find.text(_FullHouse.sentence), findsNothing);
      expect(find.text('今すぐ再接続'), findsNothing);
      expect(find.text('オンライン'), findsWidgets);
      await closeApp(tester);
    });
  });

  group('warnings of the server', () {
    testWidgets('none: the strip takes no room', (tester) async {
      await pumpApp(tester, newFake());
      await settle(tester, const Duration(seconds: 2));
      expect(tester.getSize(strip).height, 0);
      expect(inStrip(find.byType(Text)), findsNothing);
      await closeApp(tester);
    });

    testWidgets('are shown on every screen, below the status bar', (tester) async {
      final fake = newFake(lidarSilent: true);
      await pumpApp(tester, fake);
      await settle(tester, const Duration(seconds: 1));

      final routes = [
        Routes.home,
        Routes.mapping,
        Routes.editorFor(FakeRobotApi.demoMapName),
        Routes.navigate,
        Routes.drive,
        Routes.recordings,
        Routes.maps,
      ];
      for (final route in routes) {
        if (route != Routes.home) await openRoute(tester, route);
        await settle(tester, const Duration(milliseconds: 500));

        expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsOneWidget, reason: route);
        expect(inStrip(find.byIcon(Icons.warning_amber)), findsOneWidget, reason: route);

        // It has room of its own: nothing of the status bar is covered.
        final stripRect = tester.getRect(strip);
        final stop = find.byType(EmergencyStopButton);
        expect(
          stripRect.top,
          greaterThanOrEqualTo(tester.getRect(find.byType(StatusBar)).bottom - 0.01),
          reason: route,
        );
        expect(stripRect.overlaps(tester.getRect(stop)), isFalse, reason: route);
        expect(stop.hitTestable(), findsOneWidget, reason: route);
        expect(tester.takeException(), isNull, reason: route);
      }
      await closeApp(tester);
    });

    testWidgets('do not cover the joystick or the controls of the map', (tester) async {
      final fake = newFake(lidarSilent: true);
      await pumpApp(tester, fake, route: Routes.drive);
      await settle(tester, const Duration(seconds: 1));
      final stripRect = tester.getRect(strip);
      expect(stripRect.height, greaterThan(0));

      final stick = find.byType(Joystick);
      expect(stripRect.overlaps(tester.getRect(stick)), isFalse);
      expect(stick.hitTestable(), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('cannot be closed and go away by themselves', (tester) async {
      final fake = newFake(lidarSilent: true);
      await pumpApp(tester, fake);
      await settle(tester, const Duration(seconds: 1));
      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsOneWidget);

      // Nothing to press, and pressing the text changes nothing.
      expect(inStrip(find.byType(IconButton)), findsNothing);
      expect(inStrip(find.byType(InkWell)), findsNothing);
      await tester.tap(inStrip(find.text(FakeRobotApi.lidarWarning)));
      await settle(tester, const Duration(seconds: 10));
      expect(
        inStrip(find.text(FakeRobotApi.lidarWarning)),
        findsOneWidget,
        reason: 'it is not a message that times out',
      );

      // The lidar comes back: the next status has no warning.
      fake.lidarSilent = false;
      await settle(tester, const Duration(milliseconds: 1500));
      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsNothing);
      expect(tester.getSize(strip).height, 0);

      // And it appears again when the trouble is back.
      fake.lidarSilent = true;
      await settle(tester, const Duration(milliseconds: 1500));
      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('one line per warning, the same sentence only once', (tester) async {
      final fake = newFake(lidarSilent: true)..extraWarnings.addAll([_imuWarning, FakeRobotApi.lidarWarning, '  ']);
      await pumpApp(tester, fake, size: desktop);
      await settle(tester, const Duration(seconds: 1));

      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsOneWidget);
      expect(inStrip(find.text(_imuWarning)), findsOneWidget);
      expect(inStrip(find.byIcon(Icons.warning_amber)), findsNWidgets(2));
      // In the order the server gave them.
      expect(
        tester.getTopLeft(find.text(FakeRobotApi.lidarWarning)).dy,
        lessThan(tester.getTopLeft(find.text(_imuWarning)).dy),
      );
      await closeApp(tester);
    });

    testWidgets('a long sentence wraps on a phone instead of being cut off', (tester) async {
      final fake = newFake(lidarSilent: true);
      await pumpApp(tester, fake, size: phone);
      await settle(tester, const Duration(seconds: 1));
      final onPhone = tester.getSize(inStrip(find.text(FakeRobotApi.lidarWarning)));
      expect(tester.takeException(), isNull);
      await closeApp(tester);

      await pumpApp(tester, newFake(lidarSilent: true), size: desktop);
      await settle(tester, const Duration(seconds: 1));
      final onDesktop = tester.getSize(inStrip(find.text(FakeRobotApi.lidarWarning)));
      await closeApp(tester);

      expect(onPhone.width, lessThan(390));
      expect(onPhone.height, greaterThan(onDesktop.height * 1.5), reason: 'two lines on the phone, one on the desktop');
    });

    testWidgets('many warnings leave room for the screen (the strip scrolls)', (tester) async {
      final fake = newFake()..extraWarnings.addAll([for (var i = 1; i <= 12; i++) '$i番目の注意です。$_imuWarning']);
      await pumpApp(tester, fake, size: phone);
      await settle(tester, const Duration(seconds: 1));

      expect(tester.getSize(strip).height, lessThanOrEqualTo(phone.height * 0.33 + 0.01));
      expect(find.text('brickpi_navigation2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('open their room smoothly instead of making the screen jump', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake);
      await settle(tester, const Duration(seconds: 1));
      expect(tester.getSize(strip).height, 0);

      fake.lidarSilent = true;
      // The first frames in which the strip has a height show only a part of it.
      double first = 0;
      for (var i = 0; i < 200 && first == 0; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        first = tester.getSize(strip).height;
      }
      await settle(tester, const Duration(milliseconds: 500));
      final full = tester.getSize(strip).height;

      expect(first, greaterThan(0));
      expect(first, lessThan(full));
      await closeApp(tester);
    });

    testWidgets('are not shown as current while the connection is lost', (tester) async {
      final fake = newFake(lidarSilent: true);
      await pumpApp(tester, fake);
      await settle(tester, const Duration(seconds: 1));
      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsOneWidget);

      fake.reachable = false;
      await settle(tester, const Duration(seconds: 1));
      expect(inStrip(find.text(FakeRobotApi.lidarWarning)), findsNothing);
      expect(find.text('今すぐ再接続'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a refused action shows the server\'s sentence as it is', (tester) async {
      final spy = SpyApi(newFake(lidarSilent: true));
      await pumpApp(tester, spy, route: Routes.mapping);
      await settle(tester, const Duration(seconds: 1));

      await tester.tap(find.text('はじめる'));
      await settle(tester);

      expect(spy.of('startMapping'), hasLength(1));
      // Once in the strip and once as the answer to the button.
      expect(find.text(FakeRobotApi.lidarWarning), findsNWidgets(2));
      expect(find.text('はじめる'), findsOneWidget, reason: 'still on the start panel');
      await closeApp(tester);
    });
  });
}
