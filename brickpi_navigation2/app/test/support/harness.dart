import 'dart:ui' as ui;

import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/app.dart';
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/platform/launch_config.dart';
import 'package:brickpi_nav_app/src/widgets/app_scope.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

export 'spy_api.dart';

const Size phone = Size(390, 844);
const Size desktop = Size(1280, 800);

/// Loads the app's own font, so that texts are as wide as in the browser
/// (the test font draws every letter as a square).
Future<void> loadAppFonts() async {
  final loader = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/fonts/NotoSansJP-Regular.otf'))
    ..addFont(rootBundle.load('assets/fonts/NotoSansJP-Bold.otf'));
  await loader.load();
}

/// Pictures cannot be decoded inside widget tests; any picture will do,
/// because where a map lies comes from its numbers, not from its pixels.
Future<ui.Image> fakeMapDecoder(Uint8List png) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 4, 4), ui.Paint()..color = const Color(0xFFFFFFFF));
  return recorder.endRecording().toImageSync(4, 4);
}

/// A simulated robot that switches modes quickly.
FakeRobotApi newFake({bool lidarSilent = false}) => FakeRobotApi(
  switchTime: const Duration(milliseconds: 400),
  now: () => DateTime(2026, 12, 29, 12),
  lidarSilent: lidarSilent,
);

/// Starts the app on [route] in a window of [size].
Future<void> pumpApp(
  WidgetTester tester,
  RobotApi api, {
  String route = '/',
  Size size = phone,
  bool demo = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RobotApp(
      api: api,
      config: LaunchConfig(demo: demo, endpoint: Uri.parse('http://robot.test')),
      initialRoute: route,
      decodeMap: fakeMapDecoder,
    ),
  );
  await settle(tester);
}

/// Lets time pass in small steps (the simulated robot never comes to rest,
/// so `pumpAndSettle` would never return).
Future<void> settle(WidgetTester tester, [Duration time = const Duration(milliseconds: 300)]) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < time; t += step) {
    await tester.pump(step);
  }
}

/// Takes the app down and lets its last timers run out.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Where the map point [p] is on the screen (global coordinates).
Offset mapToGlobal(WidgetTester tester, MapPoint p) {
  final finder = find.byType(MapView);
  final state = tester.state<MapViewState>(finder);
  return tester.getTopLeft(finder) + state.transform.toScreen(p);
}

/// The app's shared objects (session, drive controller, ...).
AppServices servicesOf(WidgetTester tester) => AppScope.of(tester.element(find.byType(Navigator)));

/// Opens another screen of the running app.
Future<void> openRoute(WidgetTester tester, String route) async {
  // Not awaited: the future of a push completes when the screen is left.
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route).ignore();
  await settle(tester);
}

/// Pumps frames until [finder] finds something, for at most [timeout] of
/// test time. Fails when it never does.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < timeout; t += step) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(step);
  }
  expect(finder, findsWidgets, reason: 'did not appear within $timeout');
}
