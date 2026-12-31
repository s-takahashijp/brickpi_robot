import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/grey_png.dart';
import 'package:brickpi_nav_app/src/map/map_raster.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

const _map = FakeRobotApi.demoMapName;

/// A spot of the living room with nothing on it and nothing close by.
const _free = MapPoint(0.2, 0.0);

/// "地図の掃除": rubbing out specks and drawing walls on the picture of a
/// saved map, against the simulated server.
void main() {
  setUpAll(loadAppFonts);

  // The middles of two cells of the living-room floor (a tap with the
  // thinnest pen marks exactly the cell under it).
  const speckA = MapPoint(0.225, 0.025);
  const speckB = MapPoint(0.625, 0.325);

  Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
  Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));
  Finder dialogButton(String label) => find.descendant(of: find.byType(AlertDialog), matching: button(label));

  /// A choice of the tool panel: the tappable area around its label.
  Finder choice(String label) => find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;

  bool enabled(WidgetTester tester, Finder buttonFinder) =>
      tester.widget<ButtonStyleButton>(buttonFinder).onPressed != null;
  bool choiceEnabled(WidgetTester tester, String label) => tester.widget<InkWell>(choice(label)).onTap != null;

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

  /// The cells of the map as the server has them now.
  Future<Uint8List> serverPixels(WidgetTester tester, FakeRobotApi fake) async {
    final image = await ask(tester, fake.getMap(_map));
    return decodeGreyPng(Uint8List.fromList(image.png))!.pixels;
  }

  Future<pb.MapInfo> serverInfo(WidgetTester tester, FakeRobotApi fake) async =>
      (await ask(tester, fake.listMaps())).firstWhere((m) => m.name == _map);

  int indexOf(FakeRobotApi fake, MapPoint p) {
    final g = fake.world.geometry;
    final cell = g.cellAt(p)!;
    return cell.row * g.width + cell.col;
  }

  /// The cells of the last picture the app sent to be saved.
  List<int> lastSaved(SpyApi spy) => spy.of('saveMapImage').last.args[3]! as List<int>;

  Future<(SpyApi, FakeRobotApi)> openCleanup(WidgetTester tester, {Size size = phone}) async {
    final fake = newFake();
    final spy = SpyApi(fake);
    await pumpApp(tester, spy, route: Routes.cleanupFor(_map), size: size);
    await pumpUntilFound(tester, find.text('消しゴム'));
    await settle(tester);
    return (spy, fake);
  }

  /// One finger down at the map point [from], moved by [by] screen pixels in
  /// small steps, and up again.
  Future<void> stroke(WidgetTester tester, MapPoint from, Offset by) async {
    final finger = await tester.startGesture(mapToGlobal(tester, from));
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 1; i <= 8; i++) {
      await finger.moveBy(by / 8);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await finger.up();
    await settle(tester);
  }

  /// Takes away the messages on screen (they lie over the top bar for a few
  /// seconds).
  Future<void> clearMessages(WidgetTester tester) async {
    final messenger = servicesOf(tester).messenger;
    for (final m in messenger.messages) {
      messenger.dismiss(m.id);
    }
    await tester.pump();
  }

  /// The back button of the top bar.
  Future<void> goBack(WidgetTester tester) async {
    await clearMessages(tester);
    await tester.tap(find.byTooltip('戻る'));
    await settle(tester, const Duration(milliseconds: 500));
  }

  Future<void> save(WidgetTester tester) async {
    await clearMessages(tester);
    await tester.tap(button('保存'));
    await settle(tester, const Duration(milliseconds: 500));
  }

  testWidgets('from the list of maps: draw, erase, undo, save, and back to the original', (tester) async {
    final fake = newFake();
    final spy = SpyApi(fake);
    await pumpApp(tester, spy, route: Routes.maps, size: phone);
    await pumpUntilFound(tester, find.text(_map));
    expect(find.textContaining('掃除済み'), findsNothing);

    final original = await serverPixels(tester, fake);
    final spot = indexOf(fake, _free);
    expect(original[spot], kGreyFree);

    await tester.ensureVisible(button('地図の掃除'));
    await tester.tap(button('地図の掃除'));
    await pumpUntilFound(tester, find.text('消しゴム'));
    await settle(tester);

    // The screen: the map, its name, the tools; nothing to save yet.
    expect(find.text('地図の掃除'), findsOneWidget);
    expect(find.text(_map), findsOneWidget);
    expect(find.byType(MapView), findsOneWidget);
    for (final label in ['地図を動かす', '消しゴム', '壁を描く', '未確認に戻す', '小', '中', '大', '元に戻す', 'やり直す']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(button('小さなゴミを自動で消す'), findsOneWidget);
    expect(enabled(tester, button('保存')), isFalse);
    expect(choiceEnabled(tester, '元に戻す'), isFalse);
    expect(choiceEnabled(tester, 'やり直す'), isFalse);
    expect(find.textContaining('なぞった所が床'), findsOneWidget, reason: 'the eraser is the tool at the start');

    // A wall where there is none.
    await tester.tap(choice('壁を描く'));
    await settle(tester);
    expect(find.textContaining('なぞった所が壁'), findsOneWidget);
    await stroke(tester, _free, const Offset(60, 0));
    expect(enabled(tester, button('保存')), isTrue);
    expect(choiceEnabled(tester, '元に戻す'), isTrue);
    expect(spy.of('saveMapImage'), isEmpty, reason: 'nothing is sent before "保存"');

    await save(tester);
    expect(find.text('地図を保存しました'), findsOneWidget);
    expect(spy.of('saveMapImage').length, 1);
    final call = spy.of('saveMapImage').single;
    expect(call.args.sublist(0, 3), [_map, fake.world.geometry.width, fake.world.geometry.height]);
    expect(lastSaved(spy).toSet().difference({kGreyWall, kGreyFree, kGreyUnknown}), isEmpty);
    expect(lastSaved(spy)[spot], kGreyWall);
    // A line of 60 screen pixels, without gaps: every cell from the start on.
    final cells = (60 / tester.state<MapViewState>(find.byType(MapView)).transform.scale / 0.05).floor();
    expect(cells, greaterThanOrEqualTo(3));
    for (var i = 0; i < cells; i++) {
      expect(lastSaved(spy)[spot + i], kGreyWall, reason: 'cell $i of the line');
    }
    expect((await serverPixels(tester, fake))[spot], kGreyWall);
    expect((await serverInfo(tester, fake)).edited, isTrue);
    expect(enabled(tester, button('保存')), isFalse, reason: 'saved');

    // Rub it out again; undo and redo.
    await tester.tap(choice('消しゴム'));
    await tester.tap(choice('大'));
    await settle(tester);
    await stroke(tester, _free, const Offset(70, 0));
    expect(enabled(tester, button('保存')), isTrue);
    await tester.tap(choice('元に戻す'));
    await settle(tester);
    expect(enabled(tester, button('保存')), isFalse, reason: 'back at what was saved');
    expect(choiceEnabled(tester, 'やり直す'), isTrue);
    await tester.tap(choice('やり直す'));
    await settle(tester);
    await save(tester);
    expect(spy.of('saveMapImage').length, 2);
    expect(lastSaved(spy), original, reason: 'the wall is gone again');
    expect((await serverInfo(tester, fake)).edited, isTrue, reason: 'the original is still kept');

    // Back to the picture as it was mapped.
    await stroke(tester, _free, const Offset(0, 50)); // unsaved, to be dropped too
    await tester.tap(choice('壁を描く'));
    await stroke(tester, _free, const Offset(50, 0));
    await clearMessages(tester);
    await tester.tap(find.byTooltip('その他'));
    await settle(tester);
    await tester.tap(find.text('作った時の状態に戻す'));
    await settle(tester);
    expect(inDialog('作った時の状態に戻しますか?'), findsOneWidget);
    await tester.tap(dialogButton('やめる'));
    await settle(tester);
    expect(spy.of('restoreMap'), isEmpty);

    await clearMessages(tester);
    await tester.tap(find.byTooltip('その他'));
    await settle(tester);
    await tester.tap(find.text('作った時の状態に戻す'));
    await settle(tester);
    await tester.tap(dialogButton('元の地図に戻す'));
    await settle(tester, const Duration(milliseconds: 600));
    expect(spy.of('restoreMap').single.args, [_map]);
    expect(find.text('作った時の状態に戻しました'), findsOneWidget);
    expect(await serverPixels(tester, fake), original);
    expect((await serverInfo(tester, fake)).edited, isFalse);
    expect(enabled(tester, button('保存')), isFalse);
    expect(choiceEnabled(tester, '元に戻す'), isFalse);

    // Nothing to restore any more: the entry says so and does nothing.
    await clearMessages(tester);
    await tester.tap(find.byTooltip('その他'));
    await settle(tester);
    expect(find.text('作った時の状態に戻す(まだ変更されていません)'), findsOneWidget);
    await tester.tap(find.text('作った時の状態に戻す(まだ変更されていません)'), warnIfMissed: false);
    await settle(tester);
    expect(spy.of('restoreMap').length, 1);
    await tester.tapAt(const Offset(5, 400)); // closes the menu
    await settle(tester);

    // Nothing unsaved: back to the list at once, which shows the map again.
    await goBack(tester);
    expect(find.text('地図の管理'), findsOneWidget);
    expect(find.textContaining('掃除済み'), findsNothing);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a map that was cleaned up says so in the list', (tester) async {
    final fake = newFake();
    await pumpApp(tester, fake, route: Routes.maps, size: phone);
    await pumpUntilFound(tester, find.text(_map));
    final g = fake.world.geometry;
    final pixels = await serverPixels(tester, fake);
    expect((await ask(tester, fake.saveMapImage(_map, g.width, g.height, pixels))).ok, isTrue);
    await tester.tap(find.byTooltip('一覧を更新'));
    await settle(tester, const Duration(milliseconds: 500));
    expect(find.textContaining('掃除済み'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('small specks are removed automatically, and can be brought back', (tester) async {
    final (spy, fake) = await openCleanup(tester, size: desktop);
    final original = await serverPixels(tester, fake);

    // The demo home is clean.
    await tester.tap(button('小さなゴミを自動で消す'));
    await settle(tester);
    expect(inDialog('消せる小さなゴミは見つかりませんでした。'), findsOneWidget);
    expect(enabled(tester, dialogButton('消す')), isFalse);
    await tester.tap(dialogButton('やめる'));
    await settle(tester);

    // Two specks: taps with the thinnest wall pen.
    await tester.tap(choice('壁を描く'));
    await tester.tap(choice('小'));
    await settle(tester);
    await tester.tapAt(mapToGlobal(tester, speckA));
    await settle(tester);
    await tester.tapAt(mapToGlobal(tester, speckB));
    await settle(tester);

    await tester.tap(button('小さなゴミを自動で消す'));
    await settle(tester);
    expect(find.textContaining('中:6 マス未満の点(2 か所)'), findsOneWidget);
    expect(find.textContaining('2 か所('), findsWidgets);
    await tester.tap(find.textContaining('強:12 マス未満'));
    await settle(tester);
    await tester.tap(dialogButton('消す'));
    await settle(tester);
    expect(find.textContaining('小さなゴミを 2 か所'), findsOneWidget);

    await save(tester);
    expect(lastSaved(spy), original, reason: 'both specks are gone');

    // One "undo" brings both back.
    await tester.tap(choice('元に戻す'));
    await settle(tester);
    await save(tester);
    expect(lastSaved(spy)[indexOf(fake, speckA)], kGreyWall);
    expect(lastSaved(spy)[indexOf(fake, speckB)], kGreyWall);
    expect(lastSaved(spy).where((v) => v == kGreyWall).length, original.where((v) => v == kGreyWall).length + 2);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('one finger draws, two fingers move the map; "地図を動かす" draws nothing', (tester) async {
    final (spy, _) = await openCleanup(tester);
    MapViewState view() => tester.state<MapViewState>(find.byType(MapView));

    // Two fingers with the eraser chosen (on a wall, so that it would show).
    await tester.tap(choice('壁を描く'));
    await settle(tester);
    final before = view().transform;
    final center = tester.getCenter(find.byType(MapView));
    final first = await tester.startGesture(center + const Offset(-30, 0), pointer: 1);
    await tester.pump(const Duration(milliseconds: 30));
    final second = await tester.startGesture(center + const Offset(30, 0), pointer: 2);
    await tester.pump(const Duration(milliseconds: 30));
    for (var i = 0; i < 6; i++) {
      await first.moveBy(const Offset(-10, 8));
      await second.moveBy(const Offset(10, 8));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await first.up();
    await second.up();
    await settle(tester);
    expect(view().transform.scale, greaterThan(before.scale * 1.3), reason: 'zoomed in');
    expect(enabled(tester, button('保存')), isFalse, reason: 'nothing was drawn');

    // A finger that had already begun to draw when the second one came down
    // at once: what it drew is taken back.
    final early = await tester.startGesture(center + const Offset(-60, 20), pointer: 3);
    await tester.pump(const Duration(milliseconds: 20));
    await early.moveBy(const Offset(25, 0));
    await early.moveBy(const Offset(25, 0));
    await tester.pump(const Duration(milliseconds: 20));
    final late = await tester.startGesture(center + const Offset(60, 20), pointer: 4);
    await tester.pump(const Duration(milliseconds: 20));
    await early.moveBy(const Offset(-10, 0));
    await late.moveBy(const Offset(10, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await early.up();
    await late.up();
    await settle(tester);
    expect(enabled(tester, button('保存')), isFalse, reason: 'the short stroke was taken back');
    expect(choiceEnabled(tester, '元に戻す'), isFalse);

    // The "move" tool: a drag moves the map and draws nothing.
    await tester.tap(choice('地図を動かす'));
    await settle(tester);
    expect(find.textContaining('指でなぞると地図が動きます'), findsOneWidget);
    expect(choiceEnabled(tester, '中'), isFalse, reason: 'no brush without a pen');
    final origin = view().transform.origin;
    await stroke(tester, _free, const Offset(60, 30));
    expect((view().transform.origin - origin).distance, greaterThan(20));
    expect(enabled(tester, button('保存')), isFalse);

    // One finger with a pen draws and leaves the map where it is.
    await tester.tap(choice('壁を描く'));
    await settle(tester);
    final fixed = view().transform;
    await stroke(tester, _free, const Offset(60, 0));
    expect(view().transform, fixed);
    expect(enabled(tester, button('保存')), isTrue);

    // The mouse: the left button draws, the wheel zooms.
    await tester.tap(choice('元に戻す'));
    await settle(tester);
    expect(enabled(tester, button('保存')), isFalse);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: mapToGlobal(tester, _free));
    await tester.pump();
    await mouse.down(mapToGlobal(tester, _free));
    await mouse.moveBy(const Offset(12, 0));
    await mouse.moveBy(const Offset(12, 0));
    await mouse.up();
    await settle(tester);
    expect(enabled(tester, button('保存')), isTrue);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(MapView)),
        scrollDelta: const Offset(0, -200),
        kind: PointerDeviceKind.mouse,
      ),
    );
    await settle(tester);
    expect(view().transform.scale, greaterThan(fixed.scale * 1.5));
    await mouse.removePointer();

    expect(spy.of('saveMapImage'), isEmpty);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    final fake = newFake();
    final spy = SpyApi(fake);
    await pumpApp(tester, spy, route: Routes.maps, size: phone);
    await pumpUntilFound(tester, find.text(_map));
    await tester.tap(button('地図の掃除'));
    await pumpUntilFound(tester, find.text('消しゴム'));
    await settle(tester);

    await tester.tap(choice('壁を描く'));
    await settle(tester);
    await stroke(tester, _free, const Offset(60, 0));

    await goBack(tester);
    expect(inDialog('保存せずに戻りますか?'), findsOneWidget);
    await tester.tap(dialogButton('掃除を続ける'));
    await settle(tester);
    expect(find.text('消しゴム'), findsOneWidget, reason: 'still on the clean-up screen');
    expect(enabled(tester, button('保存')), isTrue, reason: 'the changes are still there');

    await goBack(tester);
    await tester.tap(dialogButton('保存せずに戻る'));
    await settle(tester, const Duration(milliseconds: 500));
    expect(find.text('地図の管理'), findsOneWidget);
    expect(find.text('消しゴム'), findsNothing);
    expect(spy.of('saveMapImage'), isEmpty);
    expect((await serverInfo(tester, fake)).edited, isFalse);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('the map in use cannot be changed: the server\'s sentence is shown as it is', (tester) async {
    final (spy, fake) = await openCleanup(tester);
    final original = await serverPixels(tester, fake);
    expect((await ask(tester, fake.startNavigation(_map))).ok, isTrue);
    await settle(tester, const Duration(seconds: 2));
    expect(find.textContaining('この地図は移動に使用中です'), findsOneWidget);

    await tester.tap(choice('壁を描く'));
    await settle(tester);
    await stroke(tester, _free, const Offset(60, 0));
    await save(tester);
    expect(spy.of('saveMapImage').length, 1);
    expect(find.text(FakeRobotApi.mapInUseMessage), findsOneWidget);
    expect(enabled(tester, button('保存')), isTrue, reason: 'still not saved');
    expect(await serverPixels(tester, fake), original);
    expect((await serverInfo(tester, fake)).edited, isFalse);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('the simulated server refuses what the real one refuses', (tester) async {
    final fake = newFake();
    await pumpApp(tester, fake, route: Routes.maps, size: phone);
    final g = fake.world.geometry;
    final original = await serverPixels(tester, fake);

    // Never changed: nothing to bring back.
    var ack = await ask(tester, fake.restoreMap(_map));
    expect(ack.ok, isFalse);
    expect(ack.message, 'この地図は変更されていません。');

    // Another size, other grey values, another map.
    expect((await ask(tester, fake.saveMapImage(_map, g.width - 1, g.height, original))).ok, isFalse);
    expect((await ask(tester, fake.saveMapImage(_map, g.width, g.height, original.sublist(1)))).ok, isFalse);
    final grey = Uint8List.fromList(original)..[0] = 100;
    expect((await ask(tester, fake.saveMapImage(_map, g.width, g.height, grey))).ok, isFalse);
    expect((await ask(tester, fake.saveMapImage('ない地図', g.width, g.height, original))).ok, isFalse);
    expect((await ask(tester, fake.restoreMap('ない地図'))).ok, isFalse);
    expect((await serverInfo(tester, fake)).edited, isFalse);

    // Saved twice: the original stays the first picture.
    final once = Uint8List.fromList(original)..[0] = kGreyWall;
    final twice = Uint8List.fromList(once)..[1] = kGreyWall;
    expect((await ask(tester, fake.saveMapImage(_map, g.width, g.height, once))).ok, isTrue);
    expect((await ask(tester, fake.saveMapImage(_map, g.width, g.height, twice))).ok, isTrue);
    expect(await serverPixels(tester, fake), twice);
    expect((await serverInfo(tester, fake)).edited, isTrue);

    // In use for navigation: neither saving nor restoring.
    expect((await ask(tester, fake.startNavigation(_map))).ok, isTrue);
    await settle(tester, const Duration(seconds: 1));
    ack = await ask(tester, fake.saveMapImage(_map, g.width, g.height, original));
    expect(ack.ok, isFalse);
    expect(ack.message, '使用中の地図は変更できません。先に移動を終了してください。');
    ack = await ask(tester, fake.restoreMap(_map));
    expect(ack.ok, isFalse);
    expect(ack.message, '使用中の地図は変更できません。先に移動を終了してください。');

    expect((await ask(tester, fake.goIdle())).ok, isTrue);
    await settle(tester, const Duration(seconds: 1));
    expect((await ask(tester, fake.restoreMap(_map))).ok, isTrue);
    expect(await serverPixels(tester, fake), original);
    expect((await serverInfo(tester, fake)).edited, isFalse);
    expect((await ask(tester, fake.restoreMap(_map))).ok, isFalse);

    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('a map that does not exist: the reason, and a way back', (tester) async {
    await pumpApp(tester, newFake(), route: Routes.cleanupFor('ない地図'), size: phone);
    await pumpUntilFound(tester, find.textContaining('見つかりません'));
    expect(find.byType(MapView), findsNothing);
    expect(button('もう一度読み込む'), findsOneWidget);
    expect(button('保存'), findsNothing);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  group('layout', () {
    const sizes = <(Size, bool)>[
      (Size(360, 640), false),
      (Size(640, 360), true),
      (Size(390, 844), false),
      (Size(844, 390), true),
      (Size(768, 1024), false),
      (Size(1024, 768), true),
      (Size(1280, 800), true),
    ];
    for (final (size, beside) in sizes) {
      testWidgets('nothing overflows at ${size.width.toInt()} x ${size.height.toInt()}', (tester) async {
        await openCleanup(tester, size: size);
        expect(tester.takeException(), isNull);

        // The tools are beside the map on a wide screen, below it otherwise.
        final map = tester.getRect(find.byType(MapView));
        final eraser = tester.getRect(choice('消しゴム'));
        if (beside) {
          expect(eraser.left, greaterThanOrEqualTo(map.right), reason: 'tools beside the map');
        } else {
          expect(eraser.top, greaterThanOrEqualTo(map.bottom), reason: 'tools below the map');
        }
        // The map is the largest thing on the screen.
        expect(map.width, greaterThanOrEqualTo(size.width * 0.5));
        expect(map.height, greaterThanOrEqualTo(120));

        // On a phone, upright or sideways, every tool is on screen at once.
        if (size.shortestSide < 400) {
          expect(tester.getRect(button('小さなゴミを自動で消す')).bottom, lessThanOrEqualTo(size.height));
        }

        // Everything that is tapped is large enough for a finger and lies
        // inside the screen (the panel may have to be scrolled to it).
        final screen = Offset.zero & size;
        for (final label in ['地図を動かす', '消しゴム', '壁を描く', '未確認に戻す', '小', '中', '大', '元に戻す', 'やり直す']) {
          final rect = tester.getRect(choice(label));
          expect(rect.width, greaterThanOrEqualTo(48), reason: label);
          expect(rect.height, greaterThanOrEqualTo(48), reason: label);
          expect(rect.left >= 0 && rect.right <= screen.right, isTrue, reason: label);
          // The label is not cut off or shrunk away.
          expect(tester.getSize(find.text(label)).width, greaterThan(8), reason: label);
        }
        for (final finder in [button('保存'), button('小さなゴミを自動で消す'), find.byTooltip('その他')]) {
          final rect = tester.getRect(finder);
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.left >= 0 && rect.right <= screen.right, isTrue);
        }
        expect(tester.getRect(find.text('地図の掃除')).right, lessThanOrEqualTo(tester.getRect(button('保存')).left));

        // Still nothing overflows with the dialog open and after a stroke.
        await tester.tap(choice('壁を描く'));
        await settle(tester);
        await stroke(tester, _free, const Offset(40, 10));
        await tester.ensureVisible(button('小さなゴミを自動で消す'));
        await settle(tester);
        await tester.tap(button('小さなゴミを自動で消す'));
        await settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(dialogButton('やめる'));
        await settle(tester);

        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }

    testWidgets('turning the device keeps the picture and the changes', (tester) async {
      await openCleanup(tester, size: const Size(360, 640));
      await tester.tap(choice('壁を描く'));
      await settle(tester);
      await stroke(tester, _free, const Offset(50, 0));
      expect(enabled(tester, button('保存')), isTrue);

      tester.view.physicalSize = const Size(640, 360);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(enabled(tester, button('保存')), isTrue);
      expect(choiceEnabled(tester, '元に戻す'), isTrue);
      final map = tester.getRect(find.byType(MapView));
      expect(tester.getRect(choice('消しゴム')).left, greaterThanOrEqualTo(map.right));

      tester.view.physicalSize = const Size(360, 640);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(enabled(tester, button('保存')), isTrue);
      await closeApp(tester);
    });
  });
}
