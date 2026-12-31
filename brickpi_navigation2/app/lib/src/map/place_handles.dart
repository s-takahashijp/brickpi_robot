import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import 'map_paint.dart';
import 'place_style.dart';

/// The parts of a selected place that can be grabbed.
enum HandleKind {
  /// The round knob that turns the place.
  rotate,

  /// A corner of a rectangle: changes its size.
  corner,

  /// The spot where the robot stops at a piece of furniture.
  approach,

  /// The place itself: moves it.
  body,
}

class HandleHit {
  const HandleHit(this.kind, {this.signX = 0, this.signY = 0});

  final HandleKind kind;

  /// For [HandleKind.corner]: which corner, in the rectangle's own frame
  /// (+1/+1 = front-left, see `resizeRect`).
  final int signX;
  final int signY;
}

/// Where the handles of the selected [place] are on the screen, which of them
/// a finger hits, and how they are drawn.
class PlaceHandles {
  PlaceHandles(this.place, this.transform, {required this.approachClearance});

  final pb.Place place;
  final ViewTransform transform;

  /// Distance between the front edge of furniture and the robot's origin at
  /// the default stopping spot (a hint; the server decides the real one).
  final double approachClearance;

  /// Screen pixels between the front edge of a rectangle and its knob.
  static const double rectKnobDistance = 38;

  /// Screen pixels between a spot and its knob.
  static const double spotKnobDistance = 52;

  static const double knobReach = 26;
  static const double spotReach = 26;

  static const List<(int, int)> _cornerSigns = [(1, 1), (1, -1), (-1, -1), (-1, 1)];

  MapPose get _pose => place.mapPose;

  /// Where the stem of the knob starts: the spot itself, or the middle of
  /// the back edge of a rectangle.
  Offset get knobBase => place.isRect
      ? transform.toScreen(_pose.toMap(MapPoint(-place.sizeX / 2, 0)))
      : transform.toScreen(_pose.position);

  /// The round knob that turns the place. A spot has it in front, as the tip
  /// of its heading arrow. A rectangle has it behind its back edge, because
  /// the room in front belongs to the robot's stopping spot.
  Offset get knob {
    final dir = ViewTransform.screenDirection(_pose.yaw);
    return place.isRect ? knobBase - dir * rectKnobDistance : knobBase + dir * spotKnobDistance;
  }

  /// The heading that brings the knob under a finger at [screen]; null when
  /// the finger is too close to the middle of the place to tell.
  double? yawForKnobAt(Offset screen) {
    final v = screen - transform.toScreen(_pose.position);
    if (v.distance < 8) return null;
    final yaw = ViewTransform.yawOfScreenVector(v);
    return place.isRect ? normalizeAngle(yaw + math.pi) : yaw;
  }

  /// The corners of a rectangle on the screen (order as in `rectCorners`).
  List<Offset> get corners => rectCorners(_pose, place.sizeX, place.sizeY).map(transform.toScreen).toList();

  bool get hasApproach => place.kind == pb.PlaceKind.PLACE_FURNITURE;

  /// Where the robot stops at this furniture: the chosen spot, or the
  /// default one in front of it.
  MapPose get approach =>
      place.hasApproach ? place.approachPose.mapPose : defaultApproach(_pose, place.sizeX, approachClearance);

  double get _minSidePixels => math.min(place.sizeX, place.sizeY) * transform.scale;

  /// How close a finger must be to a corner. Small rectangles get small
  /// corners, so that their middle can still be grabbed to move them.
  double get cornerReach => (_minSidePixels * 0.4).clamp(10.0, 24.0);

  /// How big the corners are drawn.
  double get cornerSize => (_minSidePixels * 0.3).clamp(9.0, 16.0);

  /// What a finger that went down at [down] grabs, or null (the map).
  HandleHit? hitTest(MapHit down) {
    if ((down.screen - knob).distance <= knobReach) return const HandleHit(HandleKind.rotate);
    if (!place.isRect) {
      return down.screenDistanceTo(_pose.position) <= spotReach ? const HandleHit(HandleKind.body) : null;
    }
    final reach = cornerReach;
    final points = corners;
    for (var i = 0; i < points.length; i++) {
      if ((down.screen - points[i]).distance <= reach) {
        return HandleHit(HandleKind.corner, signX: _cornerSigns[i].$1, signY: _cornerSigns[i].$2);
      }
    }
    if (hasApproach && down.screenDistanceTo(approach.position) <= spotReach) {
      return const HandleHit(HandleKind.approach);
    }
    if (rectContains(_pose, place.sizeX, place.sizeY, down.map, margin: down.metersFor(6))) {
      return const HandleHit(HandleKind.body);
    }
    return null;
  }

  void paint(Canvas canvas, LabelCache labels, RobotShape shape) {
    const color = PlaceColors.selection;
    if (hasApproach) {
      final a = approach;
      final at = transform.toScreen(a.position);
      canvas.drawLine(
        at,
        transform.toScreen(_pose.position),
        Paint()
          ..color = PlaceColors.charger.withValues(alpha: 0.7)
          ..strokeWidth = 1.5,
      );
      paintRobot(canvas, transform, a, shape, color: PlaceColors.charger, opacity: 0.75);
      paintLabel(canvas, labels, place.hasApproach ? '止まる位置' : '止まる位置(標準)', at + const Offset(0, 16));
    }
    if (place.isRect) {
      paintTurnHandle(canvas, labels, knobBase, knob, color: color);
      final size = cornerSize;
      for (final c in corners) {
        paintCornerHandle(canvas, c, color: color, size: size);
      }
    } else {
      paintArrowHandle(canvas, knobBase, knob, color: color);
    }
  }
}
