// Tests for the logic of the map view that needs no widgets: what the view
// shows by itself (whole map, robot, where the user left it), the handles of
// a selected place, choosing a position with a heading, the colours of the
// map picture, and which live map belongs to which mode.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Offset, Size;

import 'package:brickpi_nav_app/src/api/pb_ext.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/map_paint.dart';
import 'package:brickpi_nav_app/src/map/map_raster.dart';
import 'package:brickpi_nav_app/src/map/map_view.dart';
import 'package:brickpi_nav_app/src/map/place_handles.dart';
import 'package:brickpi_nav_app/src/map/pose_picker.dart';
import 'package:brickpi_nav_app/src/state/shown_map.dart';
import 'package:flutter_test/flutter_test.dart';

const _eps = 1e-6;

void _expectOffset(Offset actual, Offset expected, [double eps = _eps]) {
  expect(actual.dx, closeTo(expected.dx, eps), reason: 'dx of $actual, expected $expected');
  expect(actual.dy, closeTo(expected.dy, eps), reason: 'dy of $actual, expected $expected');
}

void _expectPoint(MapPoint actual, MapPoint expected, [double eps = _eps]) {
  expect(actual.x, closeTo(expected.x, eps), reason: 'x of $actual, expected $expected');
  expect(actual.y, closeTo(expected.y, eps), reason: 'y of $actual, expected $expected');
}

double _deg(double d) => d * math.pi / 180;

/// A finger at [screen] on a map shown with [t].
MapHit _hitAt(ViewTransform t, Offset screen) => MapHit(screen: screen, map: t.toMap(screen), transform: t);

/// A finger on the map point [p].
MapHit _hitOn(ViewTransform t, MapPoint p) => _hitAt(t, t.toScreen(p));

void main() {
  group('what the map view shows by itself', () {
    const viewport = Size(400, 300);
    // A map of 8 m x 4 m whose lower-left corner is not the map origin.
    const bounds = MapRect(-3, -1, 5, 3);

    late MapViewController c;
    late int notified;

    setUp(() {
      c = MapViewController();
      notified = 0;
      c.addListener(() => notified++);
    });
    tearDown(() => c.dispose());

    Offset center() => viewport.center(Offset.zero);

    test('at first the whole map is shown, centred, inside the padding', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      expect(c.follow.value, MapFollow.fit);
      final t = c.transform;
      // 8 m have to fit into 400 - 2 * 20 pixels: 45 pixels per metre.
      expect(t.scale, closeTo(45, _eps));
      _expectOffset(t.toScreen(const MapPoint(1, 1)), center());
      final lowerLeft = t.toScreen(const MapPoint(-3, -1));
      final upperRight = t.toScreen(const MapPoint(5, 3));
      expect(lowerLeft.dx, closeTo(MapViewController.fitPadding, _eps));
      expect(upperRight.dx, closeTo(400 - MapViewController.fitPadding, _eps));
      // y points up on a map and down on a screen.
      expect(lowerLeft.dy, greaterThan(upperRight.dy));
      expect(upperRight.dy, greaterThanOrEqualTo(MapViewController.fitPadding));
    });

    test('without a map a room-sized area around the origin is shown', () {
      c.setViewport(viewport);
      _expectOffset(c.transform.toScreen(const MapPoint(0, 0)), center());
      // 6 m into 300 - 40 pixels.
      expect(c.transform.scale, closeTo(260 / 6, _eps));
    });

    test('a map that grows stays in view as a whole', () {
      c.setViewport(viewport);
      c.setContentBounds(const MapRect(-1, -1, 1, 1));
      final before = c.transform;
      final count = notified;
      c.setContentBounds(bounds);
      expect(c.transform, isNot(before));
      expect(notified, count + 1);
      expect(c.transform.scale, closeTo(45, _eps));
      // The same area again: nothing to do.
      c.setContentBounds(bounds);
      expect(notified, count + 1);
    });

    test('turning the device keeps showing the whole map', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      c.setViewport(const Size(300, 500));
      // Now the width decides: 8 m into 300 - 40 pixels.
      expect(c.transform.scale, closeTo(260 / 8, _eps));
      _expectOffset(c.transform.toScreen(const MapPoint(1, 1)), const Offset(150, 250));
      expect(c.follow.value, MapFollow.fit);
    });

    test('a drag moves the map and ends the automatic view', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      final before = c.transform.toScreen(const MapPoint(0, 0));
      final count = notified;
      c.panBy(const Offset(30, -12));
      expect(c.follow.value, MapFollow.free);
      _expectOffset(c.transform.toScreen(const MapPoint(0, 0)), before + const Offset(30, -12));
      expect(notified, count + 1);

      // From now on a growing map does not move the view any more.
      final t = c.transform;
      c.setContentBounds(const MapRect(-6, -6, 6, 6));
      expect(c.transform, t);
      expect(notified, count + 1);
    });

    test('zooming keeps the point under the finger and ends the automatic view', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      const finger = Offset(90, 210);
      final under = c.transform.toMap(finger);
      c.zoomAt(finger, 2);
      expect(c.transform.scale, closeTo(90, _eps));
      _expectPoint(c.transform.toMap(finger), under);
      expect(c.follow.value, MapFollow.free);
    });

    test('the + and - buttons zoom around the middle', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      final middle = c.transform.toMap(center());
      c.zoomBy(1.5);
      _expectPoint(c.transform.toMap(center()), middle);
      c.zoomBy(1 / 1.5);
      expect(c.transform.scale, closeTo(45, _eps));
    });

    test('"show everything" comes back from anywhere', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      final fitted = c.transform;
      c.panBy(const Offset(200, 90));
      c.zoomAt(const Offset(10, 10), 3);
      c.fitAll();
      expect(c.follow.value, MapFollow.fit);
      expect(c.transform.scale, closeTo(fitted.scale, _eps));
      _expectOffset(c.transform.origin, fitted.origin);
    });

    test('"back to the robot" needs a known position', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      expect(c.hasRobot, isFalse);
      expect(c.followRobot(), isFalse);
      expect(c.follow.value, MapFollow.fit);
      c.setRobot(const MapPoint(2, 0.5));
      expect(c.hasRobot, isTrue);
      // Knowing the position alone does not move the view.
      expect(c.follow.value, MapFollow.fit);
      expect(c.followRobot(), isTrue);
      expect(c.follow.value, MapFollow.robot);
      _expectOffset(c.transform.toScreen(const MapPoint(2, 0.5)), center());
    });

    test('"back to the robot" zooms in when the map is shown very small', () {
      c.setContentBounds(const MapRect(-20, -20, 20, 20));
      c.setViewport(viewport);
      expect(c.transform.scale, lessThan(MapViewController.minFollowScale));
      c.setRobot(const MapPoint(4, -3));
      c.followRobot();
      expect(c.transform.scale, MapViewController.minFollowScale);
      _expectOffset(c.transform.toScreen(const MapPoint(4, -3)), center());

      // A closer zoom chosen by the user is kept.
      c.zoomBy(3);
      c.panBy(const Offset(50, 0));
      c.followRobot();
      expect(c.transform.scale, closeTo(MapViewController.minFollowScale * 3, _eps));
    });

    test('the robot stays in the middle while it moves, until the user drags', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      c.setRobot(const MapPoint(0, 0));
      c.followRobot();
      final count = notified;
      c.setRobot(const MapPoint(0.4, 0.2));
      _expectOffset(c.transform.toScreen(const MapPoint(0.4, 0.2)), center());
      expect(notified, count + 1);
      // Standing still does not repaint.
      c.setRobot(const MapPoint(0.4, 0.2));
      expect(notified, count + 1);

      // Zooming keeps the robot in the middle and keeps following.
      c.zoomAt(const Offset(20, 20), 2);
      expect(c.follow.value, MapFollow.robot);
      _expectOffset(c.transform.toScreen(const MapPoint(0.4, 0.2)), center());

      c.panBy(const Offset(-80, 0));
      expect(c.follow.value, MapFollow.free);
      final t = c.transform;
      c.setRobot(const MapPoint(1.5, 1.0));
      expect(c.transform, t);
    });

    test('a resized view keeps the robot, or what was in the middle, in the middle', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      c.setRobot(const MapPoint(2, 2));
      c.followRobot();
      c.setViewport(const Size(600, 200));
      _expectOffset(c.transform.toScreen(const MapPoint(2, 2)), const Offset(300, 100));

      c.panBy(const Offset(40, 10));
      final middle = c.transform.toMap(const Offset(300, 100));
      c.setViewport(const Size(500, 320));
      _expectPoint(c.transform.toMap(const Offset(250, 160)), middle);
    });

    test('a robot whose position gets lost no longer moves the view', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      c.setRobot(const MapPoint(1, 1));
      c.followRobot();
      final t = c.transform;
      c.setRobot(null);
      expect(c.hasRobot, isFalse);
      expect(c.transform, t);
      expect(c.followRobot(), isFalse);
    });

    test('reveal leaves a visible point alone and brings a hidden one in', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      c.zoomBy(4); // 180 pixels per metre: only about 2.2 m x 1.7 m are visible
      c.centerOn(const MapPoint(0, 0));
      final t = c.transform;
      final count = notified;

      // 0.5 m right of the middle is 90 pixels away: visible.
      c.reveal(const MapPoint(0.5, 0.2));
      expect(c.transform, t);
      expect(notified, count);

      // Close to the edge (inside the margin) counts as hidden.
      final nearEdge = t.toMap(const Offset(390, 150));
      c.reveal(nearEdge);
      _expectOffset(c.transform.toScreen(nearEdge), center());
      expect(c.transform.scale, t.scale);
      expect(notified, count + 1);

      // Far outside.
      c.reveal(const MapPoint(4.5, 2.5));
      _expectOffset(c.transform.toScreen(const MapPoint(4.5, 2.5)), center());
      expect(c.follow.value, MapFollow.free);
    });

    test('reveal with a tiny view still accepts its middle', () {
      c.setViewport(const Size(80, 60));
      c.centerOn(const MapPoint(1, 1));
      final t = c.transform;
      // The margin shrinks to a quarter of the short side.
      c.reveal(const MapPoint(1, 1));
      expect(c.transform, t);
    });

    test('a handle near the edge is nudged into the view, by no more than needed', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      final t = c.transform;
      final count = notified;

      // Well inside, and exactly on the margin: nothing moves, nobody is
      // told, the view keeps showing the whole map.
      expect(c.nudgeIntoView(const Offset(200, 150)), isFalse);
      expect(c.nudgeIntoView(const Offset(30, 30)), isFalse);
      expect(c.transform, t);
      expect(notified, count);
      expect(c.follow.value, MapFollow.fit);

      // 18 pixels beyond the left edge and 5 pixels below the top: the
      // picture moves right by 48 and down by 25, and the point is then 30
      // pixels inside.
      final p = t.toMap(const Offset(-18, 5));
      expect(c.nudgeIntoView(const Offset(-18, 5)), isTrue);
      _expectOffset(c.transform.toScreen(p), const Offset(30, 30));
      _expectOffset(c.transform.origin - t.origin, const Offset(48, 25));
      expect(c.transform.scale, t.scale);
      expect(c.follow.value, MapFollow.free, reason: 'like a drag of the user: the map stays where it was put');
      expect(notified, count + 1);

      // The right and the bottom edge, with a margin of the caller's choice.
      final at = Offset(viewport.width + 4, viewport.height - 3);
      final q = c.transform.toMap(at);
      expect(c.nudgeIntoView(at, margin: 10), isTrue);
      _expectOffset(c.transform.toScreen(q), Offset(viewport.width - 10, viewport.height - 10));
      expect(notified, count + 2);
    });

    test('a nudge can be taken back: the view does again what it did before', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      final fitted = c.transform;

      // Nothing to take back: nothing happens.
      var count = notified;
      c.undoNudge();
      expect(c.transform, fitted);
      expect(notified, count);

      // From "whole map", twice in a row (the handle was turned again).
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      expect(c.nudgeIntoView(const Offset(200, -6)), isTrue);
      expect(c.follow.value, MapFollow.free);
      c.undoNudge();
      expect(c.follow.value, MapFollow.fit);
      expect(c.transform, fitted);
      // Taken back once: a second call changes nothing.
      count = notified;
      c.undoNudge();
      expect(notified, count);

      // From "follow the robot".
      c.setRobot(const MapPoint(0.4, 0.2));
      expect(c.followRobot(), isTrue);
      final following = c.transform;
      expect(c.nudgeIntoView(const Offset(390, 150)), isTrue);
      c.setRobot(const MapPoint(0.5, 0.2));
      expect(c.transform, following.panned(const Offset(-20, 0)), reason: 'not following while nudged');
      c.undoNudge();
      expect(c.follow.value, MapFollow.robot);
      _expectOffset(c.transform.toScreen(const MapPoint(0.5, 0.2)), center());
    });

    test('a map the user has moved is not taken back', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);

      // Moved after the nudge.
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      c.panBy(const Offset(5, 0));
      var t = c.transform;
      c.undoNudge();
      expect(c.follow.value, MapFollow.free);
      expect(c.transform, t);

      // Moved before the nudge: it was the user's view already.
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      t = c.transform;
      c.undoNudge();
      expect(c.follow.value, MapFollow.free);
      expect(c.transform, t);

      // Zoomed between two nudges: only the user's view is remembered.
      c.fitAll();
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      c.zoomBy(1.5);
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      t = c.transform;
      c.undoNudge();
      expect(c.follow.value, MapFollow.free);
      expect(c.transform, t);
    });

    test('a nudge is still taken back after the view changed its size', () {
      c.setContentBounds(bounds);
      c.setViewport(viewport);
      expect(c.nudgeIntoView(const Offset(-18, 150)), isTrue);
      // A hint above the map went away: the view is 40 pixels taller.
      c.setViewport(Size(viewport.width, viewport.height + 40));
      c.undoNudge();
      expect(c.follow.value, MapFollow.fit);
      expect(c.transform, ViewTransform.fit(bounds, Size(viewport.width, viewport.height + 40), padding: 20));
    });

    test('nudging in a tiny view takes a quarter of its short side as the margin', () {
      c.setViewport(const Size(80, 60));
      final t = c.transform;
      expect(c.nudgeIntoView(const Offset(40, 30)), isFalse);
      expect(c.nudgeIntoView(const Offset(5, 30)), isTrue);
      _expectOffset(c.transform.origin - t.origin, const Offset(10, 0));
    });

    test('before the view is laid out nothing happens', () {
      c.setContentBounds(bounds);
      c.setRobot(const MapPoint(1, 1));
      expect(c.followRobot(), isFalse);
      c.centerOn(const MapPoint(1, 1));
      c.reveal(const MapPoint(1, 1));
      expect(c.nudgeIntoView(const Offset(-5, -5)), isFalse);
      expect(c.transform, ViewTransform.identity);
      expect(notified, 0);
    });
  });

  group('handles of a selected place', () {
    // 100 pixels per metre; map (0, 0) is at screen (200, 300).
    const t = ViewTransform(scale: 100, origin: Offset(200, 300));

    pb.Place sofa({double yaw = 0}) => pb.Place(
      id: 'sofa',
      name: 'ソファ',
      kind: pb.PlaceKind.PLACE_FURNITURE,
      pose: pb.Pose2D(x: 1, y: 1, yaw: yaw),
      sizeX: 0.8, // depth (front to back)
      sizeY: 1.6, // width
    );

    pb.Place spot({double yaw = 0}) => pb.Place(
      id: 'door',
      name: 'ドアの前',
      kind: pb.PlaceKind.PLACE_WAYPOINT,
      pose: pb.Pose2D(x: 1, y: 1, yaw: yaw),
    );

    PlaceHandles handles(pb.Place p) => PlaceHandles(p, t, approachClearance: 0.3);

    test('a spot has its knob at the tip of the heading arrow', () {
      final h = handles(spot());
      _expectOffset(h.knobBase, const Offset(300, 200));
      _expectOffset(h.knob, const Offset(300 + PlaceHandles.spotKnobDistance, 200));
      // Heading up on the map (+y) is up on the screen (-y).
      final up = handles(spot(yaw: math.pi / 2));
      _expectOffset(up.knob, const Offset(300, 200 - PlaceHandles.spotKnobDistance));
    });

    test('a rectangle has its knob behind its back edge', () {
      final h = handles(sofa());
      // Facing +x: the back edge is 0.4 m to the left of the centre.
      _expectOffset(h.knobBase, const Offset(260, 200));
      _expectOffset(h.knob, const Offset(260 - PlaceHandles.rectKnobDistance, 200));

      final up = handles(sofa(yaw: math.pi / 2));
      // Facing up: the back edge is below the centre on the screen.
      _expectOffset(up.knobBase, const Offset(300, 240));
      _expectOffset(up.knob, const Offset(300, 240 + PlaceHandles.rectKnobDistance));
    });

    test('the knob stays clear of the stopping spot in front of furniture', () {
      for (final yaw in [0.0, 0.7, math.pi / 2, -2.2, math.pi]) {
        final h = handles(sofa(yaw: yaw));
        final approach = t.toScreen(h.approach.position);
        expect((h.knob - approach).distance, greaterThan(PlaceHandles.knobReach + PlaceHandles.spotReach));
        // The stopping spot is in front, the knob behind: opposite sides.
        final centre = t.toScreen(const MapPoint(1, 1));
        final a = approach - centre;
        final k = h.knob - centre;
        expect(a.dx * k.dx + a.dy * k.dy, lessThan(0));
      }
    });

    test('dragging the knob turns a spot towards the finger', () {
      final h = handles(spot());
      // Right of the place: heading 0. Above it: +90 degrees.
      expect(h.yawForKnobAt(const Offset(360, 200)), closeTo(0, _eps));
      expect(h.yawForKnobAt(const Offset(300, 120)), closeTo(math.pi / 2, _eps));
      expect(h.yawForKnobAt(const Offset(240, 260)), closeTo(_deg(-135), _eps));
      // The knob of the current heading gives the current heading back.
      for (final yaw in [0.3, -1.2, 2.9]) {
        final g = handles(spot(yaw: yaw));
        expect(g.yawForKnobAt(g.knob), closeTo(yaw, _eps));
      }
    });

    test('dragging the knob turns a rectangle so that its back follows the finger', () {
      final h = handles(sofa());
      // The finger left of the centre: the back is left, so it faces right.
      expect(h.yawForKnobAt(const Offset(200, 200)), closeTo(0, _eps));
      // The finger below the centre: it faces up.
      expect(h.yawForKnobAt(const Offset(300, 290)), closeTo(math.pi / 2, _eps));
      // The finger right of the centre: it faces left (pi, never -pi).
      expect(h.yawForKnobAt(const Offset(390, 200)), closeTo(math.pi, _eps));
      for (final yaw in [0.3, -1.2, 2.9, math.pi / 2]) {
        final g = handles(sofa(yaw: yaw));
        expect(normalizeAngle(g.yawForKnobAt(g.knob)! - yaw).abs(), lessThan(_eps));
      }
    });

    test('a finger on the middle of the place says nothing about the heading', () {
      expect(handles(spot()).yawForKnobAt(const Offset(303, 204)), isNull);
      expect(handles(sofa()).yawForKnobAt(const Offset(300, 200)), isNull);
      expect(handles(spot()).yawForKnobAt(const Offset(309, 200)), isNotNull);
    });

    test('corners of a rectangle on the screen', () {
      final h = handles(sofa());
      // Order as in rectCorners: front-left, front-right, back-right, back-left.
      // Facing +x, "left" is +y on the map, which is up on the screen.
      final c = h.corners;
      _expectOffset(c[0], const Offset(340, 120));
      _expectOffset(c[1], const Offset(340, 280));
      _expectOffset(c[2], const Offset(260, 280));
      _expectOffset(c[3], const Offset(260, 120));
    });

    test('what a finger grabs on a rectangle', () {
      final h = handles(sofa());
      expect(h.hitTest(_hitAt(t, h.knob))!.kind, HandleKind.rotate);
      expect(h.hitTest(_hitAt(t, h.knob + const Offset(-10, 12)))!.kind, HandleKind.rotate);

      final frontLeft = h.hitTest(_hitAt(t, const Offset(343, 118)))!;
      expect(frontLeft.kind, HandleKind.corner);
      expect((frontLeft.signX, frontLeft.signY), (1, 1));
      final backRight = h.hitTest(_hitAt(t, const Offset(258, 283)))!;
      expect(backRight.kind, HandleKind.corner);
      expect((backRight.signX, backRight.signY), (-1, -1));
      final frontRight = h.hitTest(_hitAt(t, const Offset(340, 280)))!;
      expect((frontRight.signX, frontRight.signY), (1, -1));
      final backLeft = h.hitTest(_hitAt(t, const Offset(260, 120)))!;
      expect((backLeft.signX, backLeft.signY), (-1, 1));

      // The middle moves it.
      expect(h.hitTest(_hitOn(t, const MapPoint(1, 1)))!.kind, HandleKind.body);
      expect(h.hitTest(_hitOn(t, const MapPoint(1.2, 0.6)))!.kind, HandleKind.body);

      // The stopping spot in front of it (default: clearance in front of the
      // front edge).
      final approach = h.approach;
      _expectPoint(approach.position, const MapPoint(1.7, 1));
      expect(h.hitTest(_hitOn(t, approach.position))!.kind, HandleKind.approach);

      // Somewhere else: the map.
      expect(h.hitTest(_hitOn(t, const MapPoint(3, 3))), isNull);
      expect(h.hitTest(_hitOn(t, const MapPoint(1, 2.2))), isNull);
    });

    test('a hand-picked stopping spot is the one that can be grabbed', () {
      final p = sofa()
        ..hasApproach = true
        ..approachPose = pb.Pose2D(x: 2.2, y: 1.6, yaw: 3.0);
      final h = handles(p);
      _expectPoint(h.approach.position, const MapPoint(2.2, 1.6));
      expect(h.approach.yaw, closeTo(3.0, _eps));
      expect(h.hitTest(_hitOn(t, const MapPoint(2.2, 1.6)))!.kind, HandleKind.approach);
      // The default spot is no longer a handle.
      expect(h.hitTest(_hitOn(t, const MapPoint(1.75, 1))), isNull);
    });

    test('a no-go area has no stopping spot', () {
      final p = pb.Place(
        id: 'cable',
        kind: pb.PlaceKind.PLACE_NO_GO,
        pose: pb.Pose2D(x: 1, y: 1),
        sizeX: 0.8,
        sizeY: 1.6,
      );
      final h = handles(p);
      expect(h.hasApproach, isFalse);
      expect(h.hitTest(_hitOn(t, const MapPoint(1.7, 1))), isNull);
      expect(h.hitTest(_hitOn(t, const MapPoint(1, 1)))!.kind, HandleKind.body);
    });

    test('what a finger grabs on a spot', () {
      final h = handles(spot(yaw: math.pi / 2));
      expect(h.hitTest(_hitAt(t, h.knob))!.kind, HandleKind.rotate);
      expect(h.hitTest(_hitAt(t, const Offset(310, 190)))!.kind, HandleKind.body);
      expect(h.hitTest(_hitAt(t, const Offset(360, 260))), isNull);
      expect(h.hasApproach, isFalse);
    });

    test('small rectangles get small corners, so the middle can be grabbed', () {
      // 20 cm x 20 cm at 100 pixels per metre: 20 pixels.
      final small = pb.Place(
        id: 'plant',
        kind: pb.PlaceKind.PLACE_NO_GO,
        pose: pb.Pose2D(x: 1, y: 1),
        sizeX: 0.2,
        sizeY: 0.2,
      );
      final h = handles(small);
      expect(h.cornerReach, 10);
      expect(h.cornerSize, 9);
      expect(h.hitTest(_hitOn(t, const MapPoint(1, 1)))!.kind, HandleKind.body);
      final big = handles(sofa());
      expect(big.cornerReach, 24);
      expect(big.cornerSize, 16);
    });
  });

  group('moving a place', () {
    test('position and heading are set', () {
      final p = pb.Place(kind: pb.PlaceKind.PLACE_WAYPOINT, pose: pb.Pose2D(x: 1, y: 2, yaw: 0.5));
      setPlacePose(p, const MapPose(-0.5, 3, 1.5));
      expect(p.pose.x, -0.5);
      expect(p.pose.y, 3);
      expect(p.pose.yaw, 1.5);
      expect(p.hasApproach, isFalse);
    });

    test('a hand-picked stopping spot moves along', () {
      final p = pb.Place(
        kind: pb.PlaceKind.PLACE_FURNITURE,
        pose: pb.Pose2D(x: 1, y: 1),
        sizeX: 0.8,
        sizeY: 1.6,
        hasApproach: true,
      )..approachPose = pb.Pose2D(x: 1.9, y: 1.2, yaw: math.pi);
      setPlacePose(p, const MapPose(3, -1, 0));
      _expectPoint(p.approachPose.point, const MapPoint(3.9, -0.8));
      expect(p.approachPose.yaw, closeTo(math.pi, _eps));
    });

    test('a hand-picked stopping spot turns with the furniture', () {
      final p = pb.Place(
        kind: pb.PlaceKind.PLACE_FURNITURE,
        pose: pb.Pose2D(x: 1, y: 1),
        sizeX: 0.8,
        sizeY: 1.6,
        hasApproach: true,
      )..approachPose = pb.Pose2D(x: 2, y: 1, yaw: math.pi); // 1 m in front, facing it
      // A quarter turn to the left: the spot is now 1 m "above" on the map
      // and still faces the furniture.
      setPlacePose(p, const MapPose(1, 1, math.pi / 2));
      _expectPoint(p.approachPose.point, const MapPoint(1, 2));
      expect(normalizeAngle(p.approachPose.yaw - (-math.pi / 2)).abs(), lessThan(_eps));
      // Turned and moved at once.
      setPlacePose(p, const MapPose(0, 0, math.pi));
      _expectPoint(p.approachPose.point, const MapPoint(-1, 0));
      expect(normalizeAngle(p.approachPose.yaw).abs(), lessThan(_eps));
    });
  });

  group('choosing a position with a heading', () {
    const t = ViewTransform(scale: 100, origin: Offset(200, 300));

    late PosePicker picker;
    late int notified;

    setUp(() {
      picker = PosePicker();
      notified = 0;
      picker.addListener(() => notified++);
    });
    tearDown(() => picker.dispose());

    test('a tap sets the position, heading up on the screen', () {
      expect(picker.pose, isNull);
      expect(picker.knobPosition(t), isNull);
      picker.onTap(_hitOn(t, const MapPoint(1.2, 0.7)));
      _expectPoint(picker.pose!.position, const MapPoint(1.2, 0.7));
      expect(picker.pose!.yaw, PosePicker.defaultYaw);
      expect(picker.headingTouched, isFalse);
      expect(notified, 1);
      // The knob is straight above the position.
      final at = t.toScreen(const MapPoint(1.2, 0.7));
      _expectOffset(picker.knobPosition(t)!, at + const Offset(0, -PosePicker.arrowLength));
    });

    test('dragging the knob turns the heading; another tap keeps it', () {
      picker.onTap(_hitOn(t, const MapPoint(1, 1)));
      final drag = picker.onDragStart(_hitAt(t, picker.knobPosition(t)! + const Offset(6, 4)));
      expect(drag, isNotNull);
      // To the right of the position: heading 0.
      drag!.onUpdate(_hitAt(t, const Offset(380, 200)));
      expect(picker.pose!.yaw, closeTo(0, _eps));
      expect(picker.headingTouched, isTrue);
      // Down-left on the screen: -135 degrees.
      drag.onUpdate(_hitAt(t, const Offset(250, 250)));
      expect(picker.pose!.yaw, closeTo(_deg(-135), _eps));
      // Too close to the middle to mean a direction: ignored.
      drag.onUpdate(_hitAt(t, const Offset(302, 203)));
      expect(picker.pose!.yaw, closeTo(_deg(-135), _eps));
      _expectPoint(picker.pose!.position, const MapPoint(1, 1));

      picker.onTap(_hitOn(t, const MapPoint(2, 0.5)));
      _expectPoint(picker.pose!.position, const MapPoint(2, 0.5));
      expect(picker.pose!.yaw, closeTo(_deg(-135), _eps));
      expect(picker.headingTouched, isTrue);
    });

    test('dragging the robot moves it without a jump', () {
      picker.set(const MapPose(1, 1, 0.4));
      // Grabbed 10 pixels beside its middle.
      final drag = picker.onDragStart(_hitAt(t, const Offset(310, 195)));
      expect(drag, isNotNull);
      drag!.onUpdate(_hitAt(t, const Offset(310, 195)));
      _expectPoint(picker.pose!.position, const MapPoint(1, 1));
      drag.onUpdate(_hitAt(t, const Offset(360, 145)));
      _expectPoint(picker.pose!.position, const MapPoint(1.5, 1.5));
      expect(picker.pose!.yaw, 0.4);
      expect(picker.headingTouched, isFalse);
    });

    test('the screen is told when the pose has been put down, not while it is dragged', () {
      var settled = 0;
      picker.onSettled = () => settled++;
      picker.onTap(_hitOn(t, const MapPoint(1, 1)));
      expect(settled, 1);

      final turn = picker.onDragStart(_hitAt(t, picker.knobPosition(t)!))!;
      turn.onUpdate(_hitAt(t, const Offset(380, 200)));
      turn.onUpdate(_hitAt(t, const Offset(250, 250)));
      expect(settled, 1);
      turn.onEnd!();
      expect(settled, 2);

      final move = picker.onDragStart(_hitOn(t, picker.pose!.position))!;
      move.onUpdate(_hitAt(t, const Offset(330, 180)));
      expect(settled, 2);
      move.onEnd!();
      expect(settled, 3);

      // Put there by the screen itself, not by a finger: the screen knows.
      picker.set(const MapPose(0, 0, 0));
      picker.clear();
      expect(settled, 3);
    });

    test('a drag somewhere else is left to the map', () {
      expect(picker.onDragStart(_hitAt(t, const Offset(300, 200))), isNull); // nothing chosen yet
      picker.set(const MapPose(1, 1, 0));
      expect(picker.onDragStart(_hitAt(t, const Offset(100, 80))), isNull);
    });

    test('clear forgets position and heading', () {
      picker.set(const MapPose(1, 1, 2), headingTouched: true);
      expect(picker.headingTouched, isTrue);
      final count = notified;
      picker.clear();
      expect(picker.pose, isNull);
      expect(picker.headingTouched, isFalse);
      expect(notified, count + 1);
      picker.clear(); // nothing to forget: nobody is told
      expect(notified, count + 1);
      picker.onTap(_hitOn(t, const MapPoint(0, 0)));
      expect(picker.pose!.yaw, PosePicker.defaultYaw);
    });
  });

  group('colours of the map picture', () {
    List<int> colorOf(Uint8List lut, int grey) => lut.sublist(grey * 4, grey * 4 + 4);
    List<int> rgba(Color c) => [(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round(), (c.a * 255).round()];

    test('floor, wall and not-yet-seen get three clearly different colours', () {
      final lut = buildMapLut();
      expect(lut.length, 256 * 4);
      expect(colorOf(lut, kGreyFree), rgba(MapColors.free));
      expect(colorOf(lut, kGreyWall), rgba(MapColors.wall));
      expect(colorOf(lut, kGreyUnknown), rgba(MapColors.unknown));
      // Not-yet-seen is not just one of the greys between wall and floor:
      // its neighbours in the grey scale look different.
      expect(colorOf(lut, kGreyUnknown - 1), isNot(colorOf(lut, kGreyUnknown)));
      expect(colorOf(lut, kGreyUnknown + 1), isNot(colorOf(lut, kGreyUnknown)));
      // Whiter than white stays white, and everything is opaque.
      expect(colorOf(lut, 255), rgba(MapColors.free));
      for (var v = 0; v < 256; v++) {
        expect(lut[v * 4 + 3], 255);
      }
    });

    test('"probably a wall" is darker the more likely it is', () {
      final lut = buildMapLut();
      int brightness(int grey) => lut[grey * 4] + lut[grey * 4 + 1] + lut[grey * 4 + 2];
      var last = brightness(0);
      for (var v = 1; v <= kGreyFree; v++) {
        if (v == kGreyUnknown) continue;
        expect(brightness(v), greaterThanOrEqualTo(last), reason: 'grey $v');
        last = brightness(v);
      }
      expect(brightness(kGreyFree), greaterThan(brightness(100)));
      expect(brightness(100), greaterThan(brightness(0)));
    });

    test('recolorMap replaces every pixel by the colour of its grey value', () {
      final lut = buildMapLut();
      // Decoded greyscale: R = G = B = grey, A = 255.
      final pixels = Uint8List.fromList([
        for (final g in [kGreyWall, kGreyFree, kGreyUnknown, 100]) ...[g, g, g, 255],
      ]);
      recolorMap(pixels);
      expect(pixels.sublist(0, 4), rgba(MapColors.wall));
      expect(pixels.sublist(4, 8), rgba(MapColors.free));
      expect(pixels.sublist(8, 12), rgba(MapColors.unknown));
      expect(pixels.sublist(12, 16), colorOf(lut, 100));
    });

    test('other colours can be chosen, and a cut-off buffer does no harm', () {
      const red = Color(0xFFFF0000);
      final lut = buildMapLut(unknown: red);
      expect(colorOf(lut, kGreyUnknown), [255, 0, 0, 255]);
      final pixels = Uint8List.fromList([kGreyUnknown, 0, 0, 255, 7, 7]); // one pixel and a half
      recolorMap(pixels, lut);
      expect(pixels, [255, 0, 0, 255, 7, 7]);
    });

    test('the numbers that say where a picture lies are taken over', () {
      final g = geometryOf(pb.MapImage(width: 140, height: 100, resolution: 0.05, originX: -2, originY: -1.5));
      expect(g.width, 140);
      expect(g.height, 100);
      expect(g.resolution, 0.05);
      _expectPoint(MapPoint(g.originX, g.originY), const MapPoint(-2, -1.5));
    });
  });

  group('which live data belongs to the current mode', () {
    final growing = pb.MapImage(building: true, width: 10, height: 10);
    final home = pb.MapImage(name: 'わが家', width: 10, height: 10);
    final upstairs = pb.MapImage(name: '2階', width: 10, height: 10);
    final idle = pb.SystemStatus(mode: pb.Mode.MODE_IDLE);
    final mapping = pb.SystemStatus(mode: pb.Mode.MODE_MAPPING);
    final replay = pb.SystemStatus(mode: pb.Mode.MODE_REPLAY_MAPPING);
    final navigation = pb.SystemStatus(mode: pb.Mode.MODE_NAVIGATION, activeMap: 'わが家');

    test('while a map is made only the growing map is shown', () {
      expect(mapForStatus(mapping, growing), same(growing));
      expect(mapForStatus(replay, growing), same(growing));
      // A saved map that is still around from before is not the new one.
      expect(mapForStatus(mapping, home), isNull);
      expect(mapForStatus(mapping, null), isNull);
    });

    test('in navigation only the map in use is shown', () {
      expect(mapForStatus(navigation, home), same(home));
      expect(mapForStatus(navigation, upstairs), isNull);
      expect(mapForStatus(navigation, growing), isNull);
    });

    test('otherwise no live map is shown', () {
      expect(mapForStatus(idle, home), isNull);
      expect(mapForStatus(idle, growing), isNull);
      expect(mapForStatus(pb.SystemStatus(), home), isNull);
    });

    test('places and routes only of the map in use', () {
      final places = pb.PlaceList(
        mapName: 'わが家',
        places: [
          pb.Place(id: 'a'),
          pb.Place(id: 'b'),
        ],
      );
      final routes = pb.RouteList(
        mapName: 'わが家',
        routes: [pb.Route(id: 'r')],
      );
      expect(placesForStatus(navigation, places).map((p) => p.id), ['a', 'b']);
      expect(routesForStatus(navigation, routes).map((r) => r.id), ['r']);
      // Lists of another map, or left over after navigation has ended.
      final other = pb.SystemStatus(mode: pb.Mode.MODE_NAVIGATION, activeMap: '2階');
      expect(placesForStatus(other, places), isEmpty);
      expect(routesForStatus(other, routes), isEmpty);
      expect(placesForStatus(idle, places), isEmpty);
      expect(routesForStatus(mapping, routes), isEmpty);
      expect(placesForStatus(navigation, null), isEmpty);
      expect(routesForStatus(navigation, null), isEmpty);
    });
  });
}
