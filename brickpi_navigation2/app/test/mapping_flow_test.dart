import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

/// "地図を作る" from the first tap to the saved map, against the simulated
/// robot.
void main() {
  setUpAll(loadAppFonts);

  /// Opens the screen and starts mapping with the live robot.
  Future<SpyApi> startLive(WidgetTester tester, {Size size = phone}) async {
    final spy = SpyApi(newFake());
    await pumpApp(tester, spy, route: Routes.mapping, size: size);
    await tester.tap(find.text('はじめる'));
    await pumpUntilFound(tester, find.text('保存'));
    return spy;
  }

  for (final size in const [phone, desktop]) {
    testWidgets('live: start, drive, save under a name (${size.width.toInt()} wide)', (tester) async {
      final spy = SpyApi(newFake());
      final fake = spy.inner as FakeRobotApi;
      await pumpApp(tester, spy, route: Routes.mapping, size: size);

      // Before: the two ways to begin, no map, no stick.
      expect(find.text('ロボットを動かして作る'), findsOneWidget);
      expect(find.text('録画データから作る'), findsOneWidget);
      expect(find.byType(Joystick), findsNothing);

      await tester.tap(find.text('はじめる'));
      await settle(tester, const Duration(milliseconds: 150));
      expect(spy.of('startMapping').single.args, [''], reason: 'no recording: the live robot');
      // Switching takes a moment; the server's progress text is shown.
      expect(find.text('準備しています…'), findsOneWidget);
      expect(find.textContaining('切り替え中: '), findsOneWidget, reason: 'mode_detail in the status bar');

      await pumpUntilFound(tester, find.text('保存'));
      expect(fake.mode, pb.Mode.MODE_MAPPING);
      expect(find.byType(MapView), findsOneWidget);
      expect(find.byType(Joystick), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('やめる'), findsOneWidget);

      // Drive a little: the robot moves and the map is there.
      final start = fake.robotPose;
      final stick = find.byType(Joystick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);
      final finger = await tester.startGesture(tester.getCenter(stick) + Offset(0, travel));
      await settle(tester, const Duration(seconds: 2));
      await finger.up();
      await settle(tester, const Duration(seconds: 1));
      expect(spy.of('drive').length, greaterThan(15));
      expect((fake.robotPose.position - start.position).length, greaterThan(0.1));
      expect(servicesOf(tester).liveMap.value, isNotNull, reason: 'the growing map arrived');
      expect(servicesOf(tester).session.pose.value.valid, isTrue);
      expect(servicesOf(tester).session.scan.value, isNotEmpty);

      // Save: the name is asked for.
      await tester.tap(find.text('保存'));
      await settle(tester);
      expect(find.text('地図を保存'), findsOneWidget);
      expect(spy.of('finishMapping'), isEmpty);
      await tester.enterText(find.byType(TextField), '  寝室 ');
      await tester.tap(find.text('保存する'));
      await settle(tester);

      expect(spy.of('finishMapping').single.args, ['寝室'], reason: 'trimmed');
      expect(find.text('地図「寝室」を保存しました'), findsOneWidget);

      await tester.tap(find.text('あとで'));
      await settle(tester, const Duration(seconds: 1));
      expect(find.text('brickpi_navigation2'), findsOneWidget, reason: 'back on the home screen');
      expect(find.textContaining('保存した地図(2件)'), findsOneWidget);
      expect(fake.mode, pb.Mode.MODE_IDLE);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  }

  testWidgets('after saving, "部屋を編集する" opens the editor of the new map', (tester) async {
    final spy = await startLive(tester);
    await settle(tester, const Duration(seconds: 1));

    await tester.tap(find.text('保存'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '書斎');
    await tester.tap(find.text('保存する'));
    await settle(tester);
    await tester.tap(find.text('部屋を編集する'));
    await settle(tester, const Duration(seconds: 1));

    expect(find.text('部屋を編集: 書斎'), findsOneWidget);
    expect(spy.of('getMap').last.args, ['書斎']);
    await closeApp(tester);
  });

  testWidgets('saving needs a name, and giving up the dialog saves nothing', (tester) async {
    final spy = await startLive(tester);
    await settle(tester, const Duration(seconds: 1));

    await tester.tap(find.text('保存'));
    await settle(tester);
    await tester.tap(find.text('保存する'));
    await settle(tester);
    expect(find.text('名前を入力してください'), findsOneWidget);
    expect(spy.of('finishMapping'), isEmpty);

    // "やめる" of the dialog (the one of the screen is behind it).
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('やめる')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(spy.of('finishMapping'), isEmpty);
    expect(find.byType(Joystick), findsOneWidget, reason: 'still making the map');
    await closeApp(tester);
  });

  testWidgets('a name that is taken: the server\'s sentence is shown and mapping goes on', (tester) async {
    final spy = await startLive(tester);
    final fake = spy.inner as FakeRobotApi;
    await settle(tester, const Duration(seconds: 1));

    await tester.tap(find.text('保存'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), FakeRobotApi.demoMapName);
    await tester.tap(find.text('保存する'));
    await settle(tester);

    expect(spy.of('finishMapping').single.args, [FakeRobotApi.demoMapName]);
    expect(find.textContaining('という地図はすでにあります'), findsOneWidget);
    expect(fake.mode, pb.Mode.MODE_MAPPING);
    expect(find.byType(Joystick), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('"やめる" asks first; "続ける" keeps the map, "保存せずにやめる" goes idle', (tester) async {
    final spy = await startLive(tester);
    final fake = spy.inner as FakeRobotApi;

    await tester.tap(find.text('やめる'));
    await settle(tester);
    expect(find.text('地図づくりをやめますか?'), findsOneWidget);
    expect(find.text('作成中の地図は保存されません。'), findsOneWidget);
    await tester.tap(find.text('続ける'));
    await settle(tester);
    expect(spy.of('goIdle'), isEmpty);
    expect(fake.mode, pb.Mode.MODE_MAPPING);

    await tester.tap(find.text('やめる'));
    await settle(tester);
    await tester.tap(find.text('保存せずにやめる'));
    await settle(tester, const Duration(seconds: 1));

    expect(spy.of('goIdle'), hasLength(1));
    expect(spy.of('finishMapping'), isEmpty);
    expect(fake.mode, pb.Mode.MODE_IDLE);
    expect(find.text('はじめる'), findsOneWidget, reason: 'the start panel again');
    expect(find.byType(Joystick), findsNothing);
    await closeApp(tester);
  });

  testWidgets('from a recording: progress instead of a joystick, then save', (tester) async {
    final spy = SpyApi(newFake());
    final fake = spy.inner as FakeRobotApi;
    await pumpApp(tester, spy, route: Routes.mapping);

    // The recordings are listed with their date and length.
    expect(find.text('リビング一周'), findsOneWidget);
    expect(find.textContaining('40秒'), findsOneWidget);
    expect(find.text('これで作る'), findsNWidgets(2));

    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text('リビング一周'), matching: find.byType(Row)).first,
        matching: find.text('これで作る'),
      ),
    );
    await pumpUntilFound(tester, find.textContaining('再生中'));

    expect(spy.of('startMapping').single.args, ['リビング一周']);
    expect(fake.mode, pb.Mode.MODE_REPLAY_MAPPING);
    expect(find.text('録画データ「リビング一周」'), findsOneWidget);
    expect(find.byType(Joystick), findsNothing, reason: 'the robot does not move during a replay');
    expect(find.byType(Slider), findsNothing);
    expect(find.byType(MapView), findsOneWidget);

    // The progress follows ReplayStatus.
    double progress() => tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value!;
    final before = progress();
    await settle(tester, const Duration(seconds: 5));
    expect(progress(), greaterThan(before));
    expect(progress(), lessThan(1));
    expect(find.textContaining('/ 0:40'), findsOneWidget);
    expect(spy.of('drive'), isEmpty);

    // It can be saved before the replay is over.
    await tester.tap(find.text('保存'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '録画から');
    await tester.tap(find.text('保存する'));
    await settle(tester);
    expect(spy.of('finishMapping').single.args, ['録画から']);
    expect(find.text('地図「録画から」を保存しました'), findsOneWidget);
    await tester.tap(find.text('あとで'));
    await settle(tester, const Duration(seconds: 1));
    await closeApp(tester);
  });

  testWidgets('from a recording: says when the replay is over', (tester) async {
    final spy = SpyApi(newFake());
    await pumpApp(tester, spy, route: Routes.mapping);
    await tester.tap(find.text('これで作る').first);
    await pumpUntilFound(tester, find.textContaining('再生中'));

    await pumpUntilFound(tester, find.text('再生が終わりました。地図を保存できます'), timeout: const Duration(seconds: 120));
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 1);
    expect(find.text('保存'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the screen follows the server: opened while a map is being made', (tester) async {
    final fake = newFake();
    fake.startMapping().ignore();
    await pumpApp(tester, fake, route: Routes.mapping);
    await pumpUntilFound(tester, find.text('保存'));

    expect(find.byType(Joystick), findsOneWidget);
    expect(find.text('はじめる'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('not possible in navigation mode, and says where to go', (tester) async {
    final fake = newFake();
    fake.startNavigation(FakeRobotApi.demoMapName).ignore();
    await pumpApp(tester, fake, route: Routes.mapping);
    await settle(tester, const Duration(seconds: 1));

    expect(find.text('移動モード中は地図を作れません'), findsOneWidget);
    expect(find.text('はじめる'), findsNothing);
    await tester.tap(find.text('「移動する」を開く'));
    await settle(tester);
    expect(find.text('移動する'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('with a silent lidar a recording can still be turned into a map', (tester) async {
    final spy = SpyApi(newFake(lidarSilent: true));
    final fake = spy.inner as FakeRobotApi;
    await pumpApp(tester, spy, route: Routes.mapping);

    await tester.tap(find.text('はじめる'));
    await settle(tester);
    expect(fake.mode, pb.Mode.MODE_IDLE, reason: 'refused');
    expect(find.text(FakeRobotApi.lidarWarning), findsWidgets);

    await tester.tap(find.text('これで作る').first);
    await pumpUntilFound(tester, find.textContaining('再生中'));
    expect(fake.mode, pb.Mode.MODE_REPLAY_MAPPING);
    await closeApp(tester);
  });
}
