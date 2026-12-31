import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'map_raster.dart';

// Changing the cells of a map picture by hand (the clean-up tool). A picture
// is a list of grey values, one byte per cell, top row first; positions are
// "pixel coordinates": x to the right, y down, cell (col, row) covers
// col..col+1 and row..row+1 (see `MapGeometry.mapToPixel`).

/// Whether a grey value counts as a wall.
bool isWallGrey(int v) => v != kGreyUnknown && v < 128;

/// A copy of [grey] with only the three values a saved map may have: every
/// cell becomes wall (0), free floor (254) or not seen (205).
Uint8List toThreeGreys(List<int> grey) {
  final out = Uint8List(grey.length);
  for (var i = 0; i < grey.length; i++) {
    final v = grey[i];
    out[i] = v == kGreyUnknown ? kGreyUnknown : (v < 128 ? kGreyWall : kGreyFree);
  }
  return out;
}

/// Sets to [value] every cell whose centre is at most [radius] cells away
/// from the line from [a] to [b], and every cell the line itself passes
/// through (so that even the thinnest brush leaves no gaps). What lies
/// outside the picture is ignored.
///
/// [onChange] is told the index and the old value of every cell that got a
/// new value. Returns how many cells changed.
int paintSegment(
  Uint8List grey,
  int width,
  int height,
  ui.Offset a,
  ui.Offset b,
  double radius,
  int value, {
  void Function(int index, int before)? onChange,
}) {
  assert(grey.length == width * height);
  var changed = 0;
  void put(int index) {
    final before = grey[index];
    if (before == value) return;
    grey[index] = value;
    changed++;
    onChange?.call(index, before);
  }

  final dx = b.dx - a.dx;
  final dy = b.dy - a.dy;
  final lengthSquared = dx * dx + dy * dy;

  if (radius > 0) {
    final col0 = math.max(0, (math.min(a.dx, b.dx) - radius).floor());
    final col1 = math.min(width - 1, (math.max(a.dx, b.dx) + radius).floor());
    final row0 = math.max(0, (math.min(a.dy, b.dy) - radius).floor());
    final row1 = math.min(height - 1, (math.max(a.dy, b.dy) + radius).floor());
    final limit = radius * radius;
    for (var row = row0; row <= row1; row++) {
      final py = row + 0.5 - a.dy;
      for (var col = col0; col <= col1; col++) {
        final px = col + 0.5 - a.dx;
        // The point of the line that is closest to the centre of the cell.
        var t = lengthSquared == 0 ? 0.0 : (px * dx + py * dy) / lengthSquared;
        if (t < 0) t = 0;
        if (t > 1) t = 1;
        final ex = px - t * dx;
        final ey = py - t * dy;
        if (ex * ex + ey * ey <= limit) put(row * width + col);
      }
    }
  }

  // The cells under the line, in steps of half a cell.
  final steps = math.max(1, (math.sqrt(lengthSquared) * 2).ceil());
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final col = (a.dx + dx * t).floor();
    final row = (a.dy + dy * t).floor();
    if (col >= 0 && col < width && row >= 0 && row < height) put(row * width + col);
  }
  return changed;
}

/// Small groups of wall cells in a map picture.
class Specks {
  Specks(this.groups, this.cells);

  /// How many separate groups were found.
  final int groups;

  /// The indices of all their cells.
  final Int32List cells;

  bool get isEmpty => cells.isEmpty;
}

/// Finds the groups of wall cells that have fewer than [smallerThan] cells.
/// Cells belong to one group when they touch, corners included. Such groups
/// are almost always noise of the lidar (dust, a leg that walked by), not
/// walls.
Specks findSpecks(Uint8List grey, int width, int height, {required int smallerThan}) {
  assert(grey.length == width * height);
  if (smallerThan <= 1) return Specks(0, Int32List(0));
  final seen = Uint8List(grey.length);
  final found = <int>[];
  final stack = <int>[];
  // Only the first cells of a group are kept: a group that grows past the
  // limit is not a speck.
  final group = Int32List(smallerThan);
  var groups = 0;
  for (var start = 0; start < grey.length; start++) {
    if (seen[start] != 0 || !isWallGrey(grey[start])) continue;
    var size = 0;
    seen[start] = 1;
    stack.add(start);
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      if (size < smallerThan) group[size] = i;
      size++;
      final col = i % width;
      final row = i ~/ width;
      for (var r = row - 1; r <= row + 1; r++) {
        if (r < 0 || r >= height) continue;
        for (var c = col - 1; c <= col + 1; c++) {
          if (c < 0 || c >= width) continue;
          final j = r * width + c;
          if (seen[j] != 0 || !isWallGrey(grey[j])) continue;
          seen[j] = 1;
          stack.add(j);
        }
      }
    }
    if (size < smallerThan) {
      groups++;
      for (var k = 0; k < size; k++) {
        found.add(group[k]);
      }
    }
  }
  return Specks(groups, Int32List.fromList(found));
}

/// One change of a picture that can be taken back: which cells, and their
/// values before and after.
class PixelChange {
  PixelChange(this.indices, this.before, this.after)
    : assert(indices.length == before.length && indices.length == after.length);

  final Int32List indices;
  final Uint8List before;
  final Uint8List after;

  int get length => indices.length;

  void apply(Uint8List grey) {
    for (var k = 0; k < indices.length; k++) {
      grey[indices[k]] = after[k];
    }
  }

  void revert(Uint8List grey) {
    for (var k = 0; k < indices.length; k++) {
      grey[indices[k]] = before[k];
    }
  }
}

/// Makes a picture ready to draw from grey values.
typedef GreyImageMaker = Future<ui.Image> Function(Uint8List grey, int width, int height);

/// Turns grey values into a picture in the colours of the map (see
/// `MapColors`), without the detour of a PNG.
Future<ui.Image> greyToMapImage(Uint8List grey, int width, int height) {
  final rgba = Uint8List(width * height * 4);
  for (var i = 0, j = 0; i < grey.length; i++, j += 4) {
    rgba[j] = grey[i];
  }
  recolorMap(rgba);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}
