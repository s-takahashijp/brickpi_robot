import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../geometry/map_geometry.dart';

/// Pixel values of a map picture (see `MapImage` in nav.proto).
const int kMapWall = 0;
const int kMapFree = 254;
const int kMapUnknown = 205;

/// The make-believe home of the demo robot: two rooms with some furniture,
/// stored as a grid of 5 cm cells. It answers the questions a simulated robot
/// has: "is there a wall here?", "how far does the lidar see in this
/// direction?" and "which way leads from A to B?".
class FakeWorld {
  FakeWorld._(this.geometry, this._solid) {
    _clearance = _distanceToSolid();
  }

  /// The standard demo home.
  factory FakeWorld.demoHome() {
    const res = 0.05;
    // 7 m x 5 m of ground, of which the rooms use the middle 6 m x 4 m.
    const g = MapGeometry(width: 140, height: 100, resolution: res, originX: -2.0, originY: -2.0);
    final solid = Uint8List(g.width * g.height);
    void fill(double x0, double y0, double x1, double y1) {
      final c0 = ((x0 - g.originX) / res).round();
      final c1 = ((x1 - g.originX) / res).round();
      final r0 = ((y0 - g.originY) / res).round();
      final r1 = ((y1 - g.originY) / res).round();
      for (var r = r0; r < r1; r++) {
        for (var c = c0; c < c1; c++) {
          if (c >= 0 && c < g.width && r >= 0 && r < g.height) {
            solid[r * g.width + c] = 1;
          }
        }
      }
    }

    const t = 0.10; // wall thickness
    // Outer walls: inner faces at x = -1.5 .. 4.5 and y = -1.5 .. 2.5.
    fill(-1.5 - t, -1.5 - t, 4.5 + t, -1.5); // bottom
    fill(-1.5 - t, 2.5, 4.5 + t, 2.5 + t); // top
    fill(-1.5 - t, -1.5 - t, -1.5, 2.5 + t); // left
    fill(4.5, -1.5 - t, 4.5 + t, 2.5 + t); // right
    // Wall between living room and bedroom with a 0.9 m doorway.
    fill(2.5, 0.4, 2.5 + t, 2.5);
    fill(2.5, -1.5, 2.5 + t, -0.5);
    // Furniture (what the lidar sees of it).
    fill(-0.6, 1.65, 1.2, 2.45); // sofa
    fill(0.85, 0.6, 1.75, 1.2); // table
    fill(-0.1, -1.5, 1.1, -1.15); // TV board
    fill(2.05, 2.05, 2.35, 2.35); // plant
    fill(3.4, 0.55, 4.4, 2.45); // bed
    fill(3.0, -1.45, 4.2, -0.95); // desk
    return FakeWorld._(g, solid);
  }

  /// Where the ground-truth grid lies in the map frame. Rows are counted from
  /// the bottom here (row 0 = smallest y), unlike in a map picture.
  final MapGeometry geometry;
  final Uint8List _solid;

  /// For every cell: distance to the nearest solid cell, in cells (capped).
  late final Uint8List _clearance;

  static const int _clearanceCap = 40;

  int get width => geometry.width;
  int get height => geometry.height;
  double get resolution => geometry.resolution;

  int _col(double x) => ((x - geometry.originX) / resolution).floor();
  int _row(double y) => ((y - geometry.originY) / resolution).floor();
  bool _inside(int c, int r) => c >= 0 && c < width && r >= 0 && r < height;

  bool isSolidCell(int c, int r) => !_inside(c, r) || _solid[r * width + c] != 0;

  /// Whether there is a wall or a piece of furniture at this point.
  bool isSolid(double x, double y) => isSolidCell(_col(x), _row(y));

  /// Distance from this point to the nearest wall or furniture, in metres
  /// (accurate to about one cell, capped at 2 m).
  double clearanceAt(double x, double y) {
    final c = _col(x);
    final r = _row(y);
    if (!_inside(c, r)) return 0;
    return _clearance[r * width + c] * resolution;
  }

  /// Whether a robot whose body is a disc of [radius] can stand here.
  bool canStand(double x, double y, double radius) => clearanceAt(x, y) > radius;

  Uint8List _distanceToSolid() {
    final dist = Uint8List(width * height)..fillRange(0, width * height, _clearanceCap);
    final queue = Queue<int>();
    for (var i = 0; i < _solid.length; i++) {
      if (_solid[i] != 0) {
        dist[i] = 0;
        queue.add(i);
      }
    }
    // Breadth-first with 4-neighbours: a city-block distance, good enough.
    while (queue.isNotEmpty) {
      final i = queue.removeFirst();
      final d = dist[i];
      if (d >= _clearanceCap) continue;
      final c = i % width;
      final r = i ~/ width;
      void visit(int nc, int nr) {
        if (!_inside(nc, nr)) return;
        final j = nr * width + nc;
        if (dist[j] > d + 1) {
          dist[j] = d + 1;
          queue.add(j);
        }
      }

      visit(c + 1, r);
      visit(c - 1, r);
      visit(c, r + 1);
      visit(c, r - 1);
    }
    return dist;
  }

  /// How far a lidar beam from ([x], [y]) in direction [angle] travels before
  /// it hits something; [maxRange] when it hits nothing.
  double castRay(double x, double y, double angle, double maxRange) {
    final dx = math.cos(angle);
    final dy = math.sin(angle);
    final step = resolution / 2;
    for (var d = step; d < maxRange; d += step) {
      if (isSolid(x + dx * d, y + dy * d)) return d;
    }
    return maxRange;
  }

  /// A way from [from] to [to] that keeps [radius] away from walls and out
  /// of the [blocked] rectangles (furniture and no-go areas the user has
  /// drawn), as points a few centimetres apart; null when there is none.
  List<MapPoint>? planPath(MapPoint from, MapPoint to, double radius, {List<BlockedRect> blocked = const []}) {
    final need = (radius / resolution).ceil() + 1;
    Uint8List? mask;
    if (blocked.isNotEmpty) {
      mask = Uint8List(width * height);
      for (var r = 0; r < height; r++) {
        for (var c = 0; c < width; c++) {
          final p = MapPoint(geometry.originX + (c + 0.5) * resolution, geometry.originY + (r + 0.5) * resolution);
          for (final b in blocked) {
            if (rectContains(b.center, b.sizeX, b.sizeY, p, margin: radius)) {
              mask[r * width + c] = 1;
              break;
            }
          }
        }
      }
    }
    bool open(int c, int r) =>
        _inside(c, r) && _clearance[r * width + c] >= need && (mask == null || mask[r * width + c] == 0);

    final start = _nearestOpen(_col(from.x), _row(from.y), open, 12);
    final goal = _nearestOpen(_col(to.x), _row(to.y), open, 6);
    if (start == null || goal == null) return null;

    // Breadth-first search from the goal over the 8 neighbours; the
    // result is the number of steps to the goal for every reachable cell.
    final steps = Int32List(width * height)..fillRange(0, width * height, -1);
    final queue = Queue<int>()..add(goal);
    steps[goal] = 0;
    const nb = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
      [1, 1],
      [1, -1],
      [-1, 1],
      [-1, -1],
    ];
    while (queue.isNotEmpty) {
      final i = queue.removeFirst();
      if (i == start) break;
      final c = i % width;
      final r = i ~/ width;
      for (final n in nb) {
        final nc = c + n[0];
        final nr = r + n[1];
        if (!open(nc, nr)) continue;
        // No cutting of corners on diagonal steps.
        if (n[0] != 0 && n[1] != 0 && (!open(c + n[0], r) || !open(c, r + n[1]))) {
          continue;
        }
        final j = nr * width + nc;
        if (steps[j] < 0) {
          steps[j] = steps[i] + 1;
          queue.add(j);
        }
      }
    }
    if (steps[start] < 0) return null;

    // Walk downhill from the start to the goal.
    final cells = <int>[start];
    var cur = start;
    while (cur != goal) {
      final c = cur % width;
      final r = cur ~/ width;
      var best = -1;
      var bestSteps = steps[cur];
      for (final n in nb) {
        final nc = c + n[0];
        final nr = r + n[1];
        if (!open(nc, nr)) continue;
        if (n[0] != 0 && n[1] != 0 && (!open(c + n[0], r) || !open(c, r + n[1]))) {
          continue;
        }
        final j = nr * width + nc;
        if (steps[j] >= 0 && steps[j] < bestSteps) {
          bestSteps = steps[j];
          best = j;
        }
      }
      if (best < 0) return null;
      cells.add(best);
      cur = best;
    }

    MapPoint center(int i) =>
        MapPoint(geometry.originX + (i % width + 0.5) * resolution, geometry.originY + (i ~/ width + 0.5) * resolution);

    // Straighten: keep only the corners that are needed.
    final raw = <MapPoint>[from, ...cells.map(center), to];
    bool clear(MapPoint a, MapPoint b) {
      final n = math.max(1, (a.distanceTo(b) / (resolution / 2)).ceil());
      for (var k = 0; k <= n; k++) {
        final p = a + (b - a) * (k / n);
        if (!open(_col(p.x), _row(p.y))) return false;
      }
      return true;
    }

    final corners = <MapPoint>[raw.first];
    var anchor = 0;
    while (anchor < raw.length - 1) {
      var next = raw.length - 1;
      while (next > anchor + 1 && !clear(raw[anchor], raw[next])) {
        next--;
      }
      corners.add(raw[next]);
      anchor = next;
    }

    // Points every 10 cm so the path can be drawn and followed smoothly.
    final path = <MapPoint>[corners.first];
    for (var k = 1; k < corners.length; k++) {
      final a = corners[k - 1];
      final b = corners[k];
      final n = math.max(1, (a.distanceTo(b) / 0.10).ceil());
      for (var s = 1; s <= n; s++) {
        path.add(a + (b - a) * (s / n));
      }
    }
    return path;
  }

  int? _nearestOpen(int c0, int r0, bool Function(int c, int r) open, int maxRing) {
    if (open(c0, r0)) return r0 * width + c0;
    for (var ring = 1; ring <= maxRing; ring++) {
      int? best;
      var bestD = 1 << 30;
      for (var dr = -ring; dr <= ring; dr++) {
        for (var dc = -ring; dc <= ring; dc++) {
          if (dr.abs() != ring && dc.abs() != ring) continue;
          final c = c0 + dc;
          final r = r0 + dr;
          if (!open(c, r)) continue;
          final d = dc * dc + dr * dr;
          if (d < bestD) {
            bestD = d;
            best = r * width + c;
          }
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  /// The complete map of this home as a map picture (top row first): free
  /// floor, walls, and "not seen" outside the walls and inside furniture.
  Uint8List renderFullMap() {
    final px = Uint8List(width * height)..fillRange(0, width * height, kMapUnknown);
    // Floor: everything that can be reached from the middle of the living room.
    final seen = Uint8List(width * height);
    final queue = Queue<int>();
    final startC = _col(0);
    final startR = _row(0);
    queue.add(startR * width + startC);
    seen[startR * width + startC] = 1;
    while (queue.isNotEmpty) {
      final i = queue.removeFirst();
      final c = i % width;
      final r = i ~/ width;
      px[(height - 1 - r) * width + c] = kMapFree;
      void visit(int nc, int nr) {
        if (!_inside(nc, nr)) return;
        final j = nr * width + nc;
        if (seen[j] != 0) return;
        seen[j] = 1;
        if (_solid[j] != 0) {
          // The surface of a wall is seen, what lies behind it is not.
          px[(height - 1 - nr) * width + nc] = kMapWall;
        } else {
          queue.add(j);
        }
      }

      visit(c + 1, r);
      visit(c - 1, r);
      visit(c, r + 1);
      visit(c, r - 1);
    }
    return px;
  }
}

/// A rectangle the planner must keep out of (see [rectCorners] for the
/// meaning of the numbers).
class BlockedRect {
  const BlockedRect(this.center, this.sizeX, this.sizeY);
  final MapPose center;
  final double sizeX;
  final double sizeY;
}

/// What a robot has seen so far while building a map: a picture of the same
/// size as the world that starts as "not seen" everywhere.
class ExploredMap {
  ExploredMap(this.world)
    : _px = Uint8List(world.width * world.height)..fillRange(0, world.width * world.height, kMapUnknown);

  final FakeWorld world;

  /// Top row first, like a map picture.
  final Uint8List _px;
  int _minC = 1 << 30;
  int _maxC = -1;
  int _minR = 1 << 30;
  int _maxR = -1;

  /// Increases whenever a pixel changes.
  int revision = 0;

  bool get isEmpty => _maxC < 0;

  void _set(int c, int rowFromBottom, int value) {
    if (c < 0 || c >= world.width || rowFromBottom < 0 || rowFromBottom >= world.height) {
      return;
    }
    final row = world.height - 1 - rowFromBottom;
    final i = row * world.width + c;
    // A wall that was seen once stays a wall.
    if (_px[i] == value || (_px[i] == kMapWall && value == kMapFree)) return;
    _px[i] = value;
    revision++;
    if (c < _minC) _minC = c;
    if (c > _maxC) _maxC = c;
    if (row < _minR) _minR = row;
    if (row > _maxR) _maxR = row;
  }

  /// Marks what one lidar beam of length [range] from ([x], [y]) shows: free
  /// floor along the beam and, when [hit], an obstacle at its end.
  void addBeam(double x, double y, double angle, double range, bool hit) {
    final res = world.resolution;
    final dx = math.cos(angle);
    final dy = math.sin(angle);
    final ox = world.geometry.originX;
    final oy = world.geometry.originY;
    for (var d = 0.0; d < range - res / 2; d += res / 2) {
      _set(((x + dx * d - ox) / res).floor(), ((y + dy * d - oy) / res).floor(), kMapFree);
    }
    if (hit) {
      _set(
        ((x + dx * (range + res / 4) - ox) / res).floor(),
        ((y + dy * (range + res / 4) - oy) / res).floor(),
        kMapWall,
      );
    }
  }

  /// The part seen so far (plus a margin) as a picture and where it lies.
  ({MapGeometry geometry, Uint8List pixels}) snapshot({int margin = 8}) {
    final w = world.width;
    final h = world.height;
    if (isEmpty) {
      return (
        geometry: MapGeometry(width: 1, height: 1, resolution: world.resolution, originX: 0, originY: 0),
        pixels: Uint8List.fromList(const [kMapUnknown]),
      );
    }
    final c0 = math.max(0, _minC - margin);
    final c1 = math.min(w - 1, _maxC + margin);
    final r0 = math.max(0, _minR - margin);
    final r1 = math.min(h - 1, _maxR + margin);
    final cw = c1 - c0 + 1;
    final ch = r1 - r0 + 1;
    final out = Uint8List(cw * ch);
    for (var r = 0; r < ch; r++) {
      out.setRange(r * cw, (r + 1) * cw, _px, (r0 + r) * w + c0);
    }
    return (
      geometry: MapGeometry(
        width: cw,
        height: ch,
        resolution: world.resolution,
        originX: world.geometry.originX + c0 * world.resolution,
        // Row r1 is the lowest row of the cut-out.
        originY: world.geometry.originY + (h - 1 - r1) * world.resolution,
      ),
      pixels: out,
    );
  }
}

/// A small preview of a map picture: every pixel of the preview shows the
/// darkest pixel of the block it stands for, so thin walls stay visible.
({int width, int height, Uint8List pixels}) shrinkMap(int width, int height, Uint8List pixels, {int maxSide = 96}) {
  final factor = math.max(1, (math.max(width, height) / maxSide).ceil());
  final tw = (width / factor).ceil();
  final th = (height / factor).ceil();
  final out = Uint8List(tw * th);
  for (var ty = 0; ty < th; ty++) {
    for (var tx = 0; tx < tw; tx++) {
      var darkest = 255;
      var unknown = 0;
      var count = 0;
      for (var y = ty * factor; y < math.min(height, (ty + 1) * factor); y++) {
        for (var x = tx * factor; x < math.min(width, (tx + 1) * factor); x++) {
          final v = pixels[y * width + x];
          count++;
          if (v == kMapUnknown) {
            unknown++;
          } else if (v < darkest) {
            darkest = v;
          }
        }
      }
      out[ty * tw + tx] = unknown == count ? kMapUnknown : darkest;
    }
  }
  return (width: tw, height: th, pixels: out);
}
