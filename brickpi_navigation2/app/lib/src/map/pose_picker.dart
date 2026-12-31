import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../geometry/map_geometry.dart';
import 'map_paint.dart';
import 'map_view.dart';
import 'place_style.dart';

/// Lets the user choose a position and a heading on a map: "the robot is
/// here" and "go there".
///
/// A tap sets the position. The chosen pose is drawn as a pale robot with an
/// arrow; dragging the knob at the tip of the arrow turns the heading and
/// dragging the robot moves it. Every other drag moves the map as usual.
class PosePicker extends ChangeNotifier {
  MapPose? _pose;
  bool _headingTouched = false;

  /// Length of the arrow on the screen, pixels.
  static const double arrowLength = 58;

  /// How close (screen pixels) a finger must be to grab the knob / the robot.
  static const double knobReach = 30;
  static const double bodyReach = 26;

  /// The heading of a freshly tapped pose: up on the screen.
  static const double defaultYaw = math.pi / 2;

  /// Called when the user has put the pose somewhere or has let go of it.
  /// The screen then makes sure that the knob of the arrow is still within
  /// reach (near the edge of the view it would be outside).
  VoidCallback? onSettled;

  MapPose? get pose => _pose;

  /// Whether the user has turned the arrow (otherwise the heading is just
  /// the default and need not be respected).
  bool get headingTouched => _headingTouched;

  void set(MapPose pose, {bool headingTouched = false}) {
    _pose = pose;
    _headingTouched = headingTouched;
    notifyListeners();
  }

  void clear() {
    if (_pose == null && !_headingTouched) return;
    _pose = null;
    _headingTouched = false;
    notifyListeners();
  }

  /// Where the knob of the arrow is on the screen.
  Offset? knobPosition(ViewTransform t) {
    final p = _pose;
    if (p == null) return null;
    return t.toScreen(p.position) + ViewTransform.screenDirection(p.yaw) * arrowLength;
  }

  /// For `MapView.onTap`.
  void onTap(MapHit hit) {
    _pose = MapPose(hit.map.x, hit.map.y, _pose?.yaw ?? defaultYaw);
    notifyListeners();
    onSettled?.call();
  }

  /// For `MapView.onDragStart`.
  MapDrag? onDragStart(MapHit down) {
    final p = _pose;
    if (p == null) return null;
    final knob = knobPosition(down.transform)!;
    if ((down.screen - knob).distance <= knobReach) {
      return MapDrag(
        onUpdate: (hit) {
          final current = _pose;
          if (current == null) return;
          final v = hit.screen - hit.transform.toScreen(current.position);
          if (v.distance < 8) return; // too close to the middle to mean a direction
          _pose = current.withYaw(ViewTransform.yawOfScreenVector(v));
          _headingTouched = true;
          notifyListeners();
        },
        onEnd: () => onSettled?.call(),
      );
    }
    if (down.screenDistanceTo(p.position) <= bodyReach) {
      final grab = p.position - down.map;
      return MapDrag(
        onUpdate: (hit) {
          final current = _pose;
          if (current == null) return;
          _pose = current.withPosition(hit.map + grab);
          notifyListeners();
        },
        onEnd: () => onSettled?.call(),
      );
    }
    return null;
  }

  /// For `MapView.overlay`.
  void paint(Canvas canvas, ViewTransform t, RobotShape shape, {Color color = PlaceColors.selection}) {
    final p = _pose;
    if (p == null) return;
    paintRobot(canvas, t, p, shape, color: color, opacity: 0.6);
    paintArrowHandle(canvas, t.toScreen(p.position), knobPosition(t)!, color: color);
  }
}
