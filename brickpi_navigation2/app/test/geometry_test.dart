import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

const _eps = 1e-9;

Matcher _near(double v, [double eps = _eps]) => closeTo(v, eps);

void _expectPoint(MapPoint actual, double x, double y, [double eps = _eps]) {
  expect(actual.x, _near(x, eps), reason: 'x of $actual');
  expect(actual.y, _near(y, eps), reason: 'y of $actual');
}

void _expectOffset(Offset actual, double dx, double dy, [double eps = _eps]) {
  expect(actual.dx, _near(dx, eps), reason: 'dx of $actual');
  expect(actual.dy, _near(dy, eps), reason: 'dy of $actual');
}

void main() {
  // A map picture with an origin that is neither zero nor a multiple of the
  // resolution: 200 x 160 pixels of 5 cm, lower-left corner at (-3.45, -2.2).
  const g = MapGeometry(width: 200, height: 160, resolution: 0.05, originX: -3.45, originY: -2.2);

  group('MapGeometry (map <-> pixel)', () {
    test('size and bounds in metres', () {
      expect(g.widthMeters, _near(10.0));
      expect(g.heightMeters, _near(8.0));
      expect(g.bounds.minX, _near(-3.45));
      expect(g.bounds.minY, _near(-2.2));
      expect(g.bounds.maxX, _near(6.55));
      expect(g.bounds.maxY, _near(5.8));
    });

    test('the origin is the lower-left corner of the lower-left pixel', () {
      // Lower-left corner of the picture = bottom edge = pixel y "height".
      _expectOffset(g.mapToPixel(const MapPoint(-3.45, -2.2)), 0, 160);
      // The top-left corner of the picture is the largest y.
      _expectOffset(g.mapToPixel(const MapPoint(-3.45, 5.8)), 0, 0);
      // Lower-right and upper-right corners.
      _expectOffset(g.mapToPixel(const MapPoint(6.55, -2.2)), 200, 160);
      _expectOffset(g.mapToPixel(const MapPoint(6.55, 5.8)), 200, 0);
    });

    test('image row 0 is the top row (largest y)', () {
      // Pixel (col, row) covers x = ox + col*res and
      // y = oy + (height-1-row)*res (the contract in nav.proto).
      final top = g.cellCenter(0, 0);
      _expectPoint(top, -3.45 + 0.025, -2.2 + 159 * 0.05 + 0.025);
      final bottom = g.cellCenter(0, 159);
      _expectPoint(bottom, -3.45 + 0.025, -2.2 + 0.025);
      expect(top.y, greaterThan(bottom.y));

      for (final (col, row) in [(0, 0), (199, 0), (0, 159), (199, 159), (37, 91)]) {
        final lowerLeft = MapPoint(g.originX + col * g.resolution, g.originY + (g.height - 1 - row) * g.resolution);
        // A point just inside the lower-left corner of that pixel is in it.
        final cell = g.cellAt(lowerLeft + const MapPoint(1e-6, 1e-6));
        expect(cell, (col: col, row: row));
        // And so is its centre.
        expect(g.cellAt(g.cellCenter(col, row)), (col: col, row: row));
      }
    });

    test('cellAt returns null outside the picture', () {
      expect(g.cellAt(const MapPoint(-3.46, 0)), isNull);
      expect(g.cellAt(const MapPoint(6.56, 0)), isNull);
      expect(g.cellAt(const MapPoint(0, -2.21)), isNull);
      expect(g.cellAt(const MapPoint(0, 5.81)), isNull);
      expect(g.cellAt(const MapPoint(0, 0)), isNotNull);
    });

    test('the map origin (0, 0) is where the offset says', () {
      // 3.45 m right of the left edge = 69 px, 2.2 m above the bottom = 44 px.
      _expectOffset(g.mapToPixel(MapPoint.zero), 69, 160 - 44, 1e-9);
      expect(g.cellAt(const MapPoint(0.001, 0.001)), (col: 69, row: 115));
    });

    test('pixelToMap is the inverse of mapToPixel', () {
      for (final p in const [MapPoint(0, 0), MapPoint(-3.45, -2.2), MapPoint(1.234, -0.777), MapPoint(6.5, 5.7)]) {
        final back = g.pixelToMap(g.mapToPixel(p));
        _expectPoint(back, p.x, p.y);
      }
      _expectPoint(g.pixelToMap(const Offset(0, 0)), -3.45, 5.8);
      _expectPoint(g.pixelToMap(const Offset(200, 160)), 6.55, -2.2);
    });

    test('moving up in the map moves up in the picture', () {
      final a = g.mapToPixel(const MapPoint(1, 1));
      final b = g.mapToPixel(const MapPoint(1, 2));
      expect(b.dy, lessThan(a.dy));
      expect(a.dy - b.dy, _near(20)); // 1 m = 20 px
      final c = g.mapToPixel(const MapPoint(2, 1));
      expect(c.dx - a.dx, _near(20));
    });
  });

  group('ViewTransform (map <-> screen)', () {
    const v = ViewTransform(scale: 40, origin: Offset(100, 300));

    test('x goes right, y goes up', () {
      _expectOffset(v.toScreen(MapPoint.zero), 100, 300);
      _expectOffset(v.toScreen(const MapPoint(1, 0)), 140, 300);
      _expectOffset(v.toScreen(const MapPoint(0, 1)), 100, 260);
      _expectOffset(v.toScreen(const MapPoint(-2, -0.5)), 20, 320);
    });

    test('toMap is the inverse of toScreen', () {
      for (final p in const [MapPoint(0, 0), MapPoint(3.2, -1.7), MapPoint(-8, 4.25)]) {
        final back = v.toMap(v.toScreen(p));
        _expectPoint(back, p.x, p.y);
      }
      _expectPoint(v.toMap(const Offset(100, 300)), 0, 0);
      _expectPoint(v.toMap(const Offset(180, 220)), 2, 2);
    });

    test('zooming keeps the point under the finger where it is', () {
      const focal = Offset(250, 120);
      final before = v.toMap(focal);
      final z = v.zoomedAt(focal, 2.5);
      expect(z.scale, _near(100));
      final after = z.toMap(focal);
      _expectPoint(after, before.x, before.y);
      _expectOffset(z.toScreen(before), focal.dx, focal.dy);
    });

    test('zoom is limited', () {
      expect(v.zoomedAt(Offset.zero, 1e9).scale, _near(ViewTransform.maxScale));
      expect(v.zoomedAt(Offset.zero, 1e-9).scale, _near(ViewTransform.minScale));
      // The focal point still does not move when the limit cuts the zoom.
      const focal = Offset(33, 44);
      final before = v.toMap(focal);
      final after = v.zoomedAt(focal, 1e9).toMap(focal);
      _expectPoint(after, before.x, before.y, 1e-6);
    });

    test('panning moves everything by the same amount', () {
      final p = v.panned(const Offset(-30, 12));
      _expectOffset(p.toScreen(const MapPoint(1, 1)), 110, 272);
    });

    test('centeredOn puts a map point in the middle of the view', () {
      const size = Size(390, 600);
      final c = v.centeredOn(const MapPoint(2.5, -1.25), size);
      _expectOffset(c.toScreen(const MapPoint(2.5, -1.25)), 195, 300);
      expect(c.scale, v.scale);
    });

    test('fit shows the whole box, centred, inside the padding', () {
      const size = Size(390, 600);
      final f = ViewTransform.fit(g.bounds, size, padding: 20);
      // 10 m wide into 350 px is the limiting side.
      expect(f.scale, _near(35));
      final tl = f.toScreen(MapPoint(g.bounds.minX, g.bounds.maxY));
      final br = f.toScreen(MapPoint(g.bounds.maxX, g.bounds.minY));
      expect(tl.dx, _near(20));
      expect(br.dx, _near(370));
      expect(tl.dy, greaterThanOrEqualTo(20));
      expect(br.dy, lessThanOrEqualTo(580));
      // Centred vertically.
      expect((tl.dy + br.dy) / 2, _near(300));
    });

    test('imageRect: where the picture is drawn', () {
      final r = v.imageRect(g);
      // Top-left of the picture = map (-3.45, 5.8).
      _expectOffset(r.topLeft, 100 - 3.45 * 40, 300 - 5.8 * 40);
      expect(r.width, _near(400));
      expect(r.height, _near(320));
      expect(r, isA<Rect>());
    });

    test('map -> pixel -> screen agrees with map -> screen', () {
      final r = v.imageRect(g);
      final pxSize = g.resolution * v.scale; // screen pixels per map pixel
      for (final p in const [MapPoint(0, 0), MapPoint(1.5, 2.25), MapPoint(-3.0, -2.0), MapPoint(6.0, 5.0)]) {
        final px = g.mapToPixel(p);
        final viaPixel = r.topLeft + px * pxSize;
        final direct = v.toScreen(p);
        _expectOffset(viaPixel, direct.dx, direct.dy, 1e-9);
      }
    });

    test('headings: counter-clockwise on the map, flipped on the screen', () {
      // Heading 0 points right on the screen.
      _expectOffset(ViewTransform.screenDirection(0), 1, 0);
      // Heading +90° (map +y) points UP on the screen (negative dy).
      _expectOffset(ViewTransform.screenDirection(math.pi / 2), 0, -1);
      // Heading 180° points left, -90° points down.
      _expectOffset(ViewTransform.screenDirection(math.pi), -1, 0);
      _expectOffset(ViewTransform.screenDirection(-math.pi / 2), 0, 1);

      expect(ViewTransform.yawOfScreenVector(const Offset(1, 0)), _near(0));
      expect(ViewTransform.yawOfScreenVector(const Offset(0, -1)), _near(math.pi / 2));
      expect(ViewTransform.yawOfScreenVector(const Offset(0, 1)), _near(-math.pi / 2));
      expect(ViewTransform.yawOfScreenVector(const Offset(-1, -1)), _near(3 * math.pi / 4));

      // Canvas.rotate turns clockwise on the screen, hence the minus sign.
      expect(ViewTransform.screenAngle(math.pi / 3), _near(-math.pi / 3));

      // Dragging on the screen from a to b gives the heading from a to b.
      final a = v.toScreen(const MapPoint(1, 1));
      final b = v.toScreen(const MapPoint(2, 3));
      expect(ViewTransform.yawOfScreenVector(b - a), _near(math.atan2(2, 1)));
    });
  });

  group('poses and angles', () {
    test('normalizeAngle wraps into (-pi, pi]', () {
      expect(normalizeAngle(0), _near(0));
      expect(normalizeAngle(math.pi), _near(math.pi));
      expect(normalizeAngle(-math.pi), _near(math.pi));
      expect(normalizeAngle(3 * math.pi), _near(math.pi));
      expect(normalizeAngle(2 * math.pi + 0.1), _near(0.1));
      expect(normalizeAngle(-2 * math.pi - 0.1), _near(-0.1));
      expect(normalizeAngle(1.5 * math.pi), _near(-0.5 * math.pi));
    });

    test('a pose turns and moves points of its own frame', () {
      const pose = MapPose(2, 1, math.pi / 2); // facing map +y
      // 1 m ahead of it is 1 m further up in the map.
      _expectPoint(pose.toMap(const MapPoint(1, 0)), 2, 2);
      // 1 m to its left is towards map -x.
      _expectPoint(pose.toMap(const MapPoint(0, 1)), 1, 1);
      _expectPoint(pose.toLocal(const MapPoint(2, 2)), 1, 0);
      _expectPoint(pose.toLocal(const MapPoint(1, 1)), 0, 1);
    });

    test('rotated turns counter-clockwise', () {
      _expectPoint(const MapPoint(1, 0).rotated(math.pi / 2), 0, 1);
      _expectPoint(const MapPoint(0, 1).rotated(math.pi / 2), -1, 0);
    });

    test('snapAngle catches headings close to the eight main directions', () {
      double deg(double d) => d * math.pi / 180;
      expect(snapAngle(deg(3)), _near(0));
      expect(snapAngle(deg(-4)), _near(0));
      expect(snapAngle(deg(92)), _near(deg(90)));
      expect(snapAngle(deg(47)), _near(deg(45)));
      expect(snapAngle(deg(-133)), _near(deg(-135)));
      // Both sides of the wrap end at pi (never at -pi).
      expect(snapAngle(deg(178)), _near(math.pi));
      expect(snapAngle(deg(-178)), _near(math.pi));
      // Further away than the tolerance: left alone.
      expect(snapAngle(deg(20)), _near(deg(20)));
      expect(snapAngle(deg(5.1)), _near(deg(5.1)));
      expect(snapAngle(deg(-84.5)), _near(deg(-84.5)));
      // The result is always normalised.
      expect(snapAngle(deg(380)), _near(deg(20)));
      expect(snapAngle(deg(362)), _near(0));
    });

    test('snapAngle with another step and tolerance', () {
      double deg(double d) => d * math.pi / 180;
      expect(snapAngle(deg(47), step: math.pi / 2), _near(deg(47)));
      expect(snapAngle(deg(86), step: math.pi / 2), _near(deg(90)));
      expect(snapAngle(deg(80), step: math.pi / 2, tolerance: deg(12)), _near(deg(90)));
      expect(snapAngle(deg(3), tolerance: 0), _near(deg(3)));
    });
  });

  group('rectangles (furniture, no-go areas)', () {
    test('corners without rotation: sizeX is the depth, sizeY the width', () {
      final c = rectCorners(const MapPose(1, 2, 0), 0.8, 1.6);
      _expectPoint(c[0], 1.4, 2.8); // front-left
      _expectPoint(c[1], 1.4, 1.2); // front-right
      _expectPoint(c[2], 0.6, 1.2); // rear-right
      _expectPoint(c[3], 0.6, 2.8); // rear-left
    });

    test('corners turned by 90 degrees', () {
      final c = rectCorners(const MapPose(1, 2, math.pi / 2), 0.8, 1.6);
      // The front now faces map +y; "left" is map -x.
      _expectPoint(c[0], 0.2, 2.4);
      _expectPoint(c[1], 1.8, 2.4);
      _expectPoint(c[2], 1.8, 1.6);
      _expectPoint(c[3], 0.2, 1.6);
    });

    test('corners turned by 30 degrees keep size and centre', () {
      const pose = MapPose(-1.5, 0.75, math.pi / 6);
      final c = rectCorners(pose, 1.0, 2.0);
      // Side lengths.
      expect(c[0].distanceTo(c[1]), _near(2.0));
      expect(c[1].distanceTo(c[2]), _near(1.0));
      expect(c[2].distanceTo(c[3]), _near(2.0));
      expect(c[3].distanceTo(c[0]), _near(1.0));
      // Centre of the corners.
      final cx = c.map((p) => p.x).reduce((a, b) => a + b) / 4;
      final cy = c.map((p) => p.y).reduce((a, b) => a + b) / 4;
      expect(cx, _near(-1.5));
      expect(cy, _near(0.75));
      // The front edge's middle lies along the heading.
      final frontMid = MapPoint((c[0].x + c[1].x) / 2, (c[0].y + c[1].y) / 2);
      _expectPoint(frontMid, -1.5 + 0.5 * math.cos(math.pi / 6), 0.75 + 0.5 * math.sin(math.pi / 6));
      // Explicit value of the front-left corner:
      // centre + R(30°) * (0.5, 1.0)
      _expectPoint(
        c[0],
        -1.5 + 0.5 * math.cos(math.pi / 6) - 1.0 * math.sin(math.pi / 6),
        0.75 + 0.5 * math.sin(math.pi / 6) + 1.0 * math.cos(math.pi / 6),
      );
    });

    test('rotated corners end up at the right place on the screen', () {
      const v = ViewTransform(scale: 100, origin: Offset(500, 500));
      final c = rectCorners(const MapPose(0, 0, math.pi / 2), 2.0, 1.0);
      // Front (map +y) is up on the screen.
      _expectOffset(v.toScreen(c[0]), 450, 400); // front-left = up-left
      _expectOffset(v.toScreen(c[1]), 550, 400); // front-right = up-right
      _expectOffset(v.toScreen(c[2]), 550, 600);
      _expectOffset(v.toScreen(c[3]), 450, 600);
    });

    test('rectContains respects the rotation', () {
      const pose = MapPose(0, 0, math.pi / 4);
      // A long thin rectangle along the diagonal.
      expect(rectContains(pose, 4.0, 0.2, const MapPoint(1, 1)), isTrue);
      expect(rectContains(pose, 4.0, 0.2, const MapPoint(1, -1)), isFalse);
      expect(rectContains(pose, 4.0, 0.2, const MapPoint(2, 2)), isFalse);
      expect(rectContains(pose, 4.0, 0.2, const MapPoint(1, -1), margin: 1.5), isTrue);
    });

    test('resizing drags one corner, the opposite corner stays', () {
      const pose = MapPose(1, 1, 0);
      // Drag the front-left corner from (1.5, 2) to (2.5, 2.5).
      final r = resizeRect(pose, 1.0, 2.0, signX: 1, signY: 1, target: const MapPoint(2.5, 2.5));
      expect(r.sizeX, _near(2.0));
      expect(r.sizeY, _near(2.5));
      final corners = rectCorners(r.center, r.sizeX, r.sizeY);
      _expectPoint(corners[0], 2.5, 2.5); // the dragged corner
      _expectPoint(corners[2], 0.5, 0.0); // the fixed rear-right corner
      expect(r.center.yaw, 0);
    });

    test('resizing a rotated rectangle', () {
      const pose = MapPose(2, -1, math.pi / 3);
      final before = rectCorners(pose, 1.2, 0.8);
      // Drag the rear-right corner outwards by (0.3, -0.2) in its own frame.
      final target = pose.toMap(const MapPoint(-0.6 - 0.3, -0.4 - 0.2));
      final r = resizeRect(pose, 1.2, 0.8, signX: -1, signY: -1, target: target);
      expect(r.sizeX, _near(1.5));
      expect(r.sizeY, _near(1.0));
      expect(r.center.yaw, _near(math.pi / 3));
      final after = rectCorners(r.center, r.sizeX, r.sizeY);
      _expectPoint(after[2], target.x, target.y); // dragged corner
      _expectPoint(after[0], before[0].x, before[0].y); // opposite one
    });

    test('resizing never flips or collapses the rectangle', () {
      const pose = MapPose(0, 0, 0);
      final r = resizeRect(pose, 1.0, 1.0, signX: 1, signY: 1, target: const MapPoint(-5, -5), minSize: 0.2);
      expect(r.sizeX, _near(0.2));
      expect(r.sizeY, _near(0.2));
      final corners = rectCorners(r.center, r.sizeX, r.sizeY);
      _expectPoint(corners[2], -0.5, -0.5); // still fixed
    });

    test('an edge handle changes one dimension only', () {
      const pose = MapPose(0, 0, math.pi / 2);
      final r = resizeRect(pose, 1.0, 2.0, signX: 1, signY: 0, target: const MapPoint(0.3, 1.5));
      expect(r.sizeX, _near(2.0));
      expect(r.sizeY, _near(2.0));
      _expectPoint(r.center.position, 0, 0.5);
    });
  });

  group('robot outline', () {
    test('the origin is origin_to_front behind the front edge', () {
      final o = robotOutline(const MapPose(1, 2, 0), length: 0.30, width: 0.20, originToFront: 0.10);
      _expectPoint(o[0], 1.10, 2.10); // front-left
      _expectPoint(o[1], 1.10, 1.90); // front-right
      _expectPoint(o[2], 0.80, 1.90); // rear-right
      _expectPoint(o[3], 0.80, 2.10); // rear-left
      // The centre of the outline is NOT the pose.
      final cx = o.map((p) => p.x).reduce((a, b) => a + b) / 4;
      expect(cx, _near(0.95));
    });

    test('turned by 90 degrees the front points up', () {
      final o = robotOutline(const MapPose(1, 2, math.pi / 2), length: 0.30, width: 0.20, originToFront: 0.10);
      _expectPoint(o[0], 0.90, 2.10);
      _expectPoint(o[1], 1.10, 2.10);
      _expectPoint(o[2], 1.10, 1.80);
      _expectPoint(o[3], 0.90, 1.80);
    });

    test('an arbitrary heading keeps the front edge at origin_to_front', () {
      const pose = MapPose(-0.4, 0.9, 2.1);
      final o = robotOutline(pose, length: 0.26, width: 0.18, originToFront: 0.15);
      final frontMid = MapPoint((o[0].x + o[1].x) / 2, (o[0].y + o[1].y) / 2);
      final rearMid = MapPoint((o[2].x + o[3].x) / 2, (o[2].y + o[3].y) / 2);
      expect(frontMid.distanceTo(pose.position), _near(0.15));
      expect(rearMid.distanceTo(pose.position), _near(0.11));
      expect((frontMid - pose.position).direction, _near(2.1));
      expect(o[0].distanceTo(o[1]), _near(0.18));
      expect(o[1].distanceTo(o[2]), _near(0.26));
    });
  });

  group('helpers', () {
    test('default approach: in front of the furniture, facing it', () {
      // A sofa 0.8 m deep whose front faces map +y.
      const sofa = MapPose(3, 1, math.pi / 2);
      final a = defaultApproach(sofa, 0.8, 0.3);
      _expectPoint(a.position, 3, 1 + 0.4 + 0.3);
      expect(a.yaw, _near(-math.pi / 2)); // looking back at the sofa
    });

    test('polylineLength', () {
      expect(polylineLength(const []), 0);
      expect(polylineLength(const [1, 1]), 0);
      expect(polylineLength(const [0, 0, 3, 4, 3, 5]), _near(6));
    });

    test('MapRect.around and union', () {
      final r = MapRect.around(const [MapPoint(1, 2), MapPoint(-1, 5), MapPoint(0, 0)])!;
      expect(r, const MapRect(-1, 0, 1, 5));
      expect(r.center, const MapPoint(0, 2.5));
      expect(r.union(const MapRect(0, -1, 3, 1)), const MapRect(-1, -1, 3, 5));
      expect(MapRect.around(const []), isNull);
      expect(r.inflated(1), const MapRect(-2, -1, 2, 6));
    });
  });
}
