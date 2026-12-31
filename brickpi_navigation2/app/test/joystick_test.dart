import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

/// What the stick reported, in order.
class _Log {
  final List<(double linear, double angular)> changes = [];
  int releases = 0;

  (double, double) get last => changes.last;
}

Widget _host(_Log log, {double size = 200, bool enabled = true, bool scrolling = false}) {
  final stick = Joystick(
    size: size,
    enabled: enabled,
    onChanged: (linear, angular) => log.changes.add((linear, angular)),
    onReleased: () => log.releases++,
  );
  return MaterialApp(
    home: Scaffold(
      body: scrolling
          ? ListView(
              children: [
                const SizedBox(height: 100),
                Center(child: stick),
                const SizedBox(height: 2000),
              ],
            )
          : Center(child: stick),
    ),
  );
}

void main() {
  group('stickValues', () {
    const travel = 50.0;

    test('up is forward, down is back', () {
      expect(stickValues(const Offset(0, -travel), travel), (linear: 1.0, angular: 0.0));
      expect(stickValues(const Offset(0, travel), travel), (linear: -1.0, angular: 0.0));
    });

    test('left is a left turn (positive), right a right turn', () {
      expect(stickValues(const Offset(-travel, 0), travel), (linear: 0.0, angular: 1.0));
      expect(stickValues(const Offset(travel, 0), travel), (linear: 0.0, angular: -1.0));
    });

    test('the middle and a small area around it are zero', () {
      expect(stickValues(Offset.zero, travel), (linear: 0.0, angular: 0.0));
      expect(stickValues(const Offset(5, -5), travel), (linear: 0.0, angular: 0.0));
      // Driving straight is easy: a little sideways drift is ignored.
      final straight = stickValues(const Offset(4, -40), travel);
      expect(straight.angular, 0);
      expect(straight.linear, greaterThan(0.7));
    });

    test('grows evenly from the edge of the dead zone to the rim', () {
      final v = stickValues(const Offset(0, -0.56 * travel), travel);
      expect(v.linear, closeTo(0.5, 1e-9)); // (0.56 - 0.12) / (1 - 0.12)
      final w = stickValues(const Offset(0.34 * travel, 0), travel);
      expect(w.angular, closeTo(-0.25, 1e-9));
    });

    test('never more than full speed', () {
      final v = stickValues(const Offset(-300, -300), travel);
      expect(v, (linear: 1.0, angular: 1.0));
    });

    test('a stick without travel gives nothing', () {
      expect(stickValues(const Offset(10, 10), 0), (linear: 0.0, angular: 0.0));
    });
  });

  group('clampKnob', () {
    test('inside the circle nothing changes', () {
      expect(clampKnob(const Offset(10, -20), 50), const Offset(10, -20));
      expect(clampKnob(Offset.zero, 50), Offset.zero);
    });

    test('outside it is pulled back onto the circle, same direction', () {
      final k = clampKnob(const Offset(300, -400), 50);
      expect(k.distance, closeTo(50, 1e-9));
      expect(k.dx / k.dy, closeTo(300 / -400, 1e-9));
    });
  });

  group('Joystick', () {
    testWidgets('reports where it is held and exactly one release', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log));
      final center = tester.getCenter(find.byType(Joystick));
      final travel = Joystick.travelFor(200);

      final finger = await tester.startGesture(center);
      await tester.pump();
      expect(log.last, (0.0, 0.0), reason: 'touching the middle is not a command to move');

      await finger.moveTo(center + Offset(0, -travel));
      await tester.pump();
      expect(log.last.$1, closeTo(1, 1e-9));
      expect(log.last.$2, 0);

      await finger.moveTo(center + Offset(-travel, 0));
      await tester.pump();
      expect(log.last.$1, 0);
      expect(log.last.$2, closeTo(1, 1e-9));

      // Far outside the stick: still full, not more.
      await finger.moveTo(center + Offset(travel * 4, 0));
      await tester.pump();
      expect(log.last.$1, 0);
      expect(log.last.$2, closeTo(-1, 1e-9));

      // Half way back and half way right.
      await finger.moveTo(center + Offset(travel * 0.56, travel * 0.56));
      await tester.pump();
      expect(log.last.$1, closeTo(-0.5, 1e-6));
      expect(log.last.$2, closeTo(-0.5, 1e-6));

      expect(log.releases, 0);
      await finger.up();
      await tester.pump();
      expect(log.releases, 1);

      final reported = log.changes.length;
      await tester.pump(const Duration(seconds: 1));
      expect(log.changes, hasLength(reported), reason: 'nothing is reported after the release');
      expect(log.releases, 1);
    });

    testWidgets('a touch on the rim counts at once (no need to start in the middle)', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log));
      final center = tester.getCenter(find.byType(Joystick));

      final finger = await tester.startGesture(center + const Offset(0, -95));
      await tester.pump();
      expect(log.changes, hasLength(1));
      expect(log.last.$1, closeTo(1, 1e-9));
      await finger.up();
      await tester.pump();
      expect(log.releases, 1);
    });

    testWidgets('inside a scrolling panel the stick wins the finger', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log, scrolling: true));
      final stick = find.byType(Joystick);
      final before = tester.getCenter(stick);

      final finger = await tester.startGesture(before);
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -30));
      await tester.pump();

      expect(tester.getCenter(stick), before, reason: 'the list did not scroll');
      expect(log.last.$1, greaterThan(0.9));
      await finger.up();
      await tester.pump();
      expect(log.releases, 1);
    });

    testWidgets('a second finger does not steer', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log));
      final center = tester.getCenter(find.byType(Joystick));
      final travel = Joystick.travelFor(200);

      final first = await tester.startGesture(center + Offset(0, -travel), pointer: 1);
      await tester.pump();
      final second = await tester.startGesture(center + Offset(0, travel), pointer: 2);
      await second.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(log.last.$1, closeTo(1, 1e-9), reason: 'still forward');

      await second.up();
      await tester.pump();
      expect(log.releases, 0, reason: 'the steering finger is still down');
      await first.up();
      await tester.pump();
      expect(log.releases, 1);
    });

    testWidgets('is released when it goes away while held', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log));
      final center = tester.getCenter(find.byType(Joystick));
      final finger = await tester.startGesture(center + const Offset(0, -50));
      await tester.pump();
      expect(log.releases, 0);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
      expect(log.releases, 1);
      await finger.up();
      await tester.pump();
      expect(log.releases, 1);
    });

    testWidgets('is released when it is switched off while held', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log));
      final center = tester.getCenter(find.byType(Joystick));
      final finger = await tester.startGesture(center + const Offset(0, -50));
      await tester.pump();

      await tester.pumpWidget(_host(log, enabled: false));
      await tester.pump();
      expect(log.releases, 1);
      await finger.up();
      await tester.pump();
      expect(log.releases, 1);
    });

    testWidgets('switched off: touching it does nothing', (tester) async {
      final log = _Log();
      await tester.pumpWidget(_host(log, enabled: false));
      final center = tester.getCenter(find.byType(Joystick));
      final finger = await tester.startGesture(center + const Offset(0, -50));
      await finger.moveBy(const Offset(20, 0));
      await finger.up();
      await tester.pump();
      expect(log.changes, isEmpty);
      expect(log.releases, 0);
    });
  });

  group('driving from the screen', () {
    setUpAll(loadAppFonts);

    /// Lets [seconds] pass in steps of 10 ms.
    Future<void> elapse(WidgetTester tester, double seconds) async {
      for (var i = 0; i < (seconds * 100).round(); i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    testWidgets('a held stick sends about ten Drive commands a second, then one zero', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      final stick = find.byType(Joystick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);
      expect(spy.of('drive'), isEmpty);

      // Full speed ahead for two seconds, let go between two commands.
      final finger = await tester.startGesture(tester.getCenter(stick) + Offset(0, -travel));
      await elapse(tester, 2.05);
      final held = spy.of('drive');
      expect(held.length, inInclusiveRange(20, 22), reason: 'one at once, then one every 100 ms');
      for (final c in held) {
        expect(c.args[0], closeTo(1, 1e-9));
        expect(c.args[1], 0);
        expect(c.args[2], 0.5, reason: 'the speed slider starts at 50%');
      }

      await finger.up();
      await elapse(tester, 2);
      final all = spy.of('drive');
      expect(all, hasLength(held.length + 1), reason: 'exactly one more command after the release');
      expect(all.last.args[0], 0);
      expect(all.last.args[1], 0);
      await closeApp(tester);
    });

    testWidgets('let go while a command is still under way: the last word is "stop"', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      final stick = find.byType(Joystick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);

      // The release comes in the same moment as a command (answers take 20 ms).
      final finger = await tester.startGesture(tester.getCenter(stick) + Offset(0, -travel));
      await elapse(tester, 1);
      final held = spy.of('drive').length;
      await finger.up();
      await elapse(tester, 2);

      final after = spy.of('drive').sublist(held);
      // The zero of the release, and a second one behind the command that
      // was under way, in case the two overtake each other on the network.
      expect(after.length, inInclusiveRange(1, 2));
      expect(after.every((c) => c.args[0] == 0.0 && c.args[1] == 0.0), isTrue);
      await closeApp(tester);
    });

    testWidgets('the newest stick position is what is sent', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      final stick = find.byType(Joystick);
      final center = tester.getCenter(stick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);

      final finger = await tester.startGesture(center + Offset(0, -travel));
      await elapse(tester, 0.35);
      await finger.moveTo(center + Offset(-travel, 0)); // now: turn left on the spot
      await elapse(tester, 0.5);
      final last = spy.of('drive').last;
      expect(last.args[0], 0);
      expect(last.args[1], closeTo(1, 1e-9));
      await finger.up();
      await elapse(tester, 0.3);
      await closeApp(tester);
    });

    testWidgets('only resting a finger on the middle sends nothing', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      final finger = await tester.startGesture(tester.getCenter(find.byType(Joystick)));
      await elapse(tester, 1);
      await finger.up();
      await elapse(tester, 0.5);
      expect(spy.of('drive'), isEmpty);
      await closeApp(tester);
    });

    testWidgets('the speed slider sets speed_scale of the commands', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive);
      expect(find.text('50%'), findsOneWidget);

      // All the way to the right: 100%.
      await tester.drag(find.byType(Slider), const Offset(600, 0));
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);

      final stick = find.byType(Joystick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);
      final finger = await tester.startGesture(tester.getCenter(stick) + Offset(0, travel));
      await elapse(tester, 0.3);
      await finger.up();
      await elapse(tester, 0.3);

      final first = spy.of('drive').first;
      expect(first.args[0], closeTo(-1, 1e-9));
      expect(first.args[2], 1.0);
      await closeApp(tester);
    });

    testWidgets('the robot of the demo really moves', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake, route: Routes.drive);
      final start = fake.robotPose;
      final stick = find.byType(Joystick);
      final travel = Joystick.travelFor(tester.getSize(stick).width);

      // Backwards: the demo robot starts on its charger, facing the wall.
      final finger = await tester.startGesture(tester.getCenter(stick) + Offset(0, travel));
      await elapse(tester, 2);
      await finger.up();
      await elapse(tester, 1);

      expect((fake.robotPose.position - start.position).length, greaterThan(0.1));
      final rest = fake.robotPose;
      await elapse(tester, 1);
      expect(
        (fake.robotPose.position - rest.position).length,
        lessThan(1e-6),
        reason: 'it stands still after the release',
      );
      await closeApp(tester);
    });

    testWidgets('arrow keys and W A S D drive while they are held', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: desktop);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await elapse(tester, 1);
      final forward = spy.of('drive');
      expect(forward.length, inInclusiveRange(10, 11));
      expect(forward.every((c) => c.args[0] == 1.0 && c.args[1] == 0.0), isTrue);

      // A second key at the same time: forward and to the left.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args.sublist(0, 2), [1.0, 1.0]);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      await elapse(tester, 0.3);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 1.0]);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      await elapse(tester, 0.1);
      final count = spy.of('drive').length;
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      await elapse(tester, 1);
      expect(spy.of('drive'), hasLength(count), reason: 'nothing more after the keys are up');

      // S is back, D is a right turn.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      await elapse(tester, 0.2);
      expect(spy.of('drive').last.args.sublist(0, 2), [-1.0, -1.0]);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
      await elapse(tester, 0.2);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      await closeApp(tester);
    });

    testWidgets('leaving the screen while a key is held stops the robot', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.drive, size: desktop);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await elapse(tester, 0.5);
      expect(spy.of('drive').last.args[0], 1.0);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await elapse(tester, 0.5);
      expect(spy.of('drive').last.args.sublist(0, 2), [0.0, 0.0]);
      final count = spy.of('drive').length;
      await elapse(tester, 1);
      expect(spy.of('drive'), hasLength(count));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      await closeApp(tester);
    });
  });
}
