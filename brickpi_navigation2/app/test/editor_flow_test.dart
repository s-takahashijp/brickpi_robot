import 'dart:math' as math;

import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/api/pb_ext.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/map/place_handles.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

const _map = FakeRobotApi.demoMapName;

// Places of the simulated home (see FakeRobotApi._addDemoContent).
const _charger = MapPoint(-1.15, -1.0);
const _door = MapPoint(1.9, -0.05);
const _bed = MapPoint(3.9, 1.5);
const _noGo = MapPoint(-1.15, 2.05);

/// A spot of the living room with nothing on it and nothing close by.
const _free = MapPoint(0.2, 0.0);

/// "部屋を編集": furniture, destinations, the charger, no-go areas and routes
/// of a saved map, against the simulated server. The robot is not needed.
void main() {
  setUpAll(loadAppFonts);

  Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
  Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  /// The name at the top of the panel of the selected place (next to the
  /// button that lets go of it).
  Finder selectedName(String name) => find.descendant(
    of: find.ancestor(of: find.byTooltip('選択をやめる'), matching: find.byType(Row)).first,
    matching: find.text(name),
  );

  Future<SpyApi> openEditor(WidgetTester tester, {Size size = desktop}) async {
    final spy = SpyApi(newFake());
    await pumpApp(tester, spy, route: Routes.editor, size: size);
    await pumpUntilFound(tester, find.text('置いてあるもの(10)'));
    return spy;
  }

  /// Waits for the answer of a call made by the test itself.
  Future<T> ask<T>(WidgetTester tester, Future<T> call) async {
    T? result;
    var done = false;
    call.then((v) {
      result = v;
      done = true;
    }).ignore();
    await settle(tester, const Duration(milliseconds: 200));
    expect(done, isTrue, reason: 'the server did not answer');
    return result as T;
  }

  /// What the server has stored now.
  Future<List<pb.Place>> stored(WidgetTester tester, SpyApi spy) async =>
      (await ask(tester, spy.inner.listPlaces(_map))).places;

  pb.Place lastSaved(SpyApi spy) => spy.of('savePlace').last.args[1]! as pb.Place;
  pb.Route lastSavedRoute(SpyApi spy) => spy.of('saveRoute').last.args[1]! as pb.Route;

  /// Drags a finger over the map from one map point to another, in steps.
  Future<void> dragOnMap(WidgetTester tester, Offset from, Offset to) async {
    final finger = await tester.startGesture(from);
    for (var i = 1; i <= 4; i++) {
      await finger.moveTo(Offset.lerp(from, to, i / 4)!);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await finger.up();
    await settle(tester);
  }

  for (final size in const [phone, desktop]) {
    testWidgets('a destination: put, rename, turn, move, delete (${size.width.toInt()} wide)', (tester) async {
      final spy = await openEditor(tester, size: size);
      expect(find.text('部屋を編集: $_map'), findsOneWidget);
      expect(spy.of('getMap').single.args, [_map]);
      expect(spy.of('listPlaces').single.args, [_map]);
      // The robot is left alone: no change of mode.
      expect(spy.namesWithoutDrive, isNot(contains('startNavigation')));
      expect((spy.inner as FakeRobotApi).mode, pb.Mode.MODE_IDLE);

      // Put: first the kind, then a tap on the map.
      await tester.tap(button('行き先'));
      await tester.pump();
      expect(find.text('「行き先」を置く場所を、地図の上で押してください'), findsOneWidget);
      expect(spy.of('savePlace'), isEmpty);
      await tester.tapAt(mapToGlobal(tester, _free));
      await settle(tester);
      final created = spy.of('savePlace').single;
      expect(created.args[0], _map);
      var sent = created.args[1]! as pb.Place;
      expect(sent.id, isEmpty, reason: 'the server gives the id');
      expect(sent.kind, pb.PlaceKind.PLACE_WAYPOINT);
      expect(sent.name, '行き先');
      expect(sent.pose.x, closeTo(_free.x, 0.01));
      expect(sent.pose.y, closeTo(_free.y, 0.01));
      expect(sent.pose.yaw, closeTo(math.pi / 2, 1e-9), reason: 'facing up on the screen');
      expect(find.textContaining('を置く場所を'), findsNothing);

      // It is selected right away: its name and what can be done with it.
      expect(button('名前を変える'), findsOneWidget);
      expect(button('90°回す'), findsOneWidget);
      expect(button('削除'), findsOneWidget);
      var places = await stored(tester, spy);
      expect(places, hasLength(11));
      final id = places.last.id;
      expect(id, isNotEmpty);

      // Rename.
      await tester.tap(button('名前を変える'));
      await settle(tester);
      expect(inDialog('名前を変える'), findsOneWidget);
      await tester.enterText(find.byType(TextField), ' 玄関 ');
      await tester.tap(inDialog('変更する'));
      await settle(tester);
      sent = lastSaved(spy);
      expect(sent.id, id);
      expect(sent.name, '玄関');
      expect(selectedName('玄関'), findsOneWidget);

      // A quarter turn with the button.
      await tester.tap(button('90°回す'));
      await settle(tester);
      sent = lastSaved(spy);
      expect(normalizeAngle(sent.pose.yaw - math.pi).abs(), lessThan(1e-9));
      expect(sent.pose.x, closeTo(_free.x, 0.01));

      // Move it with a finger: stored once, when the finger lifts.
      const target = MapPoint(1.0, -0.6);
      var before = spy.of('savePlace').length;
      await dragOnMap(tester, mapToGlobal(tester, _free), mapToGlobal(tester, target));
      expect(spy.of('savePlace').length, before + 1);
      sent = lastSaved(spy);
      expect(sent.pose.x, closeTo(target.x, 0.01));
      expect(sent.pose.y, closeTo(target.y, 0.01));
      expect(normalizeAngle(sent.pose.yaw - math.pi).abs(), lessThan(1e-9), reason: 'moving does not turn');

      // Turn it with the knob at the tip of its arrow (it points left now).
      // The finger ends 3 degrees beside "straight down": it snaps.
      final at = mapToGlobal(tester, target);
      const reach = PlaceHandles.spotKnobDistance;
      before = spy.of('savePlace').length;
      await dragOnMap(
        tester,
        at + const Offset(-reach, 0),
        at + Offset(reach * math.sin(3 * math.pi / 180), reach * math.cos(3 * math.pi / 180)),
      );
      expect(spy.of('savePlace').length, before + 1);
      sent = lastSaved(spy);
      expect(sent.pose.yaw, closeTo(-math.pi / 2, 1e-9), reason: 'facing down on the screen');
      expect(sent.pose.x, closeTo(target.x, 0.01), reason: 'turning does not move');
      expect(sent.pose.y, closeTo(target.y, 0.01));

      // The server has what was sent last.
      places = await stored(tester, spy);
      final onServer = places.firstWhere((p) => p.id == id);
      expect(onServer.name, '玄関');
      expect(onServer.pose.x, closeTo(target.x, 0.01));
      expect(onServer.pose.yaw, closeTo(-math.pi / 2, 1e-9));

      // Delete: asks first.
      await tester.tap(button('削除'));
      await settle(tester);
      expect(find.text('「玄関」を削除しますか?'), findsOneWidget);
      expect(spy.of('deletePlace'), isEmpty);
      await tester.tap(inDialog('削除する'));
      await settle(tester);
      expect(spy.of('deletePlace').single.args, [_map, id]);
      expect(find.text('置いてあるもの(10)'), findsOneWidget);
      expect(await stored(tester, spy), hasLength(10));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  }

  testWidgets('furniture: put, resize, choose where the robot stops', (tester) async {
    final spy = await openEditor(tester);

    await tester.tap(button('家具'));
    await settle(tester);
    expect(find.text('どの家具を置きますか?'), findsOneWidget);
    await tester.tap(inDialog('棚'));
    await settle(tester);
    expect(find.text('「棚」を置く場所を、地図の上で押してください'), findsOneWidget);
    await tester.tapAt(mapToGlobal(tester, _free + const MapPoint(0, 0.2)));
    await settle(tester);

    var sent = lastSaved(spy);
    expect(sent.kind, pb.PlaceKind.PLACE_FURNITURE);
    expect(sent.name, '棚');
    expect(sent.icon, 'shelf');
    expect(sent.sizeX, 0.4); // depth
    expect(sent.sizeY, 0.9); // width
    expect(sent.pose.yaw, closeTo(-math.pi / 2, 1e-9), reason: 'the front looks down the screen');
    expect(sent.hasApproach, isFalse);
    expect(find.textContaining('幅 90 cm × 奥行き 40 cm'), findsOneWidget);
    expect(find.textContaining('標準(正面の少し手前)です'), findsOneWidget);

    // It now covers x -0.25..0.65 and y 0.0..0.4. Its front-left corner
    // (seen from the furniture, which looks down the screen) is the lower
    // right one. Pull it out by 40 cm each way: the opposite corner stays.
    var before = spy.of('savePlace').length;
    await dragOnMap(
      tester,
      mapToGlobal(tester, const MapPoint(0.65, 0.0)),
      mapToGlobal(tester, const MapPoint(1.05, -0.4)),
    );
    expect(spy.of('savePlace').length, before + 1);
    sent = lastSaved(spy);
    expect(sent.sizeX, closeTo(0.8, 0.01));
    expect(sent.sizeY, closeTo(1.3, 0.01));
    expect(sent.pose.x, closeTo(0.4, 0.01));
    expect(sent.pose.y, closeTo(0.0, 0.01));
    expect(sent.pose.yaw, closeTo(-math.pi / 2, 1e-9));
    expect(find.textContaining('幅 130 cm × 奥行き 80 cm'), findsOneWidget);

    // Where the robot stops: by default a little in front of the front edge.
    final services = servicesOf(tester);
    final shape = services.session.status.value.robot;
    final standard = defaultApproach(sent.mapPose, sent.sizeX, shape.originToFront + 0.12);
    expect(standard.x, closeTo(0.4, 0.01));
    expect(standard.y, lessThan(-0.4), reason: 'in front of the front edge');

    // Drag the green robot somewhere else: it keeps facing the furniture.
    const chosen = MapPoint(-0.4, -0.5);
    before = spy.of('savePlace').length;
    await dragOnMap(tester, mapToGlobal(tester, standard.position), mapToGlobal(tester, chosen));
    expect(spy.of('savePlace').length, before + 1);
    sent = lastSaved(spy);
    expect(sent.hasApproach, isTrue);
    expect(sent.approachPose.x, closeTo(chosen.x, 0.01));
    expect(sent.approachPose.y, closeTo(chosen.y, 0.01));
    final towards = (MapPoint(sent.pose.x, sent.pose.y) - chosen).direction;
    expect(normalizeAngle(sent.approachPose.yaw - towards).abs(), lessThan(0.02));
    expect(sent.pose.x, closeTo(0.4, 0.01), reason: 'the furniture itself stays');
    expect(find.textContaining('自分で決めた位置です'), findsOneWidget);

    // Moving the furniture takes the chosen spot along.
    before = spy.of('savePlace').length;
    await dragOnMap(
      tester,
      mapToGlobal(tester, const MapPoint(0.4, 0.0)),
      mapToGlobal(tester, const MapPoint(0.4, 0.5)),
    );
    sent = lastSaved(spy);
    expect(sent.pose.y, closeTo(0.5, 0.01));
    expect(sent.approachPose.x, closeTo(chosen.x, 0.01));
    expect(sent.approachPose.y, closeTo(chosen.y + 0.5, 0.01));

    // Back to the standard spot.
    await tester.tap(button('標準の位置に戻す'));
    await settle(tester);
    sent = lastSaved(spy);
    expect(sent.hasApproach, isFalse);
    expect(find.textContaining('標準(正面の少し手前)です'), findsOneWidget);
    expect(button('標準の位置に戻す'), findsNothing);

    // Another kind of furniture: only the picture changes.
    await tester.tap(find.widgetWithText(ChoiceChip, 'テーブル'));
    await settle(tester);
    sent = lastSaved(spy);
    expect(sent.icon, 'table');
    expect(sent.sizeY, closeTo(1.3, 0.01));
    expect(sent.name, '棚');

    // The server has all of it.
    final onServer = (await stored(tester, spy)).firstWhere((p) => p.id == sent.id);
    expect(onServer.icon, 'table');
    expect(onServer.sizeX, closeTo(0.8, 0.01));
    expect(onServer.hasApproach, isFalse);

    // Leaving the selection shows the list again, with one more.
    await tester.tap(find.byTooltip('選択をやめる'));
    await settle(tester);
    expect(find.text('置いてあるもの(11)'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a rectangle is turned with the knob behind its back', (tester) async {
    final spy = await openEditor(tester);
    // The desk of the demo home looks up the screen (+90 degrees), so its
    // back edge is the lower one and the knob is below it.
    await tester.tapAt(mapToGlobal(tester, const MapPoint(3.6, -1.2)));
    await settle(tester);
    expect(selectedName('机'), findsOneWidget);
    final desk = servicesOfEditor(tester).firstWhere((p) => p.name == '机');
    expect(desk.pose.yaw, closeTo(math.pi / 2, 1e-9));

    final state = tester.state<MapViewState>(find.byType(MapView));
    final origin = tester.getTopLeft(find.byType(MapView));
    final handles = PlaceHandles(desk, state.transform, approachClearance: 0.27);
    final centre = origin + state.transform.toScreen(desk.pose.point);
    final knob = origin + handles.knob;
    expect(knob.dy, greaterThan(centre.dy), reason: 'the knob is behind the back edge');

    // Pull the knob round to the right of the desk: its back is then on the
    // right, so it looks left.
    final reach = (knob - centre).distance;
    await dragOnMap(tester, knob, centre + Offset(reach, 2));
    final sent = lastSaved(spy);
    expect(sent.name, '机');
    expect(normalizeAngle(sent.pose.yaw - math.pi).abs(), lessThan(1e-9), reason: 'snapped to "left"');
    expect(sent.pose.x, closeTo(3.6, 1e-9));
    expect(sent.sizeX, 0.5);
    expect(sent.sizeY, 1.2);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('one charger per map, and a no-go area', (tester) async {
    final spy = await openEditor(tester);

    // There is a charger already: it is shown instead of a second one.
    await tester.tap(button('充電台'));
    await settle(tester);
    expect(find.textContaining('充電台はすでに置いてあります'), findsOneWidget);
    expect(find.textContaining('を置く場所を'), findsNothing);
    expect(button('名前を変える'), findsOneWidget, reason: 'the existing charger is selected');
    expect(find.textContaining('充電中のロボットの向き'), findsOneWidget);
    expect(spy.of('savePlace'), isEmpty);
    await tester.tap(find.byTooltip('選択をやめる'));
    await settle(tester);

    // Changing one's mind after choosing the kind.
    await tester.tap(button('立入禁止'));
    await tester.pump();
    expect(find.text('「立入禁止の場所」を置く場所を、地図の上で押してください'), findsOneWidget);
    await tester.tap(find.text('やめる'));
    await tester.pump();
    expect(find.textContaining('を置く場所を'), findsNothing);
    await tester.tapAt(mapToGlobal(tester, _free));
    await settle(tester);
    expect(spy.of('savePlace'), isEmpty, reason: 'a tap on the empty floor puts nothing');

    await tester.tap(button('立入禁止'));
    await tester.pump();
    await tester.tapAt(mapToGlobal(tester, _free));
    await settle(tester);
    final sent = lastSaved(spy);
    expect(sent.kind, pb.PlaceKind.PLACE_NO_GO);
    expect(sent.name, '立入禁止');
    expect(sent.sizeX, 0.6);
    expect(sent.sizeY, 0.6);
    expect(find.textContaining('ロボットはこの中に入りません'), findsOneWidget);
    // No stopping spot for a place the robot must not enter.
    expect(find.text('ロボットが止まる位置'), findsNothing);
    expect(find.text('家具の種類'), findsNothing);

    // A second one gets a name of its own.
    await tester.tap(find.byTooltip('選択をやめる'));
    await settle(tester);
    await tester.tap(button('立入禁止'));
    await tester.pump();
    await tester.tapAt(mapToGlobal(tester, const MapPoint(3.0, 0.0)));
    await settle(tester);
    expect(lastSaved(spy).name, '立入禁止 2');

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('tapping selects, the list selects, tapping the floor lets go', (tester) async {
    await openEditor(tester);

    await tester.tapAt(mapToGlobal(tester, _door));
    await settle(tester);
    expect(selectedName('ドアの前'), findsOneWidget);
    expect(find.textContaining('着いたときのロボットの向き'), findsOneWidget);

    await tester.tapAt(mapToGlobal(tester, _bed));
    await settle(tester);
    expect(selectedName('ベッド'), findsOneWidget);
    expect(find.textContaining('太い線の側が正面です'), findsOneWidget);

    await tester.tapAt(mapToGlobal(tester, _free));
    await settle(tester);
    expect(find.text('置いてあるもの(10)'), findsOneWidget);

    // From the list.
    await tester.tap(find.text('ソファ'));
    await settle(tester);
    expect(selectedName('ソファ'), findsOneWidget);
    expect(find.textContaining('幅 180 cm × 奥行き 80 cm'), findsOneWidget);
    expect(button('削除'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a change the server refuses is said and taken back', (tester) async {
    final spy = await openEditor(tester);
    final door = servicesOfEditor(tester).firstWhere((p) => p.name == 'ドアの前');

    await tester.tapAt(mapToGlobal(tester, _door));
    await settle(tester);
    expect(button('90°回す'), findsOneWidget);

    // Meanwhile somebody else deletes the place.
    expect((await ask(tester, spy.inner.deletePlace(_map, door.id))).ok, isTrue);

    await tester.tap(button('90°回す'));
    await settle(tester);
    // The server's own sentence is shown, and the app shows what the server
    // really has.
    expect(find.text('この場所はすでに削除されています'), findsOneWidget);
    expect(find.text('置いてあるもの(9)'), findsOneWidget);
    expect(find.text('ドアの前'), findsNothing);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  for (final size in const [phone, desktop]) {
    testWidgets('a route: create, add stops in order, reorder, wait, rename, delete (${size.width.toInt()} wide)', (
      tester,
    ) async {
      final spy = await openEditor(tester, size: size);
      final places = servicesOfEditor(tester);
      String idOf(String name) => places.firstWhere((p) => p.name == name).id;

      await tester.tap(find.text('ルート'));
      await settle(tester);
      expect(find.text('ルート(1)'), findsOneWidget);
      expect(find.text('見回り'), findsOneWidget);
      expect(find.text('4か所'), findsOneWidget);

      // Create: a name is offered.
      await tester.tap(button('新しいルートを作る'));
      await settle(tester);
      expect(inDialog('新しいルート'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'ルート');
      await tester.enterText(find.byType(TextField), '朝のコース');
      await tester.tap(inDialog('作る'));
      await settle(tester);
      expect(find.text('朝のコース'), findsOneWidget);
      expect(find.text('行き先を1つ入れると保存されます'), findsOneWidget);
      expect(find.text('地図の家具や行き先を押すと、その順番でルートに入ります'), findsOneWidget);
      expect(spy.of('saveRoute'), isEmpty, reason: 'stored with its first stop');

      // Stops: tap places on the map in the order of the tour.
      for (final p in const [_door, _bed, _charger]) {
        await tester.tapAt(mapToGlobal(tester, p));
        await settle(tester);
      }
      final saves = spy.of('saveRoute');
      expect(saves, hasLength(3));
      expect(saves.first.args[0], _map);
      expect((saves.first.args[1]! as pb.Route).id, isEmpty);
      expect((saves[1].args[1]! as pb.Route).id, isNotEmpty, reason: 'the id the server gave is used from then on');
      var route = lastSavedRoute(spy);
      expect(route.name, '朝のコース');
      expect(route.stops.map((s) => s.placeId), [idOf('ドアの前'), idOf('ベッド'), idOf('充電台')]);
      expect(route.stops.every((s) => s.wait == 0), isTrue);
      expect(find.text('行き先を1つ入れると保存されます'), findsNothing);
      expect(find.text('待たずに次へ'), findsNWidgets(3));

      // A no-go area and the empty floor are not stops.
      await tester.tapAt(mapToGlobal(tester, _noGo));
      await settle(tester);
      await tester.tapAt(mapToGlobal(tester, _free));
      await settle(tester);
      expect(spy.of('saveRoute'), hasLength(3));

      // Reorder: the first stop one step back.
      await tester.tap(find.byTooltip('順番を後ろへ').first);
      await settle(tester);
      route = lastSavedRoute(spy);
      expect(route.stops.map((s) => s.placeId), [idOf('ベッド'), idOf('ドアの前'), idOf('充電台')]);
      // ... and the last one a step forward.
      await tester.tap(find.byTooltip('順番を前へ').last);
      await settle(tester);
      route = lastSavedRoute(spy);
      expect(route.stops.map((s) => s.placeId), [idOf('ベッド'), idOf('充電台'), idOf('ドアの前')]);
      // The ends cannot go further.
      final forward = find.widgetWithIcon(IconButton, Icons.arrow_upward);
      final back = find.widgetWithIcon(IconButton, Icons.arrow_downward);
      expect(forward, findsNWidgets(3));
      expect(tester.widget<IconButton>(forward.first).onPressed, isNull);
      expect(tester.widget<IconButton>(forward.last).onPressed, isNotNull);
      expect(tester.widget<IconButton>(back.last).onPressed, isNull);
      expect(tester.widget<IconButton>(back.first).onPressed, isNotNull);

      // Wait at the first stop.
      await tester.tap(find.byTooltip('待ち時間・ルートから外す').first);
      await settle(tester);
      await tester.tap(find.text('着いたら5秒待つ').last);
      await settle(tester, const Duration(milliseconds: 600)); // the menu takes a moment to go away
      route = lastSavedRoute(spy);
      expect(route.stops.map((s) => s.wait), [5, 0, 0]);
      expect(find.text('着いたら5秒待つ'), findsOneWidget);

      // Take the last stop out.
      await tester.tap(find.byTooltip('待ち時間・ルートから外す').last);
      await settle(tester);
      await tester.tap(find.text('ルートから外す'));
      await settle(tester, const Duration(milliseconds: 600));
      route = lastSavedRoute(spy);
      expect(route.stops.map((s) => s.placeId), [idOf('ベッド'), idOf('充電台')]);

      // Rename.
      await tester.tap(find.byTooltip('名前を変える'));
      await settle(tester);
      expect(inDialog('ルートの名前を変える'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '夜のコース');
      await tester.tap(inDialog('変更する'));
      await settle(tester);
      route = lastSavedRoute(spy);
      expect(route.name, '夜のコース');
      expect(route.stops, hasLength(2));

      // The server has it as sent last.
      final onServer = (await ask(tester, spy.inner.listRoutes(_map))).routes;
      expect(onServer.map((r) => r.name), ['見回り', '夜のコース']);
      expect(onServer.last.stops.map((s) => s.placeId), [idOf('ベッド'), idOf('充電台')]);
      expect(onServer.last.stops.first.wait, 5);

      // Back to the list, open it again, delete it.
      await tester.tap(find.byTooltip('ルートの一覧へ'));
      await settle(tester);
      expect(find.text('ルート(2)'), findsOneWidget);
      expect(find.text('2か所'), findsOneWidget);
      await tester.tap(find.text('夜のコース'));
      await settle(tester);
      await tester.tap(find.byTooltip('このルートを削除'));
      await settle(tester);
      expect(find.text('ルート「夜のコース」を削除しますか?'), findsOneWidget);
      expect(spy.of('deleteRoute'), isEmpty);
      await tester.tap(inDialog('削除する'));
      await settle(tester);
      expect(spy.of('deleteRoute').single.args, [_map, route.id]);
      expect(find.text('ルート(1)'), findsOneWidget);
      expect(find.text('夜のコース'), findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  }

  testWidgets('a new route that gets no stop is not stored', (tester) async {
    final spy = await openEditor(tester);
    await tester.tap(find.text('ルート'));
    await settle(tester);
    await tester.tap(button('新しいルートを作る'));
    await settle(tester);
    await tester.tap(inDialog('作る'));
    await settle(tester);
    expect(find.text('行き先を1つ入れると保存されます'), findsOneWidget);
    await tester.tap(find.byTooltip('ルートの一覧へ'));
    await settle(tester);
    expect(find.text('ルート(1)'), findsOneWidget);
    expect(spy.of('saveRoute'), isEmpty);
    expect(spy.of('deleteRoute'), isEmpty);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('deleting a place takes it out of the routes', (tester) async {
    final spy = await openEditor(tester);
    // The demo route 見回り goes sofa, door, bed, charger.
    await tester.tapAt(mapToGlobal(tester, _door));
    await settle(tester);
    await tester.tap(button('削除'));
    await settle(tester);
    expect(find.text('ルートに入っている場合は、ルートからも外れます。'), findsOneWidget);
    await tester.tap(inDialog('削除する'));
    await settle(tester);
    expect(spy.of('deletePlace'), hasLength(1));

    await tester.tap(find.text('ルート'));
    await settle(tester);
    expect(find.text('3か所'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('with several maps the app asks which one', (tester) async {
    final fake = newFake();
    // A second map, made from a recording.
    fake.startMapping(recording: 'リビング一周').ignore();
    await tester.pump(const Duration(seconds: 1));
    fake.finishMapping('2階').ignore();
    await tester.pump(const Duration(seconds: 1));

    final spy = SpyApi(fake);
    await pumpApp(tester, spy, route: Routes.editor, size: phone);
    await pumpUntilFound(tester, find.text('どの地図を編集しますか?'));
    expect(find.text(_map), findsOneWidget);
    expect(find.text('2階'), findsOneWidget);
    expect(spy.of('getMap'), isEmpty);

    await tester.tap(find.text('2階'));
    await pumpUntilFound(tester, find.text('置いてあるもの(0)'));
    expect(find.text('部屋を編集: 2階'), findsOneWidget);
    expect(spy.of('getMap').single.args, ['2階']);
    expect(find.textContaining('まだ何もありません'), findsOneWidget);

    // The first charger of this map can simply be put.
    await tester.tap(button('充電台'));
    await tester.pump();
    expect(find.text('「充電台」を置く場所を、地図の上で押してください'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(MapView)));
    await settle(tester);
    final sent = lastSaved(spy);
    expect(spy.of('savePlace').single.args[0], '2階');
    expect(sent.kind, pb.PlaceKind.PLACE_CHARGER);
    expect(sent.name, '充電台');

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('without any map the way to make one is offered', (tester) async {
    final fake = FakeRobotApi(switchTime: const Duration(milliseconds: 400), withDemoContent: false);
    await pumpApp(tester, fake, route: Routes.editor, size: phone);
    await pumpUntilFound(tester, find.text('まだ地図がありません'));
    await tester.tap(button('地図を作る'));
    await settle(tester);
    expect(find.text('ロボットを動かして作る'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a map that cannot be loaded says so and can be tried again', (tester) async {
    final fake = newFake();
    await pumpApp(tester, fake, route: Routes.editorFor('ない地図'), size: phone);
    await pumpUntilFound(tester, find.textContaining('読み込めませんでした'));
    expect(find.textContaining('地図「ない地図」'), findsWidgets);
    expect(button('もう一度読み込む'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });
}

/// The places the editor on screen is working with.
List<pb.Place> servicesOfEditor(WidgetTester tester) => tester.widget<MapView>(find.byType(MapView)).places;
