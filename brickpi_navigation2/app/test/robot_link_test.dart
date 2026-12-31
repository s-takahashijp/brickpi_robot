import 'dart:async';

import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/screens/home_screen.dart';
import 'package:brickpi_nav_app/src/widgets/app_frame.dart';
import 'package:brickpi_nav_app/src/widgets/robot_link_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

/// The server says yes to a restart, but the robot's programs never come up.
class _NeverStarts extends SpyApi {
  _NeverStarts(super.inner);

  @override
  Future<pb.Ack> restartRobot() async {
    calls.add(ApiCall('restartRobot'));
    return pb.Ack(ok: true);
  }
}

const _confirmTitle = 'ロボットに接続し直しますか?';

/// The panel "ロボットとの接続": what it shows in every state of the
/// connection, the buttons that connect and reconnect, where it opens from.
void main() {
  setUpAll(loadAppFonts);

  final panel = find.byType(RobotLinkPanel);
  final restart = find.byKey(RobotLinkPanel.restartButtonKey);
  final progress = find.byKey(RobotLinkPanel.progressKey);
  Finder inPanel(Finder what) => find.descendant(of: panel, matching: what);

  Future<void> openFromHome(WidgetTester tester) async {
    final button = find.byKey(HomeScreen.robotLinkKey);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await settle(tester, const Duration(milliseconds: 500));
    expect(panel, findsOneWidget);
  }

  Future<void> press(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await settle(tester);
  }

  LinkCheckState item(WidgetTester tester, Key key) => tester.widget<LinkCheckItem>(find.byKey(key)).state;
  String itemText(WidgetTester tester, Key key) => tester.widget<LinkCheckItem>(find.byKey(key)).text;
  LinkCheckState device(WidgetTester tester, Key key) => tester.widget<LinkDeviceChip>(find.byKey(key)).state;
  List<LinkCheckState> devices(WidgetTester tester) => [
    device(tester, RobotLinkPanel.motorBoardItemKey),
    device(tester, RobotLinkPanel.lidarFrontItemKey),
    device(tester, RobotLinkPanel.lidarRearItemKey),
    device(tester, RobotLinkPanel.imuItemKey),
  ];
  bool enabled(WidgetTester tester, Finder button) => tester.widget<ButtonStyleButton>(button).onPressed != null;
  String labelOf(Finder button) =>
      (find.descendant(of: button, matching: find.byType(Text)).evaluate().single.widget as Text).data!;

  const ok = LinkCheckState.ok;
  const problem = LinkCheckState.problem;
  const unknown = LinkCheckState.unknown;
  const working = LinkCheckState.working;

  group('what the panel shows', () {
    testWidgets('all is well: every line is fine, no advice, "再接続する"', (tester) async {
      await pumpApp(tester, newFake());
      await openFromHome(tester);

      expect(inPanel(find.text(RobotLinkPanel.title)), findsOneWidget);
      expect(item(tester, RobotLinkPanel.serverItemKey), ok);
      expect(item(tester, RobotLinkPanel.computerItemKey), ok);
      expect(itemText(tester, RobotLinkPanel.computerItemKey), contains(FakeRobotApi.robotAddress));
      expect(item(tester, RobotLinkPanel.programsItemKey), ok);
      expect(itemText(tester, RobotLinkPanel.programsItemKey), '動作中');
      expect(item(tester, RobotLinkPanel.dataItemKey), ok);
      expect(devices(tester), [ok, ok, ok, ok]);
      expect(find.byKey(RobotLinkPanel.adviceKey), findsNothing);
      expect(labelOf(restart), '再接続する');
      expect(enabled(tester, restart), isTrue);
      expect(progress, findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the robot\'s computer does not answer: the rest is not known, no restart', (tester) async {
      final fake = newFake()..robotOnline = false;
      await pumpApp(tester, fake);
      await openFromHome(tester);

      expect(item(tester, RobotLinkPanel.serverItemKey), ok);
      expect(item(tester, RobotLinkPanel.computerItemKey), problem);
      expect(itemText(tester, RobotLinkPanel.computerItemKey), '応答がありません(${FakeRobotApi.robotAddress})');
      expect(item(tester, RobotLinkPanel.programsItemKey), unknown);
      expect(itemText(tester, RobotLinkPanel.programsItemKey), '不明');
      expect(item(tester, RobotLinkPanel.dataItemKey), problem);
      expect(devices(tester), [unknown, unknown, unknown, unknown]);
      expect(inPanel(find.text(FakeRobotApi.unreachableAdvice)), findsOneWidget);
      // The server does not offer a restart and says why.
      expect(labelOf(restart), '接続する');
      expect(enabled(tester, restart), isFalse);
      expect(inPanel(find.text(FakeRobotApi.unreachableBlocked)), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the robot\'s programs are stopped: "接続する" is offered', (tester) async {
      final fake = newFake()..programsStopped = true;
      await pumpApp(tester, fake);
      await openFromHome(tester);

      expect(item(tester, RobotLinkPanel.computerItemKey), ok);
      expect(item(tester, RobotLinkPanel.programsItemKey), problem);
      expect(itemText(tester, RobotLinkPanel.programsItemKey), '停止中');
      expect(item(tester, RobotLinkPanel.dataItemKey), problem);
      expect(itemText(tester, RobotLinkPanel.dataItemKey), '届いていません');
      expect(devices(tester), [unknown, unknown, unknown, unknown]);
      expect(inPanel(find.text(FakeRobotApi.stoppedAdvice)), findsOneWidget);
      expect(labelOf(restart), '接続する');
      expect(enabled(tester, restart), isTrue);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the motor board is silent: only that device is marked', (tester) async {
      final fake = newFake()..motorBoardSilent = true;
      await pumpApp(tester, fake);
      await openFromHome(tester);

      expect(item(tester, RobotLinkPanel.computerItemKey), ok);
      expect(item(tester, RobotLinkPanel.programsItemKey), ok);
      expect(item(tester, RobotLinkPanel.dataItemKey), ok);
      expect(devices(tester), [problem, ok, ok, ok]);
      expect(inPanel(find.text('モーターの基板: 応答なし')), findsOneWidget);
      expect(inPanel(find.text(FakeRobotApi.motorBoardWarning)), findsOneWidget);
      expect(labelOf(restart), '再接続する');

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the lidar is off: the lidars are marked', (tester) async {
      await pumpApp(tester, newFake(lidarSilent: true));
      await openFromHome(tester);

      expect(item(tester, RobotLinkPanel.programsItemKey), ok);
      expect(item(tester, RobotLinkPanel.dataItemKey), ok);
      expect(devices(tester), [ok, problem, problem, ok]);
      expect(inPanel(find.text(FakeRobotApi.lidarWarning)), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('no connection to the server: only that is said, and the server is not asked', (tester) async {
      final fake = newFake();
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      fake.reachable = false;
      await settle(tester, const Duration(seconds: 1));
      await openFromHome(tester);

      expect(item(tester, RobotLinkPanel.serverItemKey), problem);
      expect(item(tester, RobotLinkPanel.computerItemKey), unknown);
      expect(item(tester, RobotLinkPanel.programsItemKey), unknown);
      expect(item(tester, RobotLinkPanel.dataItemKey), unknown);
      expect(devices(tester), [unknown, unknown, unknown, unknown]);
      expect(inPanel(find.text(RobotLinkPanel.serverAdvice)), findsOneWidget);
      expect(enabled(tester, restart), isFalse);

      await settle(tester, const Duration(seconds: 7));
      expect(spy.of('getRobotLink'), isEmpty);

      // The session finds the server again by itself; the panel then asks.
      fake.reachable = true;
      await settle(tester, const Duration(seconds: 12));
      expect(item(tester, RobotLinkPanel.serverItemKey), ok);
      expect(item(tester, RobotLinkPanel.computerItemKey), ok);
      expect(spy.of('getRobotLink'), isNotEmpty);
      expect(find.byKey(RobotLinkPanel.adviceKey), findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a connection to the server that is lost while the panel is open', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake);
      await openFromHome(tester);
      expect(item(tester, RobotLinkPanel.computerItemKey), ok);

      fake.reachable = false;
      await settle(tester, const Duration(seconds: 1));
      expect(item(tester, RobotLinkPanel.serverItemKey), problem);
      expect(item(tester, RobotLinkPanel.computerItemKey), unknown);
      expect(enabled(tester, restart), isFalse);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('connecting and reconnecting', () {
    testWidgets('not connected: "接続する" starts at once, shows progress, then success', (tester) async {
      final fake = newFake()
        ..programsStopped = true
        ..restartTime = const Duration(seconds: 3);
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);

      await press(tester, restart);
      expect(find.text(_confirmTitle), findsNothing);
      expect(spy.of('restartRobot'), hasLength(1));
      expect(progress, findsOneWidget);
      expect(inPanel(find.text(RobotLinkPanel.progressText)), findsOneWidget);
      expect(enabled(tester, restart), isFalse, reason: 'no second restart while one is under way');

      // The programs are starting.
      await settle(tester, const Duration(seconds: 2));
      expect(item(tester, RobotLinkPanel.programsItemKey), working);
      expect(itemText(tester, RobotLinkPanel.programsItemKey), '起動中');
      expect(item(tester, RobotLinkPanel.dataItemKey), working);
      expect(progress, findsOneWidget);

      // They are up: data arrives again.
      await settle(tester, const Duration(seconds: 4));
      expect(progress, findsNothing);
      expect(inPanel(find.text(RobotLinkPanel.successText)), findsOneWidget);
      expect(item(tester, RobotLinkPanel.programsItemKey), ok);
      expect(item(tester, RobotLinkPanel.dataItemKey), ok);
      expect(labelOf(restart), '再接続する');
      expect(enabled(tester, restart), isTrue);
      expect(spy.of('restartRobot'), hasLength(1));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('connected: "再接続する" asks first', (tester) async {
      final fake = newFake()..restartTime = const Duration(seconds: 3);
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);

      // "やめる" changes nothing.
      await press(tester, restart);
      expect(find.text(_confirmTitle), findsOneWidget);
      expect(spy.of('restartRobot'), isEmpty);
      await tester.tap(find.text('やめる'));
      await settle(tester);
      expect(find.text(_confirmTitle), findsNothing);
      expect(spy.of('restartRobot'), isEmpty);
      expect(progress, findsNothing);
      expect(panel, findsOneWidget);

      // Yes: the programs are stopped and started again.
      await press(tester, restart);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('再接続する')));
      await settle(tester);
      expect(spy.of('restartRobot'), hasLength(1));
      expect(progress, findsOneWidget);
      await settle(tester, const Duration(seconds: 2));
      expect(item(tester, RobotLinkPanel.dataItemKey), working);
      // The frame says meanwhile that the robot does not answer.
      expect(find.byKey(StatusBar.reconnectKey), findsOneWidget);

      await settle(tester, const Duration(seconds: 4));
      expect(progress, findsNothing);
      expect(inPanel(find.text(RobotLinkPanel.successText)), findsOneWidget);
      expect(find.byKey(StatusBar.reconnectKey), findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a refusal of the server is shown in its own words', (tester) async {
      const sentence = '地図を保存しているため、いまはロボットを起動し直せません。';
      final fake = newFake()
        ..programsStopped = true
        ..restartRefusal = sentence;
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);

      await press(tester, restart);
      expect(spy.of('restartRobot'), hasLength(1));
      expect(inPanel(find.text(sentence)), findsOneWidget);
      expect(progress, findsNothing);
      expect(enabled(tester, restart), isTrue, reason: 'the user can try again');

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a restart the server does not offer: the button is off and the reason is shown', (tester) async {
      const reason = 'ロボットが移動中のため、いまは接続し直せません。先に移動を止めてください。';
      final fake = newFake()..restartBlocked = reason;
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);

      expect(enabled(tester, restart), isFalse);
      expect(inPanel(find.text(reason)), findsOneWidget);
      await press(tester, restart);
      expect(find.text(_confirmTitle), findsNothing);
      expect(spy.of('restartRobot'), isEmpty);

      // The reason goes: the button works again.
      fake.restartBlocked = '';
      await settle(tester, const Duration(seconds: 3));
      expect(enabled(tester, restart), isTrue);
      expect(inPanel(find.text(reason)), findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('no data after 60 seconds: the advice is shown and the user can try again', (tester) async {
      final fake = newFake()..programsStopped = true;
      final spy = _NeverStarts(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);

      await press(tester, restart);
      expect(progress, findsOneWidget);
      await settle(tester, const Duration(seconds: 58));
      expect(progress, findsOneWidget);
      expect(enabled(tester, restart), isFalse);

      await settle(tester, const Duration(seconds: 3));
      expect(progress, findsNothing);
      expect(inPanel(find.text(RobotLinkPanel.timeoutText)), findsOneWidget);
      expect(inPanel(find.text(FakeRobotApi.stoppedAdvice)), findsOneWidget);
      expect(item(tester, RobotLinkPanel.programsItemKey), problem);
      expect(enabled(tester, restart), isTrue);

      await press(tester, restart);
      expect(spy.of('restartRobot'), hasLength(2));
      expect(progress, findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('refreshing', () {
    testWidgets('every 2 seconds while the panel is open, not any more after it is closed', (tester) async {
      final fake = newFake();
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      expect(spy.of('getRobotLink'), isEmpty, reason: 'nothing is asked before the panel is opened');
      await openFromHome(tester);
      final atOpen = spy.of('getRobotLink').length;
      expect(atOpen, 1);

      await settle(tester, const Duration(seconds: 6));
      expect(spy.of('getRobotLink').length, atOpen + 3);

      // A change on the robot shows up by itself.
      fake.programsStopped = true;
      await settle(tester, const Duration(seconds: 3));
      expect(item(tester, RobotLinkPanel.programsItemKey), problem);

      await press(tester, find.byKey(RobotLinkPanel.closeButtonKey));
      expect(panel, findsNothing);
      final atClose = spy.of('getRobotLink').length;
      await settle(tester, const Duration(seconds: 8));
      expect(spy.of('getRobotLink').length, atClose);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('"状態を更新" asks at once', (tester) async {
      final fake = newFake();
      final spy = SpyApi(fake);
      await pumpApp(tester, spy);
      await openFromHome(tester);
      final before = spy.of('getRobotLink').length;

      fake.motorBoardSilent = true;
      await press(tester, find.byKey(RobotLinkPanel.refreshButtonKey));
      expect(spy.of('getRobotLink').length, before + 1);
      expect(device(tester, RobotLinkPanel.motorBoardItemKey), problem);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a panel closed during a restart leaves nothing behind', (tester) async {
      final fake = newFake()..programsStopped = true;
      await pumpApp(tester, SpyApi(fake));
      await openFromHome(tester);
      await press(tester, restart);
      expect(progress, findsOneWidget);

      await press(tester, find.byKey(RobotLinkPanel.closeButtonKey));
      expect(panel, findsNothing);
      // The robot comes up all the same.
      await settle(tester, const Duration(seconds: 6));
      expect(find.text('オンライン'), findsWidgets);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('where the panel opens from', () {
    testWidgets('the first screen: "接続の状態" while connected, "接続する" while not', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake);
      final button = find.byKey(HomeScreen.robotLinkKey);
      expect(labelOf(button), '接続の状態');
      expect(tester.widget(button), isA<OutlinedButton>());

      fake.robotOnline = false;
      await settle(tester, const Duration(seconds: 2));
      expect(labelOf(button), '接続する');
      expect(tester.widget(button), isA<FilledButton>(), reason: 'the main action while the robot is silent');

      await openFromHome(tester);
      expect(item(tester, RobotLinkPanel.computerItemKey), problem);
      await press(tester, find.byKey(RobotLinkPanel.closeButtonKey));
      expect(panel, findsNothing);
      expect(find.text('brickpi_navigation2'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    for (final route in [Routes.home, Routes.drive, Routes.navigate, Routes.maps]) {
      testWidgets('"再接続" of the status bar on "$route" while the robot is silent', (tester) async {
        final fake = newFake();
        await pumpApp(tester, fake, route: route);
        final button = find.byKey(StatusBar.reconnectKey);
        expect(button, findsNothing);

        fake.programsStopped = true;
        await settle(tester, const Duration(seconds: 2));
        expect(button.hitTestable(), findsOneWidget);
        expect(find.descendant(of: button, matching: find.text('再接続')), findsOneWidget);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));

        await tester.tap(button);
        await settle(tester, const Duration(milliseconds: 500));
        expect(panel, findsOneWidget);
        expect(item(tester, RobotLinkPanel.programsItemKey), problem);
        // The emergency stop stays in reach, and a second tap opens no second panel.
        expect(find.byType(EmergencyStopButton).hitTestable(), findsOneWidget);
        await tester.tap(button);
        await settle(tester);
        expect(panel, findsOneWidget);

        // Connect from here: the button of the status bar goes when the robot is back.
        await press(tester, restart);
        expect(progress, findsOneWidget);
        await settle(tester, const Duration(seconds: 7));
        expect(inPanel(find.text(RobotLinkPanel.successText)), findsOneWidget);
        expect(button, findsNothing);

        await press(tester, find.byKey(RobotLinkPanel.closeButtonKey));
        expect(panel, findsNothing);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }

    testWidgets('no "再接続" in the status bar without a connection to the server', (tester) async {
      final fake = newFake()..robotOnline = false;
      await pumpApp(tester, fake);
      await settle(tester, const Duration(seconds: 1));
      expect(find.byKey(StatusBar.reconnectKey), findsOneWidget);

      fake.reachable = false;
      await settle(tester, const Duration(seconds: 1));
      expect(find.byKey(StatusBar.reconnectKey), findsNothing);
      // The banner about the server has its own button.
      expect(find.text('今すぐ再接続'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('sizes', () {
    const sizes = [Size(360, 640), Size(640, 360), Size(768, 1024), Size(1280, 800)];

    void expectFits(WidgetTester tester, Size size, String reason) {
      expect(tester.takeException(), isNull, reason: reason);
      final rect = tester.getRect(panel);
      expect(rect.left >= 0 && rect.top >= 0, isTrue, reason: reason);
      expect(rect.right <= size.width && rect.bottom <= size.height, isTrue, reason: reason);
      // Below the status bar: the emergency stop stays free.
      final stop = find.byType(EmergencyStopButton);
      expect(stop.hitTestable(), findsOneWidget, reason: reason);
      final pressable = find.byWidgetPredicate((w) => w is ButtonStyleButton || w is IconButton);
      for (final element in pressable.hitTestable().evaluate()) {
        final box = element.renderObject! as RenderBox;
        expect(box.size.height, greaterThanOrEqualTo(48), reason: '${element.widget} $reason');
        expect(box.size.width, greaterThanOrEqualTo(48), reason: '${element.widget} $reason');
      }
    }

    for (final size in sizes) {
      final tag = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('$tag: every state fits, every button can be reached', (tester) async {
        final fake = newFake();
        final spy = SpyApi(fake);
        await pumpApp(tester, spy, size: size);
        await openFromHome(tester);
        expectFits(tester, size, 'all is well');

        fake.robotOnline = false;
        await settle(tester, const Duration(seconds: 3));
        expect(item(tester, RobotLinkPanel.computerItemKey), problem);
        expectFits(tester, size, 'computer silent, with advice and the reason');

        fake
          ..robotOnline = true
          ..lidarSilent = true
          ..motorBoardSilent = true
          ..extraWarnings.add('向きセンサー(IMU)のデータが届いていません。向きの精度が下がります。USB ケーブルを確認してください。');
        await settle(tester, const Duration(seconds: 3));
        expect(devices(tester), [problem, problem, problem, ok]);
        expectFits(tester, size, 'devices silent, warnings in the frame');

        fake
          ..lidarSilent = false
          ..motorBoardSilent = false
          ..extraWarnings.clear()
          ..programsStopped = true;
        await settle(tester, const Duration(seconds: 3));
        for (final key in [
          RobotLinkPanel.refreshButtonKey,
          RobotLinkPanel.restartButtonKey,
          RobotLinkPanel.closeButtonKey,
        ]) {
          await tester.ensureVisible(find.byKey(key));
          await tester.pump();
          expect(find.byKey(key).hitTestable(), findsOneWidget, reason: '$key');
        }
        await press(tester, restart);
        expect(spy.of('restartRobot'), hasLength(1));
        expect(progress, findsOneWidget);
        expectFits(tester, size, 'starting');
        await settle(tester, const Duration(seconds: 7));
        expect(inPanel(find.text(RobotLinkPanel.successText)), findsOneWidget);
        expectFits(tester, size, 'back');

        // The confirmation on top of the panel.
        await press(tester, restart);
        expect(find.text(_confirmTitle), findsOneWidget);
        expectFits(tester, size, 'confirmation');
        await tester.tap(find.text('やめる'));
        await settle(tester);

        await press(tester, find.byKey(RobotLinkPanel.closeButtonKey));
        expect(panel, findsNothing);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });

      testWidgets('$tag: the state card and the status bar with their buttons', (tester) async {
        final fake = newFake()..robotOnline = false;
        await pumpApp(tester, fake, size: size);
        await settle(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        final frameButton = find.byKey(StatusBar.reconnectKey);
        expect(frameButton.hitTestable(), findsOneWidget);
        expect(tester.getSize(frameButton).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(frameButton).width, greaterThanOrEqualTo(48));
        final stop = find.byType(EmergencyStopButton);
        expect(tester.getSize(stop).width, greaterThanOrEqualTo(100));
        expect(find.descendant(of: find.byType(StatusBar), matching: find.text('応答なし')), findsOneWidget);
        final home = find.byKey(HomeScreen.robotLinkKey);
        await tester.ensureVisible(home);
        await tester.pump();
        expect(home.hitTestable(), findsOneWidget);
        expect(tester.getSize(home).height, greaterThanOrEqualTo(48));

        // Recording as well: the status bar is at its fullest.
        fake.robotOnline = true;
        await settle(tester, const Duration(seconds: 1));
        // Not awaited: the answer comes while time passes in settle().
        unawaited(fake.startRecording(name: 'テスト'));
        await settle(tester);
        fake.programsStopped = true;
        await settle(tester, const Duration(seconds: 2));
        expect(frameButton.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }

    testWidgets('a phone that is turned keeps the panel and its progress', (tester) async {
      final fake = newFake()
        ..programsStopped = true
        ..restartTime = const Duration(seconds: 8);
      await pumpApp(tester, fake, size: const Size(360, 640));
      await openFromHome(tester);
      await press(tester, restart);
      expect(progress, findsOneWidget);

      tester.view.physicalSize = const Size(640, 360);
      await settle(tester);
      expect(panel, findsOneWidget);
      expect(progress, findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(360, 640);
      await settle(tester, const Duration(seconds: 11));
      expect(inPanel(find.text(RobotLinkPanel.successText)), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });
}
