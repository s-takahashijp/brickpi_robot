import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/platform/local_store.dart';
import 'package:brickpi_nav_app/src/platform/session_store.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/state/stick_places.dart';
import 'package:brickpi_nav_app/src/widgets/common.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

const Size _portrait = Size(412, 915);
const Size _landscape = Size(915, 412);

/// The joystick that lies on the screens and can be put anywhere: moving it,
/// what is remembered, and that moving and steering never mix.
void main() {
  setUpAll(loadAppFonts);

  final stick = find.byType(Joystick);
  final grip = find.byKey(FloatingStick.gripKey);

  /// Lets [seconds] pass in steps of 10 ms.
  Future<void> elapse(WidgetTester tester, double seconds) async {
    for (var i = 0; i < (seconds * 100).round(); i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  Future<void> turnTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await elapse(tester, 0.3);
  }

  /// The room the stick may be in: the screen below its title bar.
  Rect room(WidgetTester tester) => tester.getRect(find.byType(MapAndPanel));

  Offset up(WidgetTester tester) => Offset(0, -Joystick.travelFor(tester.getSize(stick).width));

  group('StickPlaces', () {
    test('nothing stored: no place, middle size', () {
      final places = StickPlaces(MemorySessionStore());
      expect(places.place('drive', landscape: false), isNull);
      expect(places.size, StickSize.medium);
    });

    test('a place is kept per screen and per way of holding the device', () {
      final store = MemorySessionStore();
      StickPlaces(store).setPlace('drive', landscape: false, fractions: const Offset(0.25, 0.75));
      final places = StickPlaces(store); // as after a reload
      expect(places.place('drive', landscape: false), const Offset(0.25, 0.75));
      expect(places.place('drive', landscape: true), isNull);
      expect(places.place('mapping', landscape: false), isNull);

      places.setPlace('drive', landscape: false, fractions: null);
      expect(StickPlaces(store).place('drive', landscape: false), isNull);
    });

    test('what is stored is kept inside 0 .. 1, nonsense counts as nothing', () {
      final store = MemorySessionStore();
      final places = StickPlaces(store)..setPlace('drive', landscape: true, fractions: const Offset(-3, 7));
      expect(places.place('drive', landscape: true), const Offset(0, 1));

      store.write('joystick.place.drive.landscape', '2.5,-1');
      expect(places.place('drive', landscape: true), const Offset(1, 0));
      for (final junk in ['', 'x,y', '0.5', '0.1,0.2,0.3', 'NaN,0.5', 'Infinity,1']) {
        store.write('joystick.place.drive.landscape', junk);
        expect(places.place('drive', landscape: true), isNull, reason: '"$junk"');
      }
      store.write('joystick.size', 'huge');
      expect(places.size, StickSize.medium);
    });

    test('the size is one choice and tells its listeners', () {
      final store = MemorySessionStore();
      final places = StickPlaces(store);
      var told = 0;
      places.addListener(() => told++);
      places.size = StickSize.large;
      places.size = StickSize.large;
      expect(told, 1);
      expect(StickPlaces(store).size, StickSize.large);
    });
  });

  group('moving the joystick', () {
    late MemorySessionStore store;

    setUp(() {
      // One store for every start of the app within a test, like the
      // browser's own store across reloads of the page.
      store = MemorySessionStore();
      debugLocalStoreOverride = store;
    });
    tearDown(() => debugLocalStoreOverride = null);

    testWidgets('starts at the bottom of the map and has a grip of at least 48 px', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      final map = tester.getRect(find.byType(MapView));
      final at = tester.getRect(stick);
      expect(map.contains(at.topLeft) && map.contains(at.bottomRight), isTrue, reason: 'on the map');
      expect(at.center.dx, closeTo(map.center.dx, FloatingStick.gripInset));
      expect(map.bottom - at.bottom, lessThan(24));

      final gripSize = tester.getSize(grip);
      expect(gripSize.width, greaterThanOrEqualTo(48));
      expect(gripSize.height, greaterThanOrEqualTo(48));
      expect(find.byTooltip('移動'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('dragging the grip moves the stick and sends no drive command', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final before = tester.getTopLeft(stick);

      final finger = await tester.startGesture(tester.getCenter(grip));
      await finger.moveBy(const Offset(-30, -40));
      await finger.moveBy(const Offset(-30, -60));
      await elapse(tester, 0.3);
      expect(tester.getTopLeft(stick), before + const Offset(-60, -100), reason: 'it follows the finger');
      await finger.up();
      await elapse(tester, 0.5);

      final after = tester.getTopLeft(stick) - (before + const Offset(-60, -100));
      expect(after.distance, lessThan(0.01), reason: 'and stays there');
      expect(spy.of('drive'), isEmpty);
      expect(StickPlaces(store).place('drive', landscape: false), isNotNull);
      await closeApp(tester);
    });

    testWidgets('dragging the stick steers and does not move it', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final before = tester.getRect(stick);

      final finger = await tester.startGesture(before.center);
      await finger.moveBy(up(tester));
      await elapse(tester, 0.5);
      expect(tester.getRect(stick), before);
      expect(spy.of('drive'), isNotEmpty);
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9));
      await finger.up();
      await elapse(tester, 0.3);

      expect(tester.getRect(stick), before);
      expect(StickPlaces(store).place('drive', landscape: false), isNull, reason: 'nothing was moved');
      await closeApp(tester);
    });

    testWidgets('while the stick is held the grip does nothing', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final before = tester.getRect(stick);

      final steering = await tester.startGesture(before.center + up(tester), pointer: 1);
      await elapse(tester, 0.3);
      final moving = await tester.startGesture(tester.getCenter(grip), pointer: 2);
      await moving.moveBy(const Offset(-40, -80));
      await moving.moveBy(const Offset(-40, -80));
      await elapse(tester, 0.3);
      expect(tester.getRect(stick), before, reason: 'no move while steering');
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9), reason: 'still driving forward');
      await moving.up();
      await elapse(tester, 0.2);
      expect(find.text('位置を戻す'), findsNothing, reason: 'no menu either');
      await steering.up();
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      await closeApp(tester);
    });

    testWidgets('while the grip is dragged the stick does not steer', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);

      final moving = await tester.startGesture(tester.getCenter(grip), pointer: 1);
      await moving.moveBy(const Offset(0, -30));
      await moving.moveBy(const Offset(0, -30));
      await elapse(tester, 0.1);
      final steering = await tester.startGesture(tester.getCenter(stick) + up(tester), pointer: 2);
      await steering.moveBy(const Offset(10, 0));
      await elapse(tester, 0.5);
      expect(spy.of('drive'), isEmpty);
      await steering.up();
      await moving.up();
      await elapse(tester, 0.5);
      expect(spy.of('drive'), isEmpty);

      // Afterwards the stick steers again.
      final again = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.3);
      expect(spy.of('drive'), isNotEmpty);
      await again.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });

    for (final size in const [_portrait, _landscape, Size(360, 640), Size(640, 360), Size(1440, 900)]) {
      testWidgets('cannot be pushed off the screen or under the bars (${size.width.toInt()}x${size.height.toInt()})', (
        tester,
      ) async {
        await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: size);
        final stop = tester.getRect(find.text('緊急停止'));
        for (final push in const [Offset(-3000, -3000), Offset(3000, -3000), Offset(3000, 3000), Offset(-3000, 3000)]) {
          final finger = await tester.startGesture(tester.getCenter(grip));
          await finger.moveBy(push / 2);
          await finger.moveBy(push / 2);
          await finger.up();
          await elapse(tester, 0.2);
          final allowed = room(tester);
          for (final part in [tester.getRect(stick), tester.getRect(grip)]) {
            expect(allowed.contains(part.topLeft) && allowed.contains(part.bottomRight), isTrue, reason: '$push');
            expect(part.overlaps(stop), isFalse);
          }
          expect(grip.hitTestable(), findsOneWidget, reason: 'the grip can be reached again');
        }
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }

    testWidgets('each way of holding the device has its own place; turning brings it back', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      await tester.drag(grip, const Offset(-50, -200));
      await elapse(tester, 0.2);
      final upright = tester.getRect(stick);

      await turnTo(tester, _landscape);
      final lying = tester.getRect(stick);
      expect(room(tester).contains(lying.topLeft) && room(tester).contains(lying.bottomRight), isTrue);
      await tester.drag(grip, const Offset(300, -40));
      await elapse(tester, 0.2);
      final lyingMoved = tester.getRect(stick);
      expect(lyingMoved, isNot(lying));

      await turnTo(tester, _portrait);
      expect(tester.getRect(stick), upright);
      await turnTo(tester, _landscape);
      expect(tester.getRect(stick), lyingMoved);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the place survives leaving the screen and a reload of the page', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      final initial = tester.getRect(stick);
      await tester.drag(grip, const Offset(-70, -150));
      await elapse(tester, 0.2);
      final moved = tester.getRect(stick);
      expect(moved, isNot(initial));

      // Another screen and back.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await elapse(tester, 0.3);
      expect(stick, findsNothing);
      await openRoute(tester, Routes.drive);
      expect(tester.getRect(stick), moved);
      await closeApp(tester);

      // The page is loaded anew.
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      expect(tester.getRect(stick), moved);
      await closeApp(tester);
    });

    testWidgets('each screen has its own place', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      await tester.drag(grip, const Offset(-70, -150));
      await elapse(tester, 0.2);
      expect(StickPlaces(store).place('drive', landscape: false), isNotNull);
      await closeApp(tester);

      await pumpApp(tester, SpyApi(newFake()), route: Routes.mapping, size: _portrait);
      await tester.tap(find.text('はじめる'));
      await pumpUntilFound(tester, stick);
      expect(StickPlaces(store).place('mapping', landscape: false), isNull);
      final map = tester.getRect(find.byType(MapView));
      expect(map.bottom - tester.getRect(stick).bottom, lessThan(24), reason: 'at its default place');
      await closeApp(tester);
    });

    testWidgets('"位置を戻す" in the menu of the grip puts it back', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final initial = tester.getRect(stick);
      await tester.drag(grip, const Offset(-70, -150));
      await elapse(tester, 0.2);
      expect(tester.getRect(stick), isNot(initial));

      await tester.tap(grip);
      await elapse(tester, 0.4);
      await tester.tap(find.text('位置を戻す'));
      await elapse(tester, 0.4);
      expect(tester.getRect(stick), initial);
      expect(StickPlaces(store).place('drive', landscape: false), isNull);
      expect(spy.of('drive'), isEmpty);
      await closeApp(tester);
    });

    testWidgets('a long press on the grip opens the same menu', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: _portrait);
      await tester.longPress(grip);
      await elapse(tester, 0.4);
      expect(find.text('位置を戻す'), findsOneWidget);
      await tester.tapAt(const Offset(5, 400)); // beside the menu: closes it
      await elapse(tester, 0.4);
      expect(find.text('位置を戻す'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('the size can be chosen: 小 / 中 / 大, and is remembered', (tester) async {
      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: const Size(768, 1024));
      expect(tester.getSize(stick).width, StickSize.medium.diameter);

      Future<void> choose(StickSize size) async {
        await tester.tap(grip);
        await elapse(tester, 0.4);
        await tester.tap(find.widgetWithText(CheckedPopupMenuItem<Object>, '大きさ: ${size.label}'));
        await elapse(tester, 0.4);
      }

      await choose(StickSize.large);
      expect(tester.getSize(stick).width, StickSize.large.diameter);
      await choose(StickSize.small);
      expect(tester.getSize(stick).width, StickSize.small.diameter);
      final at = tester.getRect(stick);
      expect(room(tester).contains(at.topLeft) && room(tester).contains(at.bottomRight), isTrue);
      await closeApp(tester);

      await pumpApp(tester, SpyApi(newFake()), route: Routes.drive, size: const Size(768, 1024));
      expect(tester.getSize(stick).width, StickSize.small.diameter);
      await closeApp(tester);
    });

    testWidgets('on a phone 360 wide every size fits and steers', (tester) async {
      final spy = SpyApi(newFake());
      store.write('joystick.size', StickSize.large.code);
      await pumpApp(tester, spy, route: Routes.drive, size: const Size(360, 640));
      final at = tester.getRect(stick);
      expect(at.width, greaterThanOrEqualTo(FloatingStick.minDiameter));
      expect(room(tester).contains(at.topLeft) && room(tester).contains(at.bottomRight), isTrue);

      final finger = await tester.startGesture(at.center + up(tester));
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9));
      await finger.up();
      await elapse(tester, 0.3);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('the joystick on a map', () {
    /// Opens "地図を作る" with the live robot.
    Future<SpyApi> mapping(WidgetTester tester, Size size) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.mapping, size: size);
      await tester.tap(find.text('はじめる'));
      await pumpUntilFound(tester, stick);
      await elapse(tester, 1);
      return spy;
    }

    testWidgets('touches on the stick and on the grip do not move the map; beside them the map moves', (tester) async {
      await mapping(tester, _portrait);
      final view = tester.state<MapViewState>(find.byType(MapView));
      final before = view.transform;

      final steering = await tester.startGesture(tester.getCenter(stick));
      await steering.moveBy(const Offset(30, -30));
      await steering.moveBy(const Offset(30, -30));
      await steering.up();
      await elapse(tester, 0.3);
      expect(view.transform, before, reason: 'steering');

      await tester.drag(grip, const Offset(40, -120));
      await elapse(tester, 0.3);
      expect(view.transform, before, reason: 'moving the stick');
      expect(view.widget.controller.follow.value, MapFollow.fit);

      // A drag on the free part of the map moves the map as before.
      final map = tester.getRect(find.byType(MapView));
      final free = map.topLeft + const Offset(40, 60);
      expect(tester.getRect(stick).contains(free) || tester.getRect(grip).contains(free), isFalse);
      await tester.dragFrom(free, const Offset(0, 50));
      await elapse(tester, 0.3);
      expect(view.widget.controller.follow.value, MapFollow.free);
      expect(view.transform, isNot(before));
      await closeApp(tester);
    });

    testWidgets('the stick can be put on the panel too, and stays usable there', (tester) async {
      final spy = await mapping(tester, _portrait);
      await tester.drag(grip, const Offset(0, 600));
      await elapse(tester, 0.3);
      final at = tester.getRect(stick);
      expect(at.top, greaterThan(tester.getRect(find.byType(MapView)).bottom - at.height / 2));
      expect(room(tester).contains(at.bottomRight), isTrue);

      final finger = await tester.startGesture(at.center + up(tester));
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9));
      await finger.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });
  });

  group('safety of the floating stick', () {
    testWidgets('turning the device while the stick is held lets go of it and stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);

      final finger = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.5);
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9));
      expect(servicesOf(tester).drive.isSending, isTrue);

      await turnTo(tester, _landscape);
      await elapse(tester, 0.3);
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0], reason: 'the last word is "stop"');

      // The finger that is still down no longer steers, wherever it goes.
      final count = spy.of('drive').length;
      await finger.moveBy(const Offset(20, -20));
      await finger.moveBy(const Offset(-40, 10));
      await elapse(tester, 1);
      expect(spy.of('drive'), hasLength(count));
      await finger.up();
      await elapse(tester, 0.5);
      expect(spy.of('drive'), hasLength(count));

      // A new touch steers again.
      final again = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.3);
      expect(spy.of('drive').length, greaterThan(count));
      expect(spy.of('drive').last.args[0], closeTo(1, 1e-9));
      await again.up();
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('changing the size of the window while the stick is held stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: desktop);
      final finger = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isTrue);

      await turnTo(tester, const Size(1100, 700));
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      await finger.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });

    testWidgets('a lost pointer (pointer cancel) stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final finger = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isTrue);

      await finger.cancel();
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      final count = spy.of('drive').length;
      await elapse(tester, 1);
      expect(spy.of('drive'), hasLength(count));
      await closeApp(tester);
    });

    testWidgets('the app going to the background stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final finger = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await finger.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });

    testWidgets('leaving the screen while the stick is held stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final finger = await tester.startGesture(tester.getCenter(stick) + up(tester));
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isTrue);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await elapse(tester, 0.5);
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      await finger.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });

    testWidgets('the stick is put elsewhere while it is held (the panel folds away): the robot stops', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: _portrait);
      final before = tester.getRect(stick);
      final finger = await tester.startGesture(before.center + up(tester), pointer: 1);
      await elapse(tester, 0.3);
      expect(servicesOf(tester).drive.isSending, isTrue);

      // Not moved by the user yet, the stick sits at the bottom of the map,
      // and the map grows when the panel is folded away.
      await tester.tap(find.byKey(MapAndPanel.toggleKey), pointer: 2);
      await elapse(tester, 0.3);
      expect(tester.getRect(stick), isNot(before));
      expect(servicesOf(tester).drive.isSending, isFalse);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);

      final count = spy.of('drive').length;
      await finger.moveBy(const Offset(15, 15));
      await elapse(tester, 0.5);
      expect(spy.of('drive'), hasLength(count), reason: 'the old finger no longer steers');
      await finger.up();
      await elapse(tester, 0.3);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });
}
