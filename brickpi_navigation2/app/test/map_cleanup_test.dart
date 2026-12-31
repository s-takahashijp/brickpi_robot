import 'dart:io' show zlib;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:brickpi_nav_app/src/api/fake/png_encoder.dart';
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:brickpi_nav_app/src/map/grey_png.dart';
import 'package:brickpi_nav_app/src/map/map_pixels.dart';
import 'package:brickpi_nav_app/src/map/map_raster.dart';
import 'package:brickpi_nav_app/src/state/map_cleanup_model.dart';
import 'package:flutter_test/flutter_test.dart';

const int _w = kGreyWall;
const int _f = kGreyFree;
const int _u = kGreyUnknown;

/// A picture of [width] x [height] cells, all of them [value].
Uint8List _filled(int width, int height, [int value = _f]) =>
    Uint8List(width * height)..fillRange(0, width * height, value);

/// A picture from rows of text: `#` wall, `.` free floor, `?` not seen.
Uint8List _picture(List<String> rows) {
  final out = Uint8List(rows.length * rows.first.length);
  for (var r = 0; r < rows.length; r++) {
    expect(rows[r].length, rows.first.length, reason: 'row $r');
    for (var c = 0; c < rows[r].length; c++) {
      out[r * rows.first.length + c] = switch (rows[r][c]) {
        '#' => _w,
        '?' => _u,
        _ => _f,
      };
    }
  }
  return out;
}

List<String> _rows(Uint8List grey, int width) => [
  for (var r = 0; r < grey.length ~/ width; r++)
    [
      for (var c = 0; c < width; c++)
        switch (grey[r * width + c]) {
          _w => '#',
          _u => '?',
          _ => '.',
        },
    ].join(),
];

int _count(Uint8List grey, int value) => grey.where((v) => v == value).length;

/// A PNG as a real encoder writes it: compressed, with a filter per row.
Uint8List _compressedPng(int width, int height, Uint8List pixels, {int colourType = 0}) {
  final raw = BytesBuilder();
  for (var row = 0; row < height; row++) {
    final filter = row % 5;
    raw.addByte(filter);
    for (var x = 0; x < width; x++) {
      final v = pixels[row * width + x];
      final left = x == 0 ? 0 : pixels[row * width + x - 1];
      final up = row == 0 ? 0 : pixels[(row - 1) * width + x];
      final upLeft = (row == 0 || x == 0) ? 0 : pixels[(row - 1) * width + x - 1];
      final int predicted;
      switch (filter) {
        case 1:
          predicted = left;
        case 2:
          predicted = up;
        case 3:
          predicted = (left + up) >> 1;
        case 4:
          final p = left + up - upLeft;
          final pa = (p - left).abs();
          final pb = (p - up).abs();
          final pc = (p - upLeft).abs();
          predicted = (pa <= pb && pa <= pc) ? left : (pb <= pc ? up : upLeft);
        default:
          predicted = 0;
      }
      raw.addByte((v - predicted) & 0xFF);
    }
  }
  final out = BytesBuilder()..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    out
      ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
      ..add(type.codeUnits)
      ..add(data)
      ..add(const [0, 0, 0, 0]); // the checksum is not looked at
  }

  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, colourType);
  chunk('IHDR', header.buffer.asUint8List());
  final packed = zlib.encode(raw.toBytes());
  // In two pieces, as large pictures are written.
  chunk('IDAT', packed.sublist(0, packed.length ~/ 2));
  chunk('IDAT', packed.sublist(packed.length ~/ 2));
  chunk('IEND', const []);
  return out.toBytes();
}

void main() {
  group('reading the grey values of a map PNG', () {
    /// A picture with long runs and with noise, like a map.
    Uint8List sample(int width, int height) {
      final px = Uint8List(width * height);
      var seed = 7;
      for (var i = 0; i < px.length; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
        final row = i ~/ width;
        px[i] = row < height ~/ 3 ? _u : (seed % 17 == 0 ? _w : (seed % 23 == 0 ? seed & 0xFF : _f));
      }
      return px;
    }

    test('a PNG of the demo robot (not compressed) comes back value for value', () {
      final px = sample(140, 100);
      final picture = decodeGreyPng(encodeGreyPng(140, 100, px))!;
      expect(picture.width, 140);
      expect(picture.height, 100);
      expect(picture.pixels, px);
    });

    test('a compressed PNG with every row filter comes back value for value', () {
      final px = sample(97, 61);
      final picture = decodeGreyPng(_compressedPng(97, 61, px))!;
      expect(picture.width, 97);
      expect(picture.height, 61);
      expect(picture.pixels, px);
    });

    test('a large picture needs more than one stored block', () {
      final px = sample(400, 400);
      expect(decodeGreyPng(encodeGreyPng(400, 400, px))!.pixels, px);
      expect(decodeGreyPng(_compressedPng(400, 400, px))!.pixels, px);
    });

    test('what is not a plain grey PNG is left to the platform (null)', () {
      expect(decodeGreyPng(Uint8List(0)), isNull);
      expect(decodeGreyPng(Uint8List.fromList(List.filled(64, 7))), isNull);
      // A colour picture.
      expect(decodeGreyPng(_compressedPng(4, 4, _filled(4, 4), colourType: 2)), isNull);
      // Cut off in the middle.
      final whole = encodeGreyPng(20, 20, _filled(20, 20));
      expect(decodeGreyPng(Uint8List.sublistView(whole, 0, whole.length ~/ 2)), isNull);
    });
  });

  group('three grey values', () {
    test('in-between greys become wall or floor, "not seen" stays', () {
      expect(toThreeGreys([0, 1, 100, 127, 128, 200, 205, 206, 254, 255]), [_w, _w, _w, _w, _f, _f, _u, _f, _f, _f]);
    });
  });

  group('drawing a stroke', () {
    test('a dab fills a disc around the point', () {
      final grey = _filled(9, 9, _w);
      final changed = paintSegment(grey, 9, 9, const ui.Offset(4.5, 4.5), const ui.Offset(4.5, 4.5), 2, _f);
      expect(_rows(grey, 9), [
        '#########',
        '#########',
        '####.####',
        '###...###',
        '##.....##',
        '###...###',
        '####.####',
        '#########',
        '#########',
      ]);
      // The centres of 1 + 3 + 5 + 3 + 1 cells are at most 2 cells away.
      expect(changed, 13);
      expect(_count(grey, _f), 13);
    });

    test('a line has no gaps, however far the two points are apart', () {
      for (final radius in [0.5, 1.2, 2.5]) {
        final grey = _filled(60, 40);
        paintSegment(grey, 60, 40, const ui.Offset(3.2, 4.1), const ui.Offset(55.7, 33.3), radius, _w);
        // Every column between the ends has a wall cell, and each one touches
        // one in the next column: nothing can slip through.
        var previous = <int>[];
        for (var col = 3; col <= 55; col++) {
          final rows = [
            for (var row = 0; row < 40; row++)
              if (grey[row * 60 + col] == _w) row,
          ];
          expect(rows, isNotEmpty, reason: 'radius $radius, column $col');
          if (previous.isNotEmpty) {
            expect(
              rows.any((r) => previous.any((p) => (p - r).abs() <= 1)),
              isTrue,
              reason: 'radius $radius, column $col',
            );
          }
          previous = rows;
        }
      }
    });

    test('the thinnest brush still marks every cell under the line', () {
      final grey = _filled(12, 3);
      // Along the lower edge of the middle row: no centre is within reach.
      paintSegment(grey, 12, 3, const ui.Offset(1.5, 1.95), const ui.Offset(10.5, 1.95), 0.01, _w);
      expect(_rows(grey, 12), ['............', '.##########.', '............']);
    });

    test('a wide stroke is as wide as the brush', () {
      final grey = _filled(30, 15);
      paintSegment(grey, 30, 15, const ui.Offset(5, 7.5), const ui.Offset(25, 7.5), 2.5, _w);
      // In the middle of the stroke: 5 cells high (centres within 2.5 cells).
      final rows = [
        for (var row = 0; row < 15; row++)
          if (grey[row * 30 + 15] == _w) row,
      ];
      expect(rows, [5, 6, 7, 8, 9]);
    });

    test('what lies outside the picture is ignored', () {
      final grey = _filled(8, 6, _w);
      // Across the corner, starting and ending outside.
      final changed = paintSegment(grey, 8, 6, const ui.Offset(-2, 3.5), const ui.Offset(3.5, -2), 1.5, _f);
      expect(changed, greaterThan(0));
      expect(grey[0], _f, reason: 'the corner cell lies under the stroke');
      expect(grey[5 * 8 + 7], _w, reason: 'the opposite corner is far away');

      // Wholly outside: nothing happens, nothing breaks.
      final untouched = _filled(8, 6, _w);
      expect(paintSegment(untouched, 8, 6, const ui.Offset(-30, -30), const ui.Offset(-20, -25), 3, _f), 0);
      expect(paintSegment(untouched, 8, 6, const ui.Offset(100, 3), const ui.Offset(200, 3), 3, _f), 0);
      expect(_count(untouched, _w), 48);

      // Along each edge.
      for (final (a, b) in const [
        (ui.Offset(-2, 0.2), ui.Offset(12, 0.2)),
        (ui.Offset(-2, 5.9), ui.Offset(12, 5.9)),
        (ui.Offset(0.1, -3), ui.Offset(0.1, 9)),
        (ui.Offset(7.9, -3), ui.Offset(7.9, 9)),
      ]) {
        final edge = _filled(8, 6, _w);
        expect(paintSegment(edge, 8, 6, a, b, 0.6, _f), greaterThan(0), reason: '$a - $b');
      }
    });

    test('only cells that really change are reported, with their old value', () {
      final grey = _picture(['..#?', '..#?']);
      final seen = <int, int>{};
      final changed = paintSegment(
        grey,
        4,
        2,
        const ui.Offset(0.5, 0.5),
        const ui.Offset(3.5, 0.5),
        0.4,
        _f,
        onChange: (index, before) => seen[index] = before,
      );
      expect(changed, 2);
      expect(seen, {2: _w, 3: _u});
      expect(_rows(grey, 4), ['....', '..#?']);
    });
  });

  group('finding small specks', () {
    test('groups smaller than the limit are found, larger ones are not', () {
      final grey = _picture([
        '##########',
        '#........#',
        '#.#...##.#',
        '#......#.#',
        '#.#......#',
        '#..#.....#',
        '#....###.#',
        '#....###.#',
        '#........#',
        '##########',
      ]);
      // One cell; three cells; two cells that touch at a corner; six cells;
      // and the wall around the room.
      var specks = findSpecks(grey, 10, 10, smallerThan: 6);
      expect(specks.groups, 3);
      expect(specks.cells.toList()..sort(), [22, 26, 27, 37, 42, 53]);

      specks = findSpecks(grey, 10, 10, smallerThan: 7);
      expect(specks.groups, 4);
      expect(specks.cells.length, 12);

      specks = findSpecks(grey, 10, 10, smallerThan: 3);
      expect(specks.groups, 2, reason: 'the single cell and the diagonal pair');
      expect(specks.cells.toList()..sort(), [22, 42, 53]);

      specks = findSpecks(grey, 10, 10, smallerThan: 2);
      expect(specks.cells, [22]);

      // The picture itself is not changed by looking.
      expect(_count(grey, _w), 36 + 12);
    });

    test('a speck that touches a wall, even at a corner, belongs to the wall', () {
      final grey = _picture(['#######', '#.....#', '#.....#', '##....#', '#.#...#', '#######']);
      expect(findSpecks(grey, 7, 6, smallerThan: 6).isEmpty, isTrue);
    });

    test('specks at the edge and in the unknown area, and an empty picture', () {
      final grey = _picture(['#...?', '....?', '..?#?', '#...#']);
      final specks = findSpecks(grey, 5, 4, smallerThan: 3);
      // Top left, bottom left, and the pair at the right edge (diagonal).
      expect(specks.groups, 3);
      expect(specks.cells.toList()..sort(), [0, 13, 15, 19]);
      expect(findSpecks(_filled(5, 4), 5, 4, smallerThan: 6).isEmpty, isTrue);
      expect(findSpecks(_filled(5, 4, _u), 5, 4, smallerThan: 6).isEmpty, isTrue);
      // A limit of one cell or less removes nothing.
      expect(findSpecks(grey, 5, 4, smallerThan: 1).isEmpty, isTrue);
    });

    test('a 400 x 400 map with many specks is done quickly', () {
      final grey = _filled(400, 400);
      for (var i = 0; i < 400; i++) {
        grey[i] = _w; // a long wall
        grey[(5 + (i % 390)) * 400 + (i * 37) % 400] = _w;
      }
      final watch = Stopwatch()..start();
      final specks = findSpecks(grey, 400, 400, smallerThan: 6);
      expect(watch.elapsedMilliseconds, lessThan(500));
      expect(specks.groups, greaterThan(100));
      expect(specks.cells.every((i) => i >= 400), isTrue, reason: 'the long wall stays');
    });
  });

  group('the clean-up model', () {
    // 2 m x 1 m at 5 cm; (0, 0) is the lower-left corner.
    const geometry = MapGeometry(width: 40, height: 20, resolution: 0.05, originX: 0, originY: 0);

    MapCleanupModel walls() => MapCleanupModel(geometry: geometry, pixels: _filled(40, 20, _w));

    int at(MapCleanupModel m, MapPoint p) {
      final cell = geometry.cellAt(p)!;
      return m.pixels[cell.row * geometry.width + cell.col];
    }

    test('a stroke follows the finger and is one step of undo', () {
      final m = walls();
      var notified = 0;
      m.addListener(() => notified++);
      final revisions = <int>[];
      m.pixelsRevision.addListener(() => revisions.add(m.pixelsRevision.value));

      expect(m.tool, CleanupTool.erase);
      expect(m.dirty, isFalse);
      expect(m.canUndo, isFalse);

      m.beginStroke(const MapPoint(0.3, 0.5));
      expect(m.strokeActive, isTrue);
      expect(at(m, const MapPoint(0.3, 0.5)), _f);
      m.extendStroke(const MapPoint(1.0, 0.5));
      m.extendStroke(const MapPoint(1.7, 0.5));
      expect(notified, 0, reason: 'only the picture changes during a stroke');
      expect(revisions.length, 3);
      m.endStroke();
      expect(notified, 1);
      expect(m.strokeActive, isFalse);

      // Free all along the way, walls above and below.
      for (var x = 0.3; x <= 1.7; x += 0.05) {
        expect(at(m, MapPoint(x, 0.5)), _f, reason: 'x = $x');
      }
      expect(at(m, const MapPoint(1.0, 0.8)), _w);
      expect(at(m, const MapPoint(1.0, 0.2)), _w);
      expect(m.dirty, isTrue);
      expect(m.canUndo, isTrue);
      expect(m.canRedo, isFalse);

      final drawn = Uint8List.fromList(m.pixels);
      m.undo();
      expect(_count(m.pixels, _w), 800, reason: 'the whole stroke is taken back at once');
      expect(m.dirty, isFalse);
      expect(m.canUndo, isFalse);
      expect(m.canRedo, isTrue);
      m.redo();
      expect(m.pixels, drawn);
      expect(m.dirty, isTrue);
    });

    test('the brush is as wide as chosen, in metres', () {
      for (final (brush, cells) in const [(BrushSize.small, 1), (BrushSize.medium, 3), (BrushSize.large, 5)]) {
        final m = walls()..brush = brush;
        // Along the middle of a row of cells.
        m
          ..beginStroke(const MapPoint(0.5, 0.525))
          ..extendStroke(const MapPoint(1.5, 0.525))
          ..endStroke();
        final col = geometry.cellAt(const MapPoint(1.0, 0.525))!.col;
        final high = [
          for (var row = 0; row < 20; row++)
            if (m.pixels[row * 40 + col] == _f) row,
        ];
        expect(high.length, cells, reason: '$brush');
      }
    });

    test('each tool writes its own value; "move" draws nothing', () {
      final m = MapCleanupModel(geometry: geometry, pixels: _filled(40, 20));
      m
        ..tool = CleanupTool.wall
        ..beginStroke(const MapPoint(0.5, 0.5))
        ..endStroke();
      expect(at(m, const MapPoint(0.5, 0.5)), _w);
      m
        ..tool = CleanupTool.unknown
        ..beginStroke(const MapPoint(1.0, 0.5))
        ..endStroke();
      expect(at(m, const MapPoint(1.0, 0.5)), _u);
      m
        ..tool = CleanupTool.erase
        ..beginStroke(const MapPoint(0.5, 0.5))
        ..endStroke();
      expect(at(m, const MapPoint(0.5, 0.5)), _f);

      final before = Uint8List.fromList(m.pixels);
      m
        ..tool = CleanupTool.move
        ..beginStroke(const MapPoint(1.5, 0.5))
        ..extendStroke(const MapPoint(1.8, 0.5))
        ..endStroke();
      expect(m.strokeActive, isFalse);
      expect(m.pixels, before);
    });

    test('a stroke that changes nothing is no step; one outside the map does no harm', () {
      final m = MapCleanupModel(geometry: geometry, pixels: _filled(40, 20));
      m
        ..beginStroke(const MapPoint(0.5, 0.5)) // erasing free floor
        ..extendStroke(const MapPoint(1.0, 0.5))
        ..endStroke();
      expect(m.canUndo, isFalse);
      expect(m.dirty, isFalse);

      m
        ..tool = CleanupTool.wall
        ..beginStroke(const MapPoint(-3, -3))
        ..extendStroke(const MapPoint(-1, 5))
        ..endStroke();
      expect(m.canUndo, isFalse);

      // From outside across the map and out again: only the part inside.
      m
        ..beginStroke(const MapPoint(-1, 0.5))
        ..extendStroke(const MapPoint(3, 0.5))
        ..endStroke();
      expect(at(m, const MapPoint(0.01, 0.5)), _w);
      expect(at(m, const MapPoint(1.99, 0.5)), _w);
      expect(m.canUndo, isTrue);
      m.undo();
      expect(_count(m.pixels, _w), 0);
    });

    test('a cancelled stroke leaves no trace', () {
      final m = walls();
      m
        ..beginStroke(const MapPoint(0.3, 0.5))
        ..extendStroke(const MapPoint(1.0, 0.5));
      expect(_count(m.pixels, _f), greaterThan(0));
      m.cancelStroke();
      expect(_count(m.pixels, _w), 800);
      expect(m.canUndo, isFalse);
      expect(m.dirty, isFalse);
      // What comes after the cancel no longer draws.
      m
        ..extendStroke(const MapPoint(1.5, 0.5))
        ..endStroke();
      expect(_count(m.pixels, _w), 800);
    });

    test('a stroke over the same cells twice remembers the first value', () {
      final m = MapCleanupModel(geometry: geometry, pixels: _picture([for (var r = 0; r < 20; r++) '#?' * 20]));
      final before = Uint8List.fromList(m.pixels);
      m
        ..beginStroke(const MapPoint(0.3, 0.5))
        ..extendStroke(const MapPoint(1.0, 0.5))
        ..extendStroke(const MapPoint(0.3, 0.5))
        ..endStroke();
      m.undo();
      expect(m.pixels, before);
    });

    test('at least 30 steps can be taken back, and redone', () {
      expect(MapCleanupModel.maxUndo, greaterThanOrEqualTo(30));
      final m = walls();
      final states = <Uint8List>[Uint8List.fromList(m.pixels)];
      for (var i = 0; i < 30; i++) {
        final p = MapPoint(0.1 + i * 0.06, 0.1 + (i % 4) * 0.2);
        m
          ..brush = BrushSize.values[i % 3]
          ..beginStroke(p)
          ..extendStroke(MapPoint(p.x + 0.1, p.y))
          ..endStroke();
        states.add(Uint8List.fromList(m.pixels));
      }
      for (var i = 29; i >= 0; i--) {
        expect(m.canUndo, isTrue, reason: 'step $i');
        m.undo();
        expect(m.pixels, states[i], reason: 'step $i');
      }
      expect(m.canUndo, isFalse);
      expect(m.dirty, isFalse);
      for (var i = 1; i <= 30; i++) {
        m.redo();
        expect(m.pixels, states[i], reason: 'step $i');
      }
      expect(m.canRedo, isFalse);

      // A new stroke after an undo drops what could be redone.
      m.undo();
      m
        ..beginStroke(const MapPoint(1.9, 0.9))
        ..endStroke();
      expect(m.canRedo, isFalse);
    });

    test('older steps than the limit are forgotten, the newest stay', () {
      final m = walls()..brush = BrushSize.small;
      for (var i = 0; i < MapCleanupModel.maxUndo + 5; i++) {
        m
          ..beginStroke(MapPoint(0.025 + (i % 40) * 0.05, 0.025 + (i ~/ 40) * 0.05))
          ..endStroke();
      }
      var undone = 0;
      while (m.canUndo) {
        m.undo();
        undone++;
      }
      expect(undone, MapCleanupModel.maxUndo);
      expect(_count(m.pixels, _f), 5);
      expect(m.dirty, isTrue, reason: 'the first five strokes cannot be taken back');
    });

    test('"saved" follows undo and redo', () {
      final m = walls();
      void dab(double x) => m
        ..beginStroke(MapPoint(x, 0.5))
        ..endStroke();
      dab(0.3);
      dab(0.8);
      m.markSaved();
      expect(m.dirty, isFalse);
      dab(1.3);
      expect(m.dirty, isTrue);
      m.undo();
      expect(m.dirty, isFalse, reason: 'back at what was saved');
      m.undo();
      expect(m.dirty, isTrue, reason: 'before what was saved');
      m.redo();
      expect(m.dirty, isFalse);
    });

    test('removing specks is one step of undo', () {
      final rows = [for (var r = 0; r < 20; r++) '.' * 40];
      rows[0] = '#' * 40; // a wall
      rows[5] = '${'.' * 10}#${'.' * 29}'; // 1 cell
      rows[10] = '${'.' * 20}##${'.' * 18}'; // 4 cells
      rows[11] = '${'.' * 20}##${'.' * 18}';
      rows[15] = '${'.' * 5}########${'.' * 27}'; // 8 cells
      final m = MapCleanupModel(geometry: geometry, pixels: _picture(rows));
      final before = Uint8List.fromList(m.pixels);

      expect(m.findSpecksFor(SpeckStrength.weak).groups, 1);
      expect(m.findSpecksFor(SpeckStrength.normal).groups, 2);
      expect(m.findSpecksFor(SpeckStrength.strong).groups, 3);
      expect(m.pixels, before, reason: 'looking changes nothing');

      final removed = m.removeSpecks(SpeckStrength.normal);
      expect(removed.groups, 2);
      expect(removed.cells.length, 5);
      expect(_count(m.pixels, _w), 40 + 8);
      expect(m.dirty, isTrue);
      expect(m.findSpecksFor(SpeckStrength.normal).isEmpty, isTrue);

      // Nothing left to remove: no further step.
      expect(m.removeSpecks(SpeckStrength.normal).isEmpty, isTrue);
      m.undo();
      expect(m.pixels, before);
      expect(m.canUndo, isFalse);
      m.redo();
      expect(_count(m.pixels, _w), 40 + 8);
    });

    test('a picture with in-between greys is loaded with three values; reset starts over', () {
      final source = _filled(40, 20, 100)..[5] = 205;
      final m = MapCleanupModel(geometry: geometry, pixels: source);
      expect(m.pixels.toSet(), {_w, _u});
      expect(m.dirty, isFalse);

      m
        ..beginStroke(const MapPoint(1, 0.5))
        ..endStroke();
      expect(m.dirty, isTrue);
      m.reset(_filled(40, 20));
      expect(_count(m.pixels, _f), 800);
      expect(m.dirty, isFalse);
      expect(m.canUndo, isFalse);
      expect(m.canRedo, isFalse);

      expect(() => m.reset(_filled(10, 10)), throwsArgumentError);
      expect(() => MapCleanupModel(geometry: geometry, pixels: _filled(10, 10)), throwsArgumentError);
    });
  });

  group('the picture on screen', () {
    testWidgets('cells become a picture of the same size in the colours of the map', (tester) async {
      final grey = _picture(['#.?', '..#']);
      final rgba = await tester.runAsync(() async {
        final image = await greyToMapImage(grey, 3, 2);
        expect(image.width, 3);
        expect(image.height, 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      int argb(int cell) =>
          (rgba![cell * 4 + 3] << 24) | (rgba[cell * 4] << 16) | (rgba[cell * 4 + 1] << 8) | rgba[cell * 4 + 2];
      expect(argb(0), MapColors.wall.toARGB32());
      expect(argb(1), MapColors.free.toARGB32());
      expect(argb(2), MapColors.unknown.toARGB32());
      expect(argb(5), MapColors.wall.toARGB32());
    });

    testWidgets('the raster follows the model and always ends with the newest cells', (tester) async {
      const geometry = MapGeometry(width: 4, height: 4, resolution: 0.05, originX: 0, originY: 0);
      final model = MapCleanupModel(geometry: geometry, pixels: _filled(4, 4, _w));
      final made = <List<int>>[];
      final raster = CleanupRaster(
        model,
        name: 'test',
        makeImage: (grey, width, height) async {
          made.add(List.of(grey));
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 4, 4), ui.Paint());
          return recorder.endRecording().toImageSync(width, height);
        },
      );
      var notified = 0;
      raster.addListener(() => notified++);
      expect(raster.value, isNull);
      await tester.pump(const Duration(milliseconds: 30));
      expect(raster.value, isNotNull);
      expect(raster.value!.geometry, geometry);
      expect(raster.value!.name, 'test');
      expect(made.length, 1);

      // Three changes while one picture is being made: one more picture, of
      // the last state.
      model
        ..brush = BrushSize.small
        ..beginStroke(const MapPoint(0.025, 0.025));
      await tester.pump(const Duration(milliseconds: 5));
      model
        ..extendStroke(const MapPoint(0.075, 0.025))
        ..extendStroke(const MapPoint(0.175, 0.025))
        ..endStroke();
      await tester.pump(const Duration(milliseconds: 100));
      expect(made.length, 3);
      expect(made.last, model.pixels);
      expect(made.last.sublist(12), [_f, _f, _f, _f]);
      expect(notified, 3);

      raster.dispose();
      model.dispose();
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
