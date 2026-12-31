import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/app_frame.dart';
import 'package:brickpi_nav_app/src/widgets/breakpoints.dart';
import 'package:brickpi_nav_app/src/widgets/common.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

/// The sizes the app must be comfortable at.
const Map<String, Size> _sizes = {
  'phone upright, small': Size(360, 640),
  'phone upright': Size(412, 915),
  'phone on its side, small': Size(640, 360),
  'phone on its side': Size(915, 412),
  'tablet upright': Size(768, 1024),
  'tablet on its side': Size(1024, 768),
  'large tablet on its side': Size(1280, 800),
  'desktop': Size(1440, 900),
};

// A place of the simulated home (see FakeRobotApi._addDemoContent).
const _charger = MapPoint(-1.15, -1.0);

String _tag(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// Every screen at every size: nothing overflows, the emergency stop is
/// there and large, controls are large enough to touch and can be reached,
/// and turning the device loses nothing.
void main() {
  setUpAll(loadAppFonts);

  final stop = find.byType(EmergencyStopButton);
  final stick = find.byType(Joystick);
  final grip = find.byKey(FloatingStick.gripKey);
  final toggle = find.byKey(MapAndPanel.toggleKey);
  final mapSlot = find.byKey(MapAndPanel.mapSlotKey);
  final panelSlot = find.byKey(MapAndPanel.panelSlotKey);

  Future<void> turnTo(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    await settle(tester);
  }

  /// What must hold on every screen at every size.
  void expectSound(WidgetTester tester, Size size, {String? reason}) {
    expect(tester.takeException(), isNull, reason: reason);
    final window = Offset.zero & size;

    // The emergency stop: there, in the window, with its words, large.
    expect(stop.hitTestable(), findsOneWidget, reason: reason);
    expect(
      find.descendant(of: stop, matching: find.text('緊急停止')),
      findsOneWidget,
      reason: reason,
    );
    final stopRect = tester.getRect(stop);
    expect(stopRect.height, greaterThanOrEqualTo(48), reason: reason);
    expect(stopRect.width, greaterThanOrEqualTo(100), reason: reason);
    expect(window.contains(stopRect.topLeft) && window.contains(stopRect.bottomRight), isTrue, reason: reason);

    // Everything that can be pressed is at least 48 x 48.
    final pressable = find.byWidgetPredicate((w) => w is ButtonStyleButton || w is IconButton);
    for (final element in pressable.hitTestable().evaluate()) {
      final box = element.renderObject! as RenderBox;
      expect(box.size.height, greaterThanOrEqualTo(48), reason: '${element.widget} $reason');
      expect(box.size.width, greaterThanOrEqualTo(48), reason: '${element.widget} $reason');
    }

    if (mapSlot.evaluate().isNotEmpty) {
      // The map has the largest share, and the button that folds the panel
      // away is there.
      final map = tester.getSize(mapSlot);
      final panel = tester.getSize(panelSlot);
      expect(map.width * map.height, greaterThan(panel.width * panel.height), reason: reason);
      expect(toggle.hitTestable(), findsOneWidget, reason: reason);
      final toggleSize = tester.getSize(toggle);
      expect(toggleSize.width, greaterThanOrEqualTo(48));
      expect(toggleSize.height, greaterThanOrEqualTo(48));
    }

    if (stick.evaluate().isNotEmpty) {
      // The joystick: whole inside the screen below the bars, not under the
      // emergency stop, and large enough to steer with.
      final room = tester.getRect(find.byType(MapAndPanel));
      for (final part in [tester.getRect(stick), tester.getRect(grip)]) {
        expect(room.contains(part.topLeft) && room.contains(part.bottomRight), isTrue, reason: reason);
        expect(part.overlaps(stopRect), isFalse, reason: reason);
      }
      expect(tester.getSize(stick).width, greaterThanOrEqualTo(FloatingStick.minDiameter), reason: reason);
      expect(tester.getSize(grip).shortestSide, greaterThanOrEqualTo(48), reason: reason);
      expect(stick.hitTestable(), findsOneWidget, reason: reason);
      expect(grip.hitTestable(), findsOneWidget, reason: reason);
    }
  }

  /// Scrolls to [finder] and checks that it can be touched there.
  Future<void> expectReachable(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester, const Duration(milliseconds: 100));
    expect(finder.hitTestable(), findsOneWidget, reason: '$finder cannot be reached');
  }

  Future<void> startMapping(WidgetTester tester) async {
    await tester.tap(find.text('はじめる'));
    await pumpUntilFound(tester, find.text('保存'));
    await settle(tester, const Duration(milliseconds: 500));
  }

  Future<void> startNavigation(WidgetTester tester) async {
    await tester.ensureVisible(find.text('この地図で移動する'));
    await tester.tap(find.text('この地図で移動する'));
    await pumpUntilFound(tester, find.text('ここに合わせる'));
    await settle(tester, const Duration(milliseconds: 500));
  }

  Future<void> localize(WidgetTester tester) async {
    await tester.tapAt(mapToGlobal(tester, _charger));
    await tester.pump();
    await expectReachable(tester, find.text('ここに合わせる'));
    await tester.tap(find.text('ここに合わせる'));
    await pumpUntilFound(tester, find.text('充電台に戻る'));
    await settle(tester, const Duration(milliseconds: 500));
  }

  group('breakpoints', () {
    test('the sizes the app is made for fall into the classes meant for them', () {
      WindowLayout at(double w, double h) => WindowLayout(Size(w, h));

      expect(at(360, 640).windowClass, WindowClass.compact);
      expect(at(412, 915).windowClass, WindowClass.compact);
      expect(at(640, 360).windowClass, WindowClass.compact);
      expect(at(915, 412).windowClass, WindowClass.compact);
      expect(at(768, 1024).windowClass, WindowClass.medium);
      expect(at(1024, 768).windowClass, WindowClass.medium);
      expect(at(1280, 800).windowClass, WindowClass.expanded);
      expect(at(1440, 900).windowClass, WindowClass.expanded);

      // Upright: one thing below the other. On its side or wide: side by side.
      for (final size in const [Size(360, 640), Size(412, 915), Size(768, 1024)]) {
        expect(WindowLayout(size).sideBySide, isFalse, reason: '$size');
        expect(WindowLayout(size).landscape, isFalse, reason: '$size');
      }
      for (final size in const [Size(640, 360), Size(915, 412), Size(1024, 768), Size(1280, 800), Size(1440, 900)]) {
        expect(WindowLayout(size).sideBySide, isTrue, reason: '$size');
        expect(WindowLayout(size).landscape, isTrue, reason: '$size');
      }
      // A wide window that is higher than wide still has room for two.
      expect(at(900, 1200).sideBySide, isTrue);

      // Only a phone on its side is "short".
      expect(
        [for (final s in _sizes.values) WindowLayout(s).short],
        [false, false, true, true, false, false, false, false],
      );
    });

    test('the panel beside a map never takes more than half of a phone', () {
      for (final size in _sizes.values) {
        final layout = WindowLayout(size);
        if (!layout.sideBySide) continue;
        expect(layout.sidePanelWidth, lessThan(size.width / 2), reason: '$size');
        expect(layout.sidePanelWidth, greaterThanOrEqualTo(260), reason: '$size');
      }
    });

    test('MapAndPanel.isWide is the same verdict', () {
      for (final size in _sizes.values) {
        expect(MapAndPanel.isWide(size), WindowLayout(size).sideBySide);
      }
    });
  });

  for (final entry in _sizes.entries) {
    final size = entry.value;
    group('${entry.key} (${_tag(size)})', () {
      final plain = <String, String>{
        Routes.home: 'brickpi_navigation2',
        Routes.mapping: '地図を作る',
        Routes.editor: '部屋を編集: わが家',
        Routes.navigate: '移動する',
        Routes.drive: '手動で動かす',
        Routes.recordings: '録画データ',
      };
      for (final route in plain.entries) {
        testWidgets('"${route.value}" opens without overflow', (tester) async {
          await pumpApp(tester, newFake(), route: route.key, size: size, demo: true);
          await settle(tester, const Duration(seconds: 1));
          expect(find.text(route.value), findsWidgets);
          expectSound(tester, size);
          await closeApp(tester);
        });
      }

      testWidgets('the first screen: every entry of the menu can be reached', (tester) async {
        await pumpApp(tester, newFake(), size: size);
        await settle(tester, const Duration(seconds: 1));
        for (final title in const ['地図を作る', '部屋を編集', '移動する', '充電台に戻る', '手動で動かす', '録画データ', '地図の管理']) {
          await expectReachable(tester, find.text(title));
        }
        expectSound(tester, size);
        await closeApp(tester);
      });

      testWidgets('making a map: map, joystick and every control of the panel', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.mapping, size: size);
        await startMapping(tester);
        expectSound(tester, size, reason: 'live');
        for (final label in const ['保存', 'やめる', '録画を始める']) {
          await expectReachable(tester, find.text(label));
        }
        await expectReachable(tester, find.byType(Slider));
        expectSound(tester, size, reason: 'after scrolling');

        // The dialog for the name fits too.
        await tester.ensureVisible(find.text('保存'));
        await tester.tap(find.text('保存'));
        await settle(tester);
        expect(find.byType(TextField), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(stop.hitTestable(), findsOneWidget, reason: 'the stop stays usable over a dialog');
        await closeApp(tester);
      });

      testWidgets('moving: telling the position, the three tabs, choosing a point', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.navigate, size: size);
        await startNavigation(tester);
        expectSound(tester, size, reason: 'not localized');
        await localize(tester);
        expectSound(tester, size, reason: 'places');
        await expectReachable(tester, find.text('地図上の点へ'));
        await expectReachable(tester, find.text('ベッド'));

        await expectReachable(tester, find.text('ルート'));
        await tester.tap(find.text('ルート'));
        await settle(tester);
        expectSound(tester, size, reason: 'routes');
        await expectReachable(tester, find.text('くり返す'));

        await expectReachable(tester, find.text('手動'));
        await tester.tap(find.text('手動'));
        await settle(tester);
        expect(stick, findsOneWidget);
        expectSound(tester, size, reason: 'manual');
        await expectReachable(tester, find.byType(Slider));

        await expectReachable(tester, find.text('行き先'));
        await tester.tap(find.text('行き先'));
        await settle(tester);
        await expectReachable(tester, find.text('地図上の点へ'));
        await tester.tap(find.text('地図上の点へ'));
        await settle(tester);
        expectSound(tester, size, reason: 'choosing a point');
        await expectReachable(tester, find.text('ここへ移動する'));
        await closeApp(tester);
      });

      testWidgets('editing the room: the list, a selected place, the routes', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.editor, size: size);
        await pumpUntilFound(tester, find.text('置いてあるもの(10)'));
        expectSound(tester, size, reason: 'list');
        for (final label in const ['家具', '行き先', '充電台', '立入禁止']) {
          await expectReachable(tester, find.widgetWithText(OutlinedButton, label));
        }

        await tester.tapAt(mapToGlobal(tester, _charger));
        await settle(tester);
        expect(find.byTooltip('選択をやめる'), findsOneWidget);
        expectSound(tester, size, reason: 'selected');
        for (final label in const ['名前を変える', '90°回す', '削除']) {
          await expectReachable(tester, find.text(label));
        }

        await expectReachable(tester, find.text('ルート'));
        await tester.tap(find.text('ルート'));
        await settle(tester);
        expectSound(tester, size, reason: 'routes');
        await expectReachable(tester, find.text('新しいルートを作る'));
        await closeApp(tester);
      });

      testWidgets('driving by hand: joystick, speed and recording', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.drive, size: size);
        await settle(tester, const Duration(seconds: 1));
        expectSound(tester, size);
        await expectReachable(tester, find.byType(Slider));
        await expectReachable(tester, find.text('録画を始める'));
        expectSound(tester, size, reason: 'after scrolling');
        await closeApp(tester);
      });

      testWidgets('recordings: the list scrolls and its buttons can be reached', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.recordings, size: size);
        await settle(tester, const Duration(seconds: 1));
        expect(find.text('録画を始める'), findsOneWidget);
        expectSound(tester, size);
        // The card on top scrolls away with the list, so that also a low
        // window shows whole entries (the simulated server has two).
        for (final name in const ['リビング一周', '2026-12-20_10-15-00']) {
          await tester.scrollUntilVisible(find.text(name), 60, scrollable: find.byType(Scrollable).first);
          await expectReachable(tester, find.text(name));
        }
        await expectReachable(tester, find.text('削除').last);
        await expectReachable(tester, find.text('この録画から地図を作る').last);
        expectSound(tester, size, reason: 'scrolled');
        await closeApp(tester);
      });

      testWidgets('the panel beside or below the map folds away and comes back', (tester) async {
        await pumpApp(tester, newFake(), route: Routes.editor, size: size);
        await pumpUntilFound(tester, find.text('置いてあるもの(10)'));
        final all = tester.getSize(find.byType(MapAndPanel));
        final mapBefore = tester.getSize(find.byType(MapView));

        await tester.tap(toggle);
        await settle(tester);
        expect(tester.getSize(find.byType(MapView)), all, reason: 'the map has all the room');
        expect(find.text('置いてあるもの(10)').hitTestable(), findsNothing);
        expect(toggle.hitTestable(), findsOneWidget);
        expect(find.descendant(of: toggle, matching: find.text('パネル')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(toggle);
        await settle(tester);
        expect(tester.getSize(find.byType(MapView)), mapBefore);
        expect(find.text('置いてあるもの(10)').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    });
  }

  group('a phone on its side', () {
    const size = Size(640, 360);

    testWidgets('the bars are lower, the emergency stop keeps 48 px and its words', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.drive, size: const Size(360, 640));
      final uprightBar = tester.getSize(find.byType(StatusBar)).height;
      final uprightTitle = tester.getSize(find.byType(AppBar)).height;
      expect(tester.getSize(stop).height, 52);

      await turnTo(tester, size);
      expect(tester.getSize(find.byType(StatusBar)).height, lessThan(uprightBar));
      expect(tester.getSize(find.byType(AppBar)).height, lessThan(uprightTitle));
      expect(tester.getSize(find.byType(AppBar)).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(stop).height, EmergencyStopButton.minHeight);
      expect(find.descendant(of: stop, matching: find.text('緊急停止')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('the map keeps more than half of the width, and all of it with the panel folded', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.navigate, size: size);
      await startNavigation(tester);
      final map = tester.getSize(mapSlot);
      expect(map.width, greaterThan(size.width / 2));
      expect(tester.getSize(panelSlot).width, greaterThanOrEqualTo(260));

      await localize(tester);
      await tester.tap(toggle);
      await settle(tester);
      expect(tester.getSize(mapSlot).width, size.width);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a folded panel opens by itself when its buttons are needed', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.navigate, size: size);
      await startNavigation(tester);
      await localize(tester);
      await tester.tap(toggle);
      await settle(tester);
      expect(find.text('充電台に戻る').hitTestable(), findsNothing);

      // A long press on the map chooses a point to go to; "go there" is in
      // the panel.
      await tester.longPressAt(tester.getCenter(find.byType(MapView)) + const Offset(40, 20));
      await settle(tester);
      expect(find.text('ここへ移動する').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('notches and system bars', () {
    testWidgets('nothing lies under them: the stop, the panel button and the joystick keep clear', (tester) async {
      const size = Size(915, 412);
      const insets = FakeViewPadding(left: 44, top: 20, right: 30, bottom: 21);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await pumpApp(tester, newFake(), route: Routes.drive, size: size);
      await settle(tester, const Duration(seconds: 1));

      final safe = Rect.fromLTRB(insets.left, insets.top, size.width - insets.right, size.height - insets.bottom);
      bool inside(Finder f) => safe.contains(tester.getRect(f).topLeft) && safe.contains(tester.getRect(f).bottomRight);
      expect(inside(stop), isTrue);
      expect(inside(toggle), isTrue);
      expect(inside(stick), isTrue);
      expect(inside(find.byType(Slider)), isTrue);

      // Pushed into every corner the joystick still keeps clear.
      for (final push in const [Offset(-2000, -2000), Offset(2000, 2000)]) {
        await tester.drag(grip, push);
        await settle(tester, const Duration(milliseconds: 100));
        expect(inside(stick), isTrue, reason: '$push');
        expect(inside(grip), isTrue, reason: '$push');
      }
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('turning the device keeps the state of the screen', () {
    const upright = Size(412, 915);
    const lying = Size(915, 412);

    testWidgets('editing the room: tab, selected place, view of the map, folded panel', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.editor, size: upright);
      await pumpUntilFound(tester, find.text('置いてあるもの(10)'));
      final view = tester.state<MapViewState>(find.byType(MapView));

      // Zoom in and move the map, then select the charger.
      view.widget.controller.zoomBy(1.4);
      await tester.dragFrom(tester.getCenter(find.byType(MapView)), const Offset(30, -20));
      await settle(tester);
      await tester.tapAt(mapToGlobal(tester, _charger));
      await settle(tester);
      expect(find.byTooltip('選択をやめる'), findsOneWidget);
      final scale = view.transform.scale;
      final middle = view.transform.toMap(tester.getSize(find.byType(MapView)).center(Offset.zero));
      final charger = mapToGlobal(tester, _charger);

      await turnTo(tester, lying);
      expect(tester.takeException(), isNull);
      expect(tester.state<MapViewState>(find.byType(MapView)), same(view), reason: 'the map was not made anew');
      expect(find.byTooltip('選択をやめる'), findsOneWidget, reason: 'still selected');
      expect(view.transform.scale, scale, reason: 'same zoom');
      final middleNow = view.transform.toMap(tester.getSize(find.byType(MapView)).center(Offset.zero));
      expect((middleNow - middle).length, lessThan(1e-6), reason: 'the same spot is in the middle');

      // The panel folded away while lying stays folded when upright again.
      await tester.tap(toggle);
      await settle(tester);
      await turnTo(tester, upright);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('選択をやめる').hitTestable(), findsNothing, reason: 'still folded');
      await tester.tap(toggle);
      await settle(tester);
      expect(find.byTooltip('選択をやめる').hitTestable(), findsOneWidget);
      expect(view.transform.scale, scale);
      expect((mapToGlobal(tester, _charger) - charger).distance, lessThan(0.01), reason: 'the map is where it was');

      // The routes tab survives too.
      await tester.tap(find.text('ルート'));
      await settle(tester);
      expect(find.text('新しいルートを作る'), findsOneWidget);
      await turnTo(tester, lying);
      expect(find.text('新しいルートを作る'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('moving: the tab, "くり返す", the joystick and the view of the map', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.navigate, size: upright);
      await startNavigation(tester);
      await localize(tester);
      final view = tester.state<MapViewState>(find.byType(MapView));

      await tester.tap(find.text('ルート'));
      await settle(tester);
      await tester.tap(find.byType(Switch));
      await settle(tester);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

      await turnTo(tester, lying);
      expect(tester.takeException(), isNull);
      expect(tester.state<MapViewState>(find.byType(MapView)), same(view));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue, reason: 'still the routes, still repeating');

      await tester.tap(find.text('手動'));
      await settle(tester);
      expect(stick, findsOneWidget);
      final stickState = tester.state(stick);
      await turnTo(tester, upright);
      expect(tester.takeException(), isNull);
      expect(stick, findsOneWidget, reason: 'still driving by hand');
      expect(tester.state(stick), same(stickState));
      expect(find.byType(Slider), findsOneWidget);

      await tester.tap(find.text('ルート'));
      await settle(tester);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await closeApp(tester);
    });

    testWidgets('moving: a point being chosen stays chosen', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.navigate, size: upright);
      await startNavigation(tester);
      await localize(tester);
      await tester.tap(find.text('地図上の点へ'));
      await settle(tester);
      await tester.tapAt(mapToGlobal(tester, const MapPoint(1.9, -0.05)));
      await settle(tester);

      await turnTo(tester, lying);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('ここへ移動する'));
      await tester.tap(find.text('ここへ移動する'));
      await settle(tester, const Duration(seconds: 1));
      final goal = spy.of('goToPose').single.args.first! as dynamic;
      expect((goal.x as double), closeTo(1.9, 0.05));
      expect((goal.y as double), closeTo(-0.05, 0.05));
      await closeApp(tester);
    });

    testWidgets('making a map: the name being typed stays in its dialog', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.mapping, size: upright);
      await startMapping(tester);
      final view = tester.state<MapViewState>(find.byType(MapView));
      final stickState = tester.state(stick);

      await tester.tap(find.text('保存'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'わが家 2階');
      await tester.pump();

      await turnTo(tester, lying);
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(TextField, 'わが家 2階'), findsOneWidget);
      await turnTo(tester, upright);
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(TextField, 'わが家 2階'), findsOneWidget);
      expect(tester.state<MapViewState>(find.byType(MapView)), same(view));
      expect(tester.state(stick), same(stickState));
      await closeApp(tester);
    });

    testWidgets('driving by hand and the lists: the same screen, no error on the way', (tester) async {
      for (final route in [Routes.drive, Routes.home, Routes.recordings]) {
        await pumpApp(tester, newFake(), route: route, size: upright);
        await settle(tester, const Duration(milliseconds: 500));
        final screen = tester.state(find.byType(Scaffold).first);
        for (final size in [lying, upright, const Size(1024, 768), const Size(768, 1024)]) {
          await turnTo(tester, size);
          expect(tester.takeException(), isNull, reason: '$route at $size');
          expect(find.text('緊急停止'), findsOneWidget);
          expect(tester.state(find.byType(Scaffold).first), same(screen), reason: '$route at $size');
        }
        await closeApp(tester);
      }
    });

    testWidgets('the speed chosen with the slider stays', (tester) async {
      await pumpApp(tester, newFake(), route: Routes.drive, size: upright);
      await tester.drag(find.byType(Slider), const Offset(600, 0));
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);
      await turnTo(tester, lying);
      expect(find.text('100%'), findsOneWidget);
      expect(servicesOf(tester).drive.speedScale, 1.0);
      await closeApp(tester);
    });
  });
}
