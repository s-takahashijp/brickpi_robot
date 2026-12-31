/// Drawing of everything that lies on a map: places, the robot, lidar points,
/// the planned path. Pure functions on a [Canvas], used by `MapView` and by
/// the overlays of the screens.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import 'place_style.dart';

/// A pointer position on a map view, in both coordinate systems.
class MapHit {
  const MapHit({required this.screen, required this.map, required this.transform});

  /// Position inside the map view, logical pixels.
  final Offset screen;

  /// The same position in the map frame, metres.
  final MapPoint map;
  final ViewTransform transform;

  /// How many metres [pixels] on the screen are.
  double metersFor(double pixels) => pixels / transform.scale;

  /// Distance on the screen between this position and the map point [p].
  double screenDistanceTo(MapPoint p) => (transform.toScreen(p) - screen).distance;
}

/// Keeps laid-out texts and icons, because laying them out for every frame
/// would be the most expensive part of drawing a map.
class LabelCache {
  final Map<String, TextPainter> _cache = {};

  static const int _maxEntries = 300;

  TextPainter text(String text, {double size = 12, Color color = PlaceColors.label, bool bold = false}) {
    final key = 't|$text|$size|${color.toARGB32()}|$bold';
    return _cache[key] ??= _make(
      TextSpan(
        text: text,
        style: TextStyle(
          inherit: false,
          fontFamily: 'Roboto',
          fontSize: size,
          color: color,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          height: 1.25,
        ),
      ),
    );
  }

  TextPainter icon(IconData icon, {required double size, required Color color}) {
    final key = 'i|${icon.codePoint}|${icon.fontFamily}|$size|${color.toARGB32()}';
    return _cache[key] ??= _make(
      TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
          height: 1,
        ),
      ),
    );
  }

  TextPainter _make(InlineSpan span) {
    if (_cache.length >= _maxEntries) clear();
    return TextPainter(text: span, textDirection: TextDirection.ltr, maxLines: 1)..layout();
  }

  void clear() {
    for (final p in _cache.values) {
      p.dispose();
    }
    _cache.clear();
  }

  void dispose() => clear();
}

/// Size and origin of the robot as drawn; taken from `RobotInfo`, with
/// sensible values while the server has not sent any.
class RobotShape {
  const RobotShape({required this.length, required this.width, required this.originToFront});

  factory RobotShape.of(pb.RobotInfo info) {
    if (info.length <= 0 || info.width <= 0) return fallback;
    final front = info.originToFront > 0 ? info.originToFront : info.length / 2;
    return RobotShape(length: info.length, width: info.width, originToFront: front);
  }

  static const RobotShape fallback = RobotShape(length: 0.24, width: 0.18, originToFront: 0.15);

  final double length;
  final double width;
  final double originToFront;
}

Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

/// A name with a light plate behind it, its top centre at [topCenter].
void paintLabel(
  Canvas canvas,
  LabelCache labels,
  String text,
  Offset topCenter, {
  bool bold = false,
  Color color = PlaceColors.label,
}) {
  if (text.isEmpty) return;
  final tp = labels.text(text, color: color, bold: bold);
  final rect = Rect.fromLTWH(topCenter.dx - tp.width / 2 - 4, topCenter.dy, tp.width + 8, tp.height + 2);
  canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = const Color(0xE0FFFFFF));
  tp.paint(canvas, Offset(rect.left + 4, rect.top + 1));
}

void _paintIcon(Canvas canvas, LabelCache labels, IconData icon, Offset center, double size, Color color) {
  final tp = labels.icon(icon, size: size, color: color);
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

/// A small triangle outside a circle of [radius] around [center], pointing
/// along the map heading [yaw].
void _paintHeadingTip(Canvas canvas, Offset center, double yaw, double radius, Color color) {
  final dir = ViewTransform.screenDirection(yaw);
  final normal = Offset(-dir.dy, dir.dx);
  final tip = center + dir * (radius + 10);
  final base = center + dir * (radius + 1);
  final path = _polygon([tip, base + normal * 6, base - normal * 6]);
  canvas
    ..drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    )
    ..drawPath(path, Paint()..color = color);
}

/// The number plate of a stop of a route.
void paintBadge(Canvas canvas, LabelCache labels, String text, Offset center) {
  final tp = labels.text(text, size: 11, color: const Color(0xFFFFFFFF), bold: true);
  final w = math.max(18.0, tp.width + 8);
  final rect = Rect.fromCenter(center: center, width: w, height: 18);
  canvas
    ..drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(9)), Paint()..color = PlaceColors.route)
    ..drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(9)),
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

/// Where the number plate of [place] goes on the screen.
Offset badgeAnchor(ViewTransform t, pb.Place place) {
  if (place.isRect) {
    final b = _polygon(rectCorners(place.mapPose, place.sizeX, place.sizeY).map(t.toScreen).toList()).getBounds();
    return b.topRight;
  }
  return t.toScreen(place.pose.point) + const Offset(11, -11);
}

/// Draws one place.
void paintPlace(
  Canvas canvas,
  ViewTransform t,
  LabelCache labels,
  pb.Place place, {
  bool selected = false,
  bool highlighted = false,
  bool showLabel = true,
}) {
  final center = t.toScreen(place.pose.point);
  final emphasis = selected || highlighted;

  if (place.isRect) {
    final corners = rectCorners(place.mapPose, place.sizeX, place.sizeY).map(t.toScreen).toList();
    final path = _polygon(corners);
    final bounds = path.getBounds();
    final noGo = place.kind == pb.PlaceKind.PLACE_NO_GO;
    final border = noGo ? PlaceColors.noGoBorder : PlaceColors.furnitureBorder;

    canvas.drawPath(path, Paint()..color = noGo ? PlaceColors.noGoFill : PlaceColors.furnitureFill);
    if (noGo) {
      canvas
        ..save()
        ..clipPath(path);
      final hatch = Paint()
        ..color = PlaceColors.noGoBorder.withValues(alpha: 0.45)
        ..strokeWidth = 1.5;
      for (var x = bounds.left - bounds.height; x < bounds.right; x += 9) {
        canvas.drawLine(Offset(x, bounds.bottom), Offset(x + bounds.height, bounds.top), hatch);
      }
      canvas.restore();
    } else {
      // The front edge (the side the robot comes to) is drawn heavier.
      canvas.drawLine(
        corners[0],
        corners[1],
        Paint()
          ..color = border
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = selected ? PlaceColors.selection : border
        ..style = PaintingStyle.stroke
        ..strokeWidth = emphasis ? 3 : 1.5
        ..strokeJoin = StrokeJoin.round,
    );

    final minSide = math.min(place.sizeX, place.sizeY) * t.scale;
    final iconSize = (minSide * 0.55).clamp(14.0, 26.0);
    final iconFits = minSide >= 20;
    final label = showLabel ? labels.text(place.name, bold: emphasis) : null;
    final labelInside =
        label != null &&
        iconFits &&
        bounds.height >= iconSize + label.height + 12 &&
        bounds.width >= label.width + 12 &&
        minSide >= iconSize + label.height + 8;
    if (iconFits) {
      final iconCenter = labelInside ? center - Offset(0, (label.height + 4) / 2) : center;
      _paintIcon(canvas, labels, placeIcon(place), iconCenter, iconSize, border);
    }
    if (label != null) {
      final top = labelInside ? center.dy + iconSize / 2 - (label.height + 4) / 2 + 2 : bounds.bottom + 3;
      paintLabel(canvas, labels, place.name, Offset(center.dx, top), bold: emphasis);
    }
    return;
  }

  // A spot: waypoint or charger.
  final charger = place.kind == pb.PlaceKind.PLACE_CHARGER;
  final color = charger ? PlaceColors.charger : PlaceColors.waypoint;
  final radius = charger ? 13.0 : 10.0;
  if (emphasis) {
    canvas.drawCircle(
      center,
      radius + 6,
      Paint()..color = (selected ? PlaceColors.selection : color).withValues(alpha: 0.35),
    );
  }
  _paintHeadingTip(canvas, center, place.pose.yaw, radius, color);
  canvas
    ..drawCircle(center, radius + 1.5, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(center, radius, Paint()..color = color);
  if (charger) {
    _paintIcon(canvas, labels, Icons.bolt, center, 18, const Color(0xFFFFFFFF));
  } else {
    canvas.drawCircle(center, 3.5, Paint()..color = const Color(0xFFFFFFFF));
  }
  if (showLabel) {
    paintLabel(canvas, labels, place.name, Offset(center.dx, center.dy + radius + 4), bold: emphasis);
  }
}

/// Draws the robot at [pose]. The pose is the robot's origin (between the
/// wheels), which is not the middle of its outline.
void paintRobot(
  Canvas canvas,
  ViewTransform t,
  MapPose pose,
  RobotShape shape, {
  Color color = PlaceColors.robot,
  double opacity = 1,
}) {
  final origin = t.toScreen(pose.position);
  final body = color.withValues(alpha: opacity);
  final white = const Color(0xFFFFFFFF).withValues(alpha: opacity);

  if (shape.length * t.scale < 18) {
    // Too small to see: a marker of fixed size instead.
    _paintHeadingTip(canvas, origin, pose.yaw, 9, body);
    canvas
      ..drawCircle(origin, 10.5, Paint()..color = white)
      ..drawCircle(origin, 9, Paint()..color = body);
    return;
  }

  final outline = robotOutline(
    pose,
    length: shape.length,
    width: shape.width,
    originToFront: shape.originToFront,
  ).map(t.toScreen).toList();
  final path = _polygon(outline);
  canvas
    ..drawPath(path, Paint()..color = body)
    ..drawPath(
      path,
      Paint()
        ..color = white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

  // An arrow head at the front shows the heading.
  final front = shape.originToFront;
  final head = [
    pose.toMap(MapPoint(front - 0.08 * shape.length, 0)),
    pose.toMap(MapPoint(front - 0.42 * shape.length, 0.32 * shape.width)),
    pose.toMap(MapPoint(front - 0.42 * shape.length, -0.32 * shape.width)),
  ].map(t.toScreen).toList();
  canvas
    ..drawPath(_polygon(head), Paint()..color = white)
    ..drawCircle(origin, 2.5, Paint()..color = const Color(0xFF0D2B45).withValues(alpha: opacity));
}

/// Lidar points, given as x0, y0, x1, y1, ... in the map frame.
void paintScan(Canvas canvas, ViewTransform t, Float32List xy) {
  final n = xy.length - xy.length % 2;
  if (n == 0) return;
  final points = Float32List(n);
  for (var i = 0; i < n; i += 2) {
    points[i] = t.origin.dx + xy[i] * t.scale;
    points[i + 1] = t.origin.dy - xy[i + 1] * t.scale;
  }
  canvas.drawRawPoints(
    ui.PointMode.points,
    points,
    Paint()
      ..color = PlaceColors.scan
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round,
  );
}

/// A line through the map points x0, y0, x1, y1, ...
void paintPolyline(Canvas canvas, ViewTransform t, List<double> xy, {required Color color, double width = 4}) {
  if (xy.length < 4) return;
  final path = Path();
  for (var i = 0; i + 1 < xy.length; i += 2) {
    final p = t.toScreen(MapPoint(xy[i], xy[i + 1]));
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  canvas
    ..drawPath(
      path,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    )
    ..drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
}

/// The target of the current move: a ring with the wanted heading.
void paintGoal(Canvas canvas, ViewTransform t, MapPose goal, {Color color = PlaceColors.path}) {
  final c = t.toScreen(goal.position);
  _paintHeadingTip(canvas, c, goal.yaw, 9, color);
  canvas
    ..drawCircle(c, 10.5, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(
      c,
      8,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    )
    ..drawCircle(c, 2.5, Paint()..color = color);
}

/// An arrow from [from] to [to] on the screen, with a round knob at its tip
/// (the part that can be dragged).
void paintArrowHandle(Canvas canvas, Offset from, Offset to, {required Color color, double knobRadius = 11}) {
  final line = Paint()
    ..color = color
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    )
    ..drawLine(from, to, line)
    ..drawCircle(to, knobRadius + 1.5, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(to, knobRadius, Paint()..color = color);
  final d = to - from;
  if (d.distance > 1) {
    final dir = d / d.distance;
    final normal = Offset(-dir.dy, dir.dx);
    canvas.drawPath(
      _polygon([to + dir * 6, to - dir * 4 + normal * 5.5, to - dir * 4 - normal * 5.5]),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }
}

/// A round knob at [to] on a stem from [from], with a "turn" sign on it (the
/// part of a rectangle that can be dragged to turn it).
void paintTurnHandle(
  Canvas canvas,
  LabelCache labels,
  Offset from,
  Offset to, {
  required Color color,
  double knobRadius = 12,
}) {
  canvas
    ..drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    )
    ..drawLine(
      from,
      to,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    )
    ..drawCircle(to, knobRadius + 1.5, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(to, knobRadius, Paint()..color = color);
  _paintIcon(canvas, labels, Icons.rotate_right, to, knobRadius * 1.5, const Color(0xFFFFFFFF));
}

/// A square handle (corner of a rectangle that can be dragged), [size]
/// pixels wide.
void paintCornerHandle(Canvas canvas, Offset at, {Color color = PlaceColors.selection, double size = 16}) {
  final rect = Rect.fromCenter(center: at, width: size, height: size);
  canvas
    ..drawRRect(RRect.fromRectAndRadius(rect.inflate(1.5), const Radius.circular(5)), Paint()..color = color)
    ..drawRRect(
      RRect.fromRectAndRadius(rect.deflate(1.5), const Radius.circular(3)),
      Paint()..color = const Color(0xFFFFFFFF),
    );
}

/// A length scale in the lower-left corner.
void paintScaleBar(Canvas canvas, Size size, ViewTransform t, LabelCache labels) {
  const steps = [0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0];
  var length = steps.first;
  for (final s in steps) {
    if (s * t.scale <= 110) length = s;
  }
  final px = length * t.scale;
  if (px < 20 || px > size.width - 24) return;
  final y = size.height - 14;
  const x = 12.0;
  final paint = Paint()
    ..color = PlaceColors.label
    ..strokeWidth = 2;
  final text = length < 1 ? '${(length * 100).round()} cm' : '${length.round()} m';
  final tp = labels.text(text, size: 11);
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x - 5, y - tp.height - 7, x + math.max(px, tp.width) + 5, y + 6),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xB3FFFFFF),
    )
    ..drawLine(Offset(x, y), Offset(x + px, y), paint)
    ..drawLine(Offset(x, y - 4), Offset(x, y + 1), paint)
    ..drawLine(Offset(x + px, y - 4), Offset(x + px, y + 1), paint);
  tp.paint(canvas, Offset(x, y - tp.height - 4));
}

/// The place under [hit], if any. Spots win over rectangles, and of several
/// rectangles the smallest wins, so that things lying on top of others can be
/// picked.
pb.Place? hitTestPlace(
  Iterable<pb.Place> places,
  MapHit hit, {
  bool Function(pb.Place place)? where,
  double touchRadius = 24,
}) {
  pb.Place? best;
  var bestDistance = double.infinity;
  for (final p in places) {
    if (p.isRect || (where != null && !where(p))) continue;
    final d = hit.screenDistanceTo(p.pose.point);
    if (d <= touchRadius && d < bestDistance) {
      best = p;
      bestDistance = d;
    }
  }
  if (best != null) return best;

  var bestArea = double.infinity;
  for (final p in places) {
    if (!p.isRect || (where != null && !where(p))) continue;
    final minSidePx = math.min(p.sizeX, p.sizeY) * hit.transform.scale;
    final margin = hit.metersFor(math.max(0, touchRadius - minSidePx / 2));
    if (!rectContains(p.mapPose, p.sizeX, p.sizeY, hit.map, margin: margin)) continue;
    final area = p.sizeX * p.sizeY;
    if (area < bestArea) {
      best = p;
      bestArea = area;
    }
  }
  return best;
}
