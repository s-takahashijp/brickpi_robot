import 'dart:math' as math;

import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/map/pose_picker.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

// Places of the simulated home (see FakeRobotApi._addDemoContent).
const _charger = MapPoint(-1.15, -1.0);
const _door = MapPoint(1.9, -0.05);
const _bed = MapPoint(3.9, 1.5);

/// "移動する" from choosing the map to arriving, against the simulated robot.
void main() {
  setUpAll(loadAppFonts);

  Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  String placeId(WidgetTester tester, String name) =>
      servicesOf(tester).session.places.value!.places.firstWhere((p) => p.name == name).id;

  /// Opens the screen, chooses the map and waits for the question "where is
  /// the robot?".
  Future<SpyApi> enterNavigation(WidgetTester tester, {Size size = phone, bool lidarSilent = false}) async {
    final spy = SpyApi(newFake(lidarSilent: lidarSilent));
    await pumpApp(tester, spy, route: Routes.navigate, size: size);
    await tester.tap(find.text('この地図で移動する'));
    if (!lidarSilent) await pumpUntilFound(tester, find.text('ここに合わせる'));
    return spy;
  }

  /// Tells the app that the robot stands on its charger (where the simulated
  /// one really is) and waits until the server has taken it.
  Future<void> localize(WidgetTester tester) async {
    await tester.tapAt(mapToGlobal(tester, _charger));
    await tester.pump();
    await tester.tap(find.text('ここに合わせる'));
    await pumpUntilFound(tester, find.text('充電台に戻る'));
  }

  Future<SpyApi> readyToGo(WidgetTester tester, {Size size = phone}) async {
    final spy = await enterNavigation(tester, size: size);
    await localize(tester);
    return spy;
  }

  for (final size in const [phone, desktop]) {
    testWidgets('choose the map, say where the robot is, go to a place (${size.width.toInt()} wide)', (tester) async {
      final spy = SpyApi(newFake());
      final fake = spy.inner as FakeRobotApi;
      await pumpApp(tester, spy, route: Routes.navigate, size: size);

      // 1. The map.
      expect(find.text('どの地図で移動しますか?'), findsOneWidget);
      expect(find.text(FakeRobotApi.demoMapName), findsOneWidget);
      await tester.tap(find.text('この地図で移動する'));
      await settle(tester, const Duration(milliseconds: 150));
      expect(spy.of('startNavigation').single.args, [FakeRobotApi.demoMapName]);
      expect(find.text('準備しています…'), findsOneWidget);
      await pumpUntilFound(tester, find.text('ここに合わせる'));
      expect(fake.mode, pb.Mode.MODE_NAVIGATION);

      // 2. Not localized yet: the app asks where the robot is, and nothing
      //    can be sent anywhere.
      expect(servicesOf(tester).session.status.value.localized, isFalse);
      expect(find.text('現在地を合わせる'), findsOneWidget);
      expect(find.text('充電台に戻る'), findsNothing);
      await tester.tap(find.text('ここに合わせる'));
      await settle(tester);
      expect(spy.of('setInitialPose'), isEmpty, reason: 'no position chosen yet');

      // Tap the position ...
      final base = mapToGlobal(tester, _charger);
      await tester.tapAt(base);
      await tester.pump();
      // ... and drag the knob of the arrow from "up" round to "left".
      final finger = await tester.startGesture(base + const Offset(0, -PosePicker.arrowLength));
      await finger.moveBy(const Offset(-25, 8));
      await finger.moveBy(const Offset(-20, 25));
      await finger.moveTo(base + const Offset(-PosePicker.arrowLength, 0));
      await finger.up();
      await tester.pump();

      await tester.tap(find.text('ここに合わせる'));
      await settle(tester);
      final initial = spy.of('setInitialPose').single.args[0]! as pb.Pose2D;
      expect(initial.x, closeTo(_charger.x, 0.01));
      expect(initial.y, closeTo(_charger.y, 0.01));
      expect(normalizeAngle(initial.yaw - math.pi).abs(), lessThan(0.02), reason: 'facing left');
      expect(find.text('現在地を確認しています…'), findsOneWidget);

      await pumpUntilFound(tester, find.text('充電台に戻る'));
      expect(servicesOf(tester).session.status.value.localized, isTrue);
      expect(find.text('行き先を選んでください'), findsOneWidget);
      expect(find.text('現在地を合わせる'), findsNothing);

      // 3. Tap a place on the map: it asks before the robot moves.
      await tester.tapAt(mapToGlobal(tester, _door));
      await settle(tester);
      expect(find.text('「ドアの前」へ移動しますか?'), findsOneWidget);
      expect(spy.of('goToPlace'), isEmpty);
      await tester.tap(inDialog('移動する'));
      await settle(tester, const Duration(milliseconds: 600));
      expect(spy.of('goToPlace').single.args, [placeId(tester, 'ドアの前')]);

      // 4. What the robot is doing, with the planned path and a way to stop.
      final nav = servicesOf(tester).session.nav.value;
      expect(nav.state, pb.NavState.NAV_MOVING);
      expect(nav.pathXy.length, greaterThanOrEqualTo(4));
      expect(find.text('ドアの前へ移動'), findsOneWidget);
      expect(find.textContaining('残り '), findsOneWidget);
      expect(find.text('中止'), findsOneWidget);

      // 5. It arrives.
      await pumpUntilFound(tester, find.text('到着しました'), timeout: const Duration(seconds: 90));
      expect(find.text('中止'), findsNothing);
      expect(fake.robotPose.position.distanceTo(_door), lessThan(0.15));
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  }

  testWidgets('a place can also be chosen from the list', (tester) async {
    final spy = await readyToGo(tester, size: desktop);

    await tester.tap(find.text('ベッド'));
    await settle(tester);
    expect(find.text('「ベッド」へ移動しますか?'), findsOneWidget);
    await tester.tap(inDialog('やめる'));
    await settle(tester);
    expect(spy.of('goToPlace'), isEmpty, reason: 'the user said no');

    await tester.tap(find.text('ベッド'));
    await settle(tester);
    await tester.tap(inDialog('移動する'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('goToPlace').single.args, [placeId(tester, 'ベッド')]);
    expect(find.text('ベッドへ移動'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('"中止" cancels the move', (tester) async {
    final spy = await readyToGo(tester);
    final fake = spy.inner as FakeRobotApi;

    await tester.tapAt(mapToGlobal(tester, _bed));
    await settle(tester);
    await tester.tap(inDialog('移動する'));
    await settle(tester, const Duration(seconds: 2));
    expect(fake.navStatus.state, pb.NavState.NAV_MOVING);

    await tester.tap(find.text('中止'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('cancelNavigation'), hasLength(1));
    expect(find.text('中止しました'), findsOneWidget);
    expect(find.text('中止'), findsNothing);
    final rest = fake.robotPose;
    await settle(tester, const Duration(seconds: 1));
    expect(fake.robotPose.position.distanceTo(rest.position), lessThan(1e-6));
    await closeApp(tester);
  });

  testWidgets('a failed move shows the reason the server gives', (tester) async {
    final spy = await readyToGo(tester);
    final fake = spy.inner as FakeRobotApi;

    await tester.tapAt(mapToGlobal(tester, _bed));
    await settle(tester);
    await tester.tap(inDialog('移動する'));
    await settle(tester, const Duration(seconds: 1));

    fake.debugFailNavigation('通り道がふさがっています');
    await settle(tester, const Duration(milliseconds: 600));
    expect(find.text('移動できませんでした'), findsOneWidget);
    expect(find.textContaining('通り道がふさがっています'), findsOneWidget);
    expect(find.text('中止'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a long press on the map sends the robot to that point', (tester) async {
    final spy = await readyToGo(tester);
    const target = MapPoint(0.6, -0.4);

    await tester.longPressAt(mapToGlobal(tester, target));
    await settle(tester);
    expect(find.text('地図上の点へ移動'), findsOneWidget);
    expect(spy.of('goToPose'), isEmpty, reason: 'only after "ここへ移動する"');

    await tester.tap(find.text('ここへ移動する'));
    await settle(tester, const Duration(milliseconds: 600));
    final call = spy.of('goToPose').single;
    final pose = call.args[0]! as pb.Pose2D;
    expect(pose.x, closeTo(target.x, 0.02));
    expect(pose.y, closeTo(target.y, 0.02));
    expect(call.args[1], isTrue, reason: 'the arrow was not touched: any heading will do');
    expect(find.text('地図上の点へ移動'), findsOneWidget, reason: 'now as the name of the task');
    expect(find.text('ここへ移動する'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('"地図上の点へ": tap the point, turn the arrow, go', (tester) async {
    final spy = await readyToGo(tester);
    const target = MapPoint(0.2, 0.1);

    await tester.tap(find.text('地図上の点へ'));
    await settle(tester);
    await tester.tap(find.text('ここへ移動する'));
    await settle(tester);
    expect(spy.of('goToPose'), isEmpty, reason: 'no point chosen yet');

    // The hint took room above the map: positions are read after it is there.
    final base = mapToGlobal(tester, target);
    await tester.tapAt(base);
    await tester.pump();
    final finger = await tester.startGesture(base + const Offset(0, -PosePicker.arrowLength));
    await finger.moveBy(const Offset(25, 8));
    await finger.moveBy(const Offset(20, 25));
    await finger.moveTo(base + const Offset(PosePicker.arrowLength, 0));
    await finger.up();
    await tester.pump();

    await tester.tap(find.text('ここへ移動する'));
    await settle(tester, const Duration(milliseconds: 600));
    final call = spy.of('goToPose').single;
    final pose = call.args[0]! as pb.Pose2D;
    expect(pose.x, closeTo(target.x, 0.02));
    expect(pose.y, closeTo(target.y, 0.02));
    expect(pose.yaw.abs(), lessThan(0.02), reason: 'facing right');
    expect(call.args[1], isFalse, reason: 'the heading was chosen and counts');
    await closeApp(tester);
  });

  testWidgets('near the edge of the view the map moves over so that the arrow stays within reach', (tester) async {
    final spy = await enterNavigation(tester);
    final view = tester.getRect(find.byType(MapView));

    // So close to the top of the view that the knob of the arrow, which is
    // drawn above the chosen point, would be off the screen.
    final tapped = Offset(view.center.dx, view.top + 14);
    final target = tester.state<MapViewState>(find.byType(MapView)).transform.toMap(tapped - view.topLeft);
    await tester.tapAt(tapped);
    await tester.pump();

    final base = mapToGlobal(tester, target);
    final knob = base + const Offset(0, -PosePicker.arrowLength);
    expect(knob.dx, closeTo(tapped.dx, 0.01));
    expect(knob.dy, closeTo(view.top + PosePicker.knobReach, 0.01), reason: 'the map moved down, just far enough');

    // The knob is where it is drawn and can be turned to the right.
    final finger = await tester.startGesture(knob);
    await finger.moveBy(const Offset(25, 8));
    await finger.moveBy(const Offset(20, 25));
    await finger.moveTo(base + const Offset(PosePicker.arrowLength, 0));
    await finger.up();
    await tester.pump();

    await tester.tap(find.text('ここに合わせる'));
    await settle(tester, const Duration(milliseconds: 600));
    final pose = spy.of('setInitialPose').single.args[0]! as pb.Pose2D;
    expect(pose.x, closeTo(target.x, 0.02));
    expect(pose.y, closeTo(target.y, 0.02));
    expect(pose.yaw.abs(), lessThan(0.02), reason: 'facing right');
    await closeApp(tester);
  });

  testWidgets('when the choosing is over the map shows what it showed before', (tester) async {
    await readyToGo(tester);
    await tester.tap(find.text('地図上の点へ'));
    await settle(tester);
    final view = tester.getRect(find.byType(MapView));
    final before = mapToGlobal(tester, _door);

    // A point at the very top of the view: the map moves down for the arrow.
    await tester.tapAt(Offset(view.center.dx, view.top + 14));
    await tester.pump();
    final moved = mapToGlobal(tester, _door) - before;
    expect(moved.dx, closeTo(0, 0.01));
    expect(moved.dy, closeTo(PosePicker.knobReach + PosePicker.arrowLength - 14, 0.01));

    // The hint above the map goes away with the choosing, so the view has
    // another size afterwards: compared is what the map shows, not pixels.
    await tester.tap(find.text('やめる'));
    await settle(tester);
    final state = tester.state<MapViewState>(find.byType(MapView));
    expect(state.widget.controller.follow.value, MapFollow.fit, reason: 'the whole map again');
    await closeApp(tester);
  });

  testWidgets('choosing a point can be given up', (tester) async {
    final spy = await readyToGo(tester);
    await tester.tap(find.text('地図上の点へ'));
    await settle(tester);
    await tester.tapAt(mapToGlobal(tester, const MapPoint(0.2, 0.1)));
    await tester.pump();

    await tester.tap(find.text('やめる'));
    await settle(tester);
    expect(spy.of('goToPose'), isEmpty);
    expect(find.text('充電台に戻る'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a route is started with or without repeating', (tester) async {
    final spy = await readyToGo(tester);
    final routeId = servicesOf(tester).session.routes.value!.routes.single.id;

    await tester.tap(find.text('ルート'));
    await settle(tester);
    expect(find.text('見回り'), findsOneWidget);
    expect(find.text('4か所をまわる'), findsOneWidget);

    await tester.tap(find.text('スタート'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('followRoute').single.args, [routeId, false]);
    expect(find.textContaining('巡回: 見回り'), findsOneWidget);
    expect(find.textContaining('1 / 4 か所目'), findsOneWidget, reason: 'waypoint i/n');
    expect(servicesOf(tester).session.nav.value.waypointCount, 4);

    await tester.tap(find.text('中止'));
    await settle(tester, const Duration(milliseconds: 600));

    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('スタート'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('followRoute').last.args, [routeId, true]);
    await closeApp(tester);
  });

  testWidgets('"充電台に戻る" sends the robot home', (tester) async {
    final spy = await readyToGo(tester);
    final fake = spy.inner as FakeRobotApi;

    // First away from the charger, by hand.
    fake.debugPlaceRobot(const MapPose(0.5, 0.0, 0));
    await tester.tap(find.text('充電台に戻る'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('returnToCharger'), hasLength(1));
    expect(find.text('充電台へ戻る'), findsOneWidget);

    await pumpUntilFound(tester, find.text('到着しました'), timeout: const Duration(seconds: 90));
    expect(fake.robotPose.position.distanceTo(_charger), lessThan(0.15));
    await closeApp(tester);
  });

  testWidgets('the joystick is one tap away, and driving by hand ends the move', (tester) async {
    final spy = await readyToGo(tester);
    final fake = spy.inner as FakeRobotApi;

    await tester.tapAt(mapToGlobal(tester, _bed));
    await settle(tester);
    await tester.tap(inDialog('移動する'));
    await settle(tester, const Duration(seconds: 1));
    expect(fake.navStatus.state, pb.NavState.NAV_MOVING);

    expect(find.byType(Joystick), findsNothing);
    await tester.tap(find.text('手動'));
    await settle(tester);
    final stick = find.byType(Joystick);
    expect(stick, findsOneWidget);
    expect(find.byType(MapView), findsOneWidget, reason: 'the map stays in view');

    final travel = Joystick.travelFor(tester.getSize(stick).width);
    final finger = await tester.startGesture(tester.getCenter(stick) + Offset(-travel, 0));
    await settle(tester, const Duration(milliseconds: 600));
    await finger.up();
    await settle(tester, const Duration(milliseconds: 600));

    expect(spy.of('drive'), isNotEmpty);
    expect(fake.navStatus.state, pb.NavState.NAV_CANCELED);
    expect(find.text('中止しました'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('"現在地を合わせ直す" starts from the known position and can be given up', (tester) async {
    final spy = await readyToGo(tester, size: desktop);
    final before = spy.of('setInitialPose').length;

    // On a wide screen it is a button next to the title.
    await tester.tap(find.text('現在地を合わせ直す'));
    await settle(tester);
    expect(find.text('現在地を合わせる'), findsOneWidget);
    expect(find.text('現在地を合わせ直す'), findsNothing, reason: 'it is being done');
    await tester.tap(find.text('やめる'));
    await settle(tester);
    expect(find.text('充電台に戻る'), findsOneWidget);
    expect(spy.of('setInitialPose'), hasLength(before));

    // Again, this time confirming the position that is shown.
    await tester.tap(find.text('現在地を合わせ直す'));
    await settle(tester);
    await tester.tap(find.text('ここに合わせる'));
    await settle(tester);
    final pose = spy.of('setInitialPose').last.args[0]! as pb.Pose2D;
    expect(pose.x, closeTo(_charger.x, 0.02));
    expect(pose.y, closeTo(_charger.y, 0.02));
    await pumpUntilFound(tester, find.text('充電台に戻る'));
    await closeApp(tester);
  });

  testWidgets('on a phone "現在地を合わせ直す" and "部屋を編集" are in the menu of the title bar', (tester) async {
    await readyToGo(tester, size: phone);
    expect(find.text('現在地を合わせ直す'), findsNothing);

    await tester.tap(find.byTooltip('その他'));
    await settle(tester);
    await tester.tap(find.text('現在地を合わせ直す'));
    await settle(tester);
    expect(find.text('現在地を合わせる'), findsOneWidget);
    await tester.tap(find.text('やめる'));
    await settle(tester);

    await tester.tap(find.byTooltip('その他'));
    await settle(tester);
    await tester.tap(find.text('部屋を編集'));
    await settle(tester, const Duration(seconds: 1));
    expect(find.text('部屋を編集: ${FakeRobotApi.demoMapName}'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a position inside furniture is refused with the server\'s sentence', (tester) async {
    final spy = await enterNavigation(tester);

    // The middle of the sofa.
    await tester.tapAt(mapToGlobal(tester, const MapPoint(0.3, 2.05)));
    await tester.pump();
    await tester.tap(find.text('ここに合わせる'));
    await settle(tester);

    expect(spy.of('setInitialPose'), hasLength(1));
    expect(find.textContaining('壁や家具の中です'), findsOneWidget);
    expect(find.text('現在地を合わせる'), findsOneWidget, reason: 'still asking');
    expect(find.text('現在地を確認しています…'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('"終了" asks, then leaves navigation mode', (tester) async {
    final spy = await readyToGo(tester);
    final fake = spy.inner as FakeRobotApi;

    await tester.tap(find.text('終了'));
    await settle(tester);
    expect(find.text('移動モードを終了しますか?'), findsOneWidget);
    await tester.tap(inDialog('やめる'));
    await settle(tester);
    expect(spy.of('goIdle'), isEmpty);

    await tester.tap(find.text('終了'));
    await settle(tester);
    await tester.tap(inDialog('終了する'));
    await settle(tester, const Duration(seconds: 1));
    expect(spy.of('goIdle'), hasLength(1));
    expect(fake.mode, pb.Mode.MODE_IDLE);
    expect(find.text('brickpi_navigation2'), findsOneWidget, reason: 'back on the home screen');
    await closeApp(tester);
  });

  testWidgets('the screen follows the server: opened while a move is under way', (tester) async {
    final fake = newFake();
    await pumpApp(tester, fake);
    // Another device has done all of this already.
    fake.startNavigation(FakeRobotApi.demoMapName).ignore();
    await settle(tester, const Duration(seconds: 1));
    fake.setInitialPose(pb.Pose2D(x: _charger.x, y: _charger.y, yaw: math.pi)).ignore();
    await settle(tester, const Duration(seconds: 2));
    fake.returnToCharger().ignore();
    fake.goToPose(pb.Pose2D(x: _bed.x - 0.9, y: _bed.y, yaw: 0)).ignore();
    await settle(tester, const Duration(seconds: 1));

    await openRoute(tester, Routes.navigate);
    await settle(tester, const Duration(milliseconds: 500));
    expect(find.text('どの地図で移動しますか?'), findsNothing);
    expect(find.text('地図上の点へ移動'), findsOneWidget);
    expect(find.text('中止'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('from the home screen: "充電台に戻る" says why it cannot be used, then works', (tester) async {
    final spy = SpyApi(newFake());
    final fake = spy.inner as FakeRobotApi;
    await pumpApp(tester, spy);

    expect(find.text('「移動する」で地図を選ぶと使えます'), findsOneWidget);
    await tester.tap(find.text('充電台に戻る'));
    await settle(tester);
    expect(spy.of('returnToCharger'), isEmpty);

    fake.startNavigation(FakeRobotApi.demoMapName).ignore();
    await settle(tester, const Duration(seconds: 1));
    expect(find.text('現在地がまだ合っていません。「移動する」で合わせてください'), findsOneWidget);

    fake.setInitialPose(pb.Pose2D(x: 0.5, y: 0, yaw: 0)).ignore();
    await settle(tester, const Duration(seconds: 2));
    expect(find.text('充電台まで自動で戻ります'), findsOneWidget);
    await tester.ensureVisible(find.text('充電台に戻る'));
    await tester.tap(find.text('充電台に戻る'));
    await settle(tester, const Duration(milliseconds: 600));

    expect(spy.of('returnToCharger'), hasLength(1));
    expect(find.text('充電台へ戻る'), findsOneWidget, reason: 'the navigation screen shows the move');
    expect(find.text('中止'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('with a silent lidar the server refuses and the app says why', (tester) async {
    final spy = await enterNavigation(tester, lidarSilent: true);
    final fake = spy.inner as FakeRobotApi;
    await settle(tester);

    expect(spy.of('startNavigation'), hasLength(1));
    expect(fake.mode, pb.Mode.MODE_IDLE);
    // In the warning strip and as the answer to the button.
    expect(find.text(FakeRobotApi.lidarWarning), findsNWidgets(2));
    expect(find.text('この地図で移動する'), findsOneWidget);
    await closeApp(tester);
  });
}
