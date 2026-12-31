/// Coordinate maths shared by every map view. No Flutter widgets in here, so
/// all of it is covered by plain unit tests (test/geometry_test.dart).
///
/// Three coordinate systems are involved:
///
///  * **map**: metres, x to the right, y **up**, angles counter-clockwise
///    ([MapPoint], [MapPose]). This is what the API speaks.
///  * **pixel**: continuous image coordinates of a map picture, x to the right,
///    y **down**, (0, 0) = top-left corner of the top-left pixel ([Offset]).
///  * **screen**: logical pixels of the widget, x right, y **down** ([Offset]).
library;

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

/// A position (or a vector) in the map frame, in metres.
class MapPoint {
  const MapPoint(this.x, this.y);

  final double x;
  final double y;

  static const MapPoint zero = MapPoint(0, 0);

  MapPoint operator +(MapPoint other) => MapPoint(x + other.x, y + other.y);
  MapPoint operator -(MapPoint other) => MapPoint(x - other.x, y - other.y);
  MapPoint operator *(double factor) => MapPoint(x * factor, y * factor);

  double get length => math.sqrt(x * x + y * y);

  double distanceTo(MapPoint other) => (this - other).length;

  /// Direction of this vector, counter-clockwise from the map's x axis.
  double get direction => math.atan2(y, x);

  /// This vector turned by [angle] radians counter-clockwise.
  MapPoint rotated(double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    return MapPoint(x * c - y * s, x * s + y * c);
  }

  @override
  bool operator ==(Object other) => other is MapPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'MapPoint(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

/// A position and a heading in the map frame.
class MapPose {
  const MapPose(this.x, this.y, this.yaw);

  MapPose.at(MapPoint p, this.yaw) : x = p.x, y = p.y;

  final double x;
  final double y;

  /// Radians, counter-clockwise, 0 = along the map's x axis.
  final double yaw;

  MapPoint get position => MapPoint(x, y);

  MapPose withPosition(MapPoint p) => MapPose(p.x, p.y, yaw);
  MapPose withYaw(double newYaw) => MapPose(x, y, newYaw);

  /// A point given in this pose's own frame (x = forward, y = left) expressed
  /// in the map frame.
  MapPoint toMap(MapPoint local) => position + local.rotated(yaw);

  /// The inverse of [toMap].
  MapPoint toLocal(MapPoint p) => (p - position).rotated(-yaw);

  @override
  bool operator ==(Object other) => other is MapPose && other.x == x && other.y == y && other.yaw == yaw;

  @override
  int get hashCode => Object.hash(x, y, yaw);

  @override
  String toString() =>
      'MapPose(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, '
      '${(yaw * 180 / math.pi).toStringAsFixed(1)}°)';
}

/// Wraps an angle into (-π, π].
double normalizeAngle(double a) {
  var r = a % (2 * math.pi);
  if (r > math.pi) r -= 2 * math.pi;
  if (r <= -math.pi) r += 2 * math.pi;
  return r;
}

/// Pulls [angle] to the nearest multiple of [step] when it is within
/// [tolerance] of it (so that furniture is easy to line up with walls);
/// otherwise returns it unchanged. The result is wrapped into (-π, π].
double snapAngle(double angle, {double step = math.pi / 4, double tolerance = 5 * math.pi / 180}) {
  final nearest = (angle / step).roundToDouble() * step;
  return normalizeAngle((angle - nearest).abs() <= tolerance ? nearest : angle);
}

/// An axis-aligned box in the map frame.
class MapRect {
  const MapRect(this.minX, this.minY, this.maxX, this.maxY);

  MapRect.fromCenter(MapPoint c, double width, double height)
    : minX = c.x - width / 2,
      minY = c.y - height / 2,
      maxX = c.x + width / 2,
      maxY = c.y + height / 2;

  /// The smallest box around [points]; null when there are none.
  static MapRect? around(Iterable<MapPoint> points) {
    MapRect? r;
    for (final p in points) {
      r = r == null ? MapRect(p.x, p.y, p.x, p.y) : r.including(p);
    }
    return r;
  }

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;
  MapPoint get center => MapPoint((minX + maxX) / 2, (minY + maxY) / 2);

  bool contains(MapPoint p) => p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY;

  MapRect including(MapPoint p) =>
      MapRect(math.min(minX, p.x), math.min(minY, p.y), math.max(maxX, p.x), math.max(maxY, p.y));

  MapRect union(MapRect o) =>
      MapRect(math.min(minX, o.minX), math.min(minY, o.minY), math.max(maxX, o.maxX), math.max(maxY, o.maxY));

  MapRect inflated(double margin) => MapRect(minX - margin, minY - margin, maxX + margin, maxY + margin);

  @override
  bool operator ==(Object other) =>
      other is MapRect && other.minX == minX && other.minY == minY && other.maxX == maxX && other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, minY, maxX, maxY);

  @override
  String toString() => 'MapRect($minX, $minY .. $maxX, $maxY)';
}

/// Where a map picture lies in the map frame (the numbers of `MapImage`).
///
/// The picture is stored top row first. `originX`/`originY` are the map
/// coordinates of the lower-left corner of the lower-left pixel, so pixel
/// (col, row) covers
/// `x = originX + col * resolution .. + resolution` and
/// `y = originY + (height - 1 - row) * resolution .. + resolution`.
class MapGeometry {
  const MapGeometry({
    required this.width,
    required this.height,
    required this.resolution,
    required this.originX,
    required this.originY,
  });

  /// Pixels.
  final int width;
  final int height;

  /// Metres per pixel.
  final double resolution;
  final double originX;
  final double originY;

  bool get isValid => width > 0 && height > 0 && resolution > 0;

  double get widthMeters => width * resolution;
  double get heightMeters => height * resolution;

  MapRect get bounds => MapRect(originX, originY, originX + widthMeters, originY + heightMeters);

  /// Continuous pixel coordinates of a map point (y down, row 0 at the top).
  Offset mapToPixel(MapPoint p) => Offset((p.x - originX) / resolution, height - (p.y - originY) / resolution);

  /// The inverse of [mapToPixel].
  MapPoint pixelToMap(Offset px) => MapPoint(originX + px.dx * resolution, originY + (height - px.dy) * resolution);

  /// The pixel that contains [p], or null when [p] is outside the picture.
  ({int col, int row})? cellAt(MapPoint p) {
    final col = ((p.x - originX) / resolution).floor();
    final fromBottom = ((p.y - originY) / resolution).floor();
    if (col < 0 || col >= width || fromBottom < 0 || fromBottom >= height) {
      return null;
    }
    return (col: col, row: height - 1 - fromBottom);
  }

  /// Map coordinates of the centre of pixel ([col], [row]).
  MapPoint cellCenter(int col, int row) =>
      MapPoint(originX + (col + 0.5) * resolution, originY + (height - 1 - row + 0.5) * resolution);

  @override
  bool operator ==(Object other) =>
      other is MapGeometry &&
      other.width == width &&
      other.height == height &&
      other.resolution == resolution &&
      other.originX == originX &&
      other.originY == originY;

  @override
  int get hashCode => Object.hash(width, height, resolution, originX, originY);

  @override
  String toString() => 'MapGeometry(${width}x$height @ $resolution, origin $originX, $originY)';
}

/// Pan and zoom of a map view: converts between the map frame and the screen.
///
/// The view is never rotated: the map's x axis points right on the screen and
/// its y axis points **up**, so the screen's y is flipped.
class ViewTransform {
  const ViewTransform({required this.scale, required this.origin});

  /// Screen pixels per metre.
  final double scale;

  /// Screen position of the map's (0, 0).
  final Offset origin;

  static const ViewTransform identity = ViewTransform(scale: 50, origin: Offset.zero);

  static const double minScale = 4;
  static const double maxScale = 2000;

  Offset toScreen(MapPoint p) => Offset(origin.dx + p.x * scale, origin.dy - p.y * scale);

  MapPoint toMap(Offset s) => MapPoint((s.dx - origin.dx) / scale, (origin.dy - s.dy) / scale);

  /// The rotation to give to `Canvas.rotate` (clockwise on screen) so that
  /// something drawn pointing along +x points along the map heading [yaw].
  static double screenAngle(double yaw) => -yaw;

  /// The map heading of a direction given as a vector on the screen.
  static double yawOfScreenVector(Offset v) => math.atan2(-v.dy, v.dx);

  /// A unit vector on the screen for the map heading [yaw].
  static Offset screenDirection(double yaw) => Offset(math.cos(yaw), -math.sin(yaw));

  ViewTransform panned(Offset delta) => ViewTransform(scale: scale, origin: origin + delta);

  /// Zooms by [factor] while the map point under [focal] stays under it.
  ViewTransform zoomedAt(Offset focal, double factor) {
    final newScale = (scale * factor).clamp(minScale, maxScale);
    final applied = newScale / scale;
    return ViewTransform(scale: newScale, origin: focal + (origin - focal) * applied);
  }

  /// Same zoom, with [p] in the middle of a view of size [viewport].
  ViewTransform centeredOn(MapPoint p, Size viewport) =>
      ViewTransform(scale: scale, origin: Offset(viewport.width / 2 - p.x * scale, viewport.height / 2 + p.y * scale));

  /// The largest view of [bounds] that fits into [viewport], leaving
  /// [padding] screen pixels free on every side.
  static ViewTransform fit(MapRect bounds, Size viewport, {double padding = 16}) {
    final availW = math.max(viewport.width - 2 * padding, 1.0);
    final availH = math.max(viewport.height - 2 * padding, 1.0);
    final w = math.max(bounds.width, 1e-6);
    final h = math.max(bounds.height, 1e-6);
    final scale = math.min(availW / w, availH / h).clamp(minScale, maxScale);
    return ViewTransform(scale: scale, origin: Offset.zero).centeredOn(bounds.center, viewport);
  }

  /// Where the picture described by [g] has to be drawn on the screen.
  Rect imageRect(MapGeometry g) {
    final topLeft = toScreen(MapPoint(g.originX, g.originY + g.heightMeters));
    return Rect.fromLTWH(topLeft.dx, topLeft.dy, g.widthMeters * scale, g.heightMeters * scale);
  }

  @override
  bool operator ==(Object other) => other is ViewTransform && other.scale == scale && other.origin == origin;

  @override
  int get hashCode => Object.hash(scale, origin);

  @override
  String toString() => 'ViewTransform(scale $scale, origin $origin)';
}

// ---------------------------------------------------------------------------
// Rectangles (furniture, no-go areas) and the robot outline
// ---------------------------------------------------------------------------

/// The four corners of a rectangle whose centre and front direction are
/// [center] and whose size is [sizeX] along its front direction (depth) and
/// [sizeY] across (width).
///
/// Order: front-left, front-right, rear-right, rear-left (seen from above,
/// looking along the front direction).
List<MapPoint> rectCorners(MapPose center, double sizeX, double sizeY) {
  final hx = sizeX / 2;
  final hy = sizeY / 2;
  return [
    center.toMap(MapPoint(hx, hy)),
    center.toMap(MapPoint(hx, -hy)),
    center.toMap(MapPoint(-hx, -hy)),
    center.toMap(MapPoint(-hx, hy)),
  ];
}

/// Whether [p] lies inside the rectangle described like in [rectCorners].
/// [margin] (metres) grows the rectangle on every side.
bool rectContains(MapPose center, double sizeX, double sizeY, MapPoint p, {double margin = 0}) {
  final local = center.toLocal(p);
  return local.x.abs() <= sizeX / 2 + margin && local.y.abs() <= sizeY / 2 + margin;
}

/// Result of [resizeRect].
class ResizedRect {
  const ResizedRect(this.center, this.sizeX, this.sizeY);
  final MapPose center;
  final double sizeX;
  final double sizeY;
}

/// Moves one corner of a (possibly rotated) rectangle to [target] while the
/// opposite corner stays where it is.
///
/// [signX]/[signY] name the dragged corner in the rectangle's own frame:
/// +1/+1 = front-left, +1/-1 = front-right, -1/-1 = rear-right,
/// -1/+1 = rear-left. A sign of 0 keeps that dimension unchanged (edge
/// handle). The rectangle never gets smaller than [minSize] and never flips.
ResizedRect resizeRect(
  MapPose center,
  double sizeX,
  double sizeY, {
  required int signX,
  required int signY,
  required MapPoint target,
  double minSize = 0.1,
}) {
  final local = center.toLocal(target);
  var newSizeX = sizeX;
  var newSizeY = sizeY;
  var cx = 0.0;
  var cy = 0.0;
  if (signX != 0) {
    final fixed = -signX * sizeX / 2;
    newSizeX = math.max(minSize, signX * (local.x - fixed));
    cx = fixed + signX * newSizeX / 2;
  }
  if (signY != 0) {
    final fixed = -signY * sizeY / 2;
    newSizeY = math.max(minSize, signY * (local.y - fixed));
    cy = fixed + signY * newSizeY / 2;
  }
  final newCenter = center.toMap(MapPoint(cx, cy));
  return ResizedRect(MapPose(newCenter.x, newCenter.y, center.yaw), newSizeX, newSizeY);
}

/// The robot's outline in the map frame.
///
/// The pose is the robot's origin, the centre between the wheels. It is **not**
/// the centre of the outline: the front edge is [originToFront] ahead of it and
/// the rear edge `length - originToFront` behind it.
///
/// Order: front-left, front-right, rear-right, rear-left.
List<MapPoint> robotOutline(
  MapPose pose, {
  required double length,
  required double width,
  required double originToFront,
}) {
  final front = originToFront;
  final rear = originToFront - length;
  final half = width / 2;
  return [
    pose.toMap(MapPoint(front, half)),
    pose.toMap(MapPoint(front, -half)),
    pose.toMap(MapPoint(rear, -half)),
    pose.toMap(MapPoint(rear, half)),
  ];
}

/// Where the robot stops by default when it is sent to a piece of furniture:
/// in front of the furniture's front edge, facing the furniture.
///
/// [clearance] is the distance between the front edge and the robot's origin.
/// The server decides the real value; this one is used to draw a hint and as
/// the starting point when the user wants to choose the spot.
MapPose defaultApproach(MapPose furniture, double sizeX, double clearance) {
  final p = furniture.toMap(MapPoint(sizeX / 2 + clearance, 0));
  return MapPose(p.x, p.y, normalizeAngle(furniture.yaw + math.pi));
}

/// Length of the polyline x0,y0,x1,y1,... in metres.
double polylineLength(List<double> xy) {
  var sum = 0.0;
  for (var i = 2; i + 1 < xy.length; i += 2) {
    final dx = xy[i] - xy[i - 2];
    final dy = xy[i + 1] - xy[i - 1];
    sum += math.sqrt(dx * dx + dy * dy);
  }
  return sum;
}
