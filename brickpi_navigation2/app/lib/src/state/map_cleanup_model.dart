import 'dart:async';
import 'dart:ui' as ui;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../geometry/map_geometry.dart';
import '../map/map_pixels.dart';
import '../map/map_raster.dart';

/// What a finger (or the mouse) does on the map of the clean-up screen.
enum CleanupTool {
  /// Moves the map; nothing is drawn.
  move,

  /// Turns cells into free floor: removes specks.
  erase,

  /// Turns cells into wall.
  wall,

  /// Turns cells back into "not seen".
  unknown;

  bool get draws => this != CleanupTool.move;

  /// The grey value this tool writes.
  int get grey => switch (this) {
    CleanupTool.erase => kGreyFree,
    CleanupTool.wall => kGreyWall,
    CleanupTool.unknown => kGreyUnknown,
    CleanupTool.move => kGreyFree,
  };
}

/// The width of the brush, in metres on the map.
enum BrushSize {
  small(0.05),
  medium(0.12),
  large(0.25);

  const BrushSize(this.diameter);
  final double diameter;
}

/// How large a group of wall cells may be to count as a speck.
enum SpeckStrength {
  weak(3),
  normal(6),
  strong(12);

  const SpeckStrength(this.smallerThan);

  /// Groups with fewer cells than this are removed.
  final int smallerThan;
}

class _Step {
  _Step(this.change, this.beforeId, this.afterId);
  final PixelChange change;
  final int beforeId;
  final int afterId;
}

/// The picture of one saved map while it is cleaned up by hand: the cells,
/// the chosen tool, and what can be undone.
///
/// Listeners of the model hear about everything the tool bar shows (tool,
/// brush, undo, unsaved changes). The cells change far more often, during a
/// stroke with every move of the finger; that is told by [pixelsRevision]
/// only, so that nothing but the picture is redrawn.
class MapCleanupModel extends ChangeNotifier {
  MapCleanupModel({required this.geometry, required List<int> pixels}) : _pixels = toThreeGreys(pixels) {
    if (_pixels.length != geometry.width * geometry.height) {
      throw ArgumentError('expected ${geometry.width * geometry.height} cells, got ${_pixels.length}');
    }
    _touched = Uint8List(_pixels.length);
  }

  /// How many steps can be taken back.
  static const int maxUndo = 50;

  final MapGeometry geometry;
  Uint8List _pixels;
  late Uint8List _touched;

  /// Counts the changes of the cells.
  final ValueNotifier<int> pixelsRevision = ValueNotifier(0);

  CleanupTool _tool = CleanupTool.erase;
  BrushSize _brush = BrushSize.medium;

  final List<_Step> _undo = [];
  final List<_Step> _redo = [];
  int _stateId = 0;
  int _savedId = 0;
  int _nextId = 1;

  // The stroke that is being drawn.
  bool _stroke = false;
  ui.Offset _last = ui.Offset.zero;
  int _strokeGrey = kGreyFree;
  double _strokeRadius = 0;
  final List<int> _strokeIndices = [];
  final List<int> _strokeBefore = [];

  /// The grey values (0, 254 or 205), one per cell, top row first. Not to be
  /// changed by the caller.
  Uint8List get pixels => _pixels;

  CleanupTool get tool => _tool;
  set tool(CleanupTool value) {
    if (value == _tool) return;
    endStroke();
    _tool = value;
    notifyListeners();
  }

  BrushSize get brush => _brush;
  set brush(BrushSize value) {
    if (value == _brush) return;
    _brush = value;
    notifyListeners();
  }

  /// The radius of the brush in cells.
  double get brushRadiusCells => _brush.diameter / 2 / geometry.resolution;

  bool get canUndo => _undo.isNotEmpty && !_stroke;
  bool get canRedo => _redo.isNotEmpty && !_stroke;

  /// The picture differs from what was loaded or saved last.
  bool get dirty => _stateId != _savedId;

  bool get strokeActive => _stroke;

  // ---- strokes --------------------------------------------------------------

  /// Puts the brush down at [at]. Does nothing with the "move" tool.
  void beginStroke(MapPoint at) {
    if (!_tool.draws) return;
    endStroke();
    _stroke = true;
    _strokeGrey = _tool.grey;
    _strokeRadius = brushRadiusCells;
    _last = geometry.mapToPixel(at);
    _paint(_last, _last);
  }

  /// Draws on from where the brush was to [to], without gaps.
  void extendStroke(MapPoint to) {
    if (!_stroke) return;
    final next = geometry.mapToPixel(to);
    _paint(_last, next);
    _last = next;
  }

  void _paint(ui.Offset a, ui.Offset b) {
    final changed = paintSegment(
      _pixels,
      geometry.width,
      geometry.height,
      a,
      b,
      _strokeRadius,
      _strokeGrey,
      onChange: (index, before) {
        // A cell is noted once, with the value it had before the stroke.
        if (_touched[index] != 0) return;
        _touched[index] = 1;
        _strokeIndices.add(index);
        _strokeBefore.add(before);
      },
    );
    if (changed > 0) pixelsRevision.value++;
  }

  /// Lifts the brush: the stroke becomes one step that can be undone.
  void endStroke() {
    if (!_stroke) return;
    _stroke = false;
    if (_strokeIndices.isNotEmpty) {
      final indices = Int32List.fromList(_strokeIndices);
      final after = Uint8List(indices.length)..fillRange(0, indices.length, _strokeGrey);
      _push(PixelChange(indices, Uint8List.fromList(_strokeBefore), after));
    }
    _clearStroke();
    notifyListeners();
  }

  /// Takes back the stroke that is being drawn (it turned out to be the
  /// first finger of a two-finger gesture).
  void cancelStroke() {
    if (!_stroke) return;
    _stroke = false;
    if (_strokeIndices.isNotEmpty) {
      for (var k = 0; k < _strokeIndices.length; k++) {
        _pixels[_strokeIndices[k]] = _strokeBefore[k];
      }
      pixelsRevision.value++;
    }
    _clearStroke();
    notifyListeners();
  }

  void _clearStroke() {
    for (final i in _strokeIndices) {
      _touched[i] = 0;
    }
    _strokeIndices.clear();
    _strokeBefore.clear();
  }

  // ---- specks ---------------------------------------------------------------

  /// The small groups of wall cells that [removeSpecks] would remove.
  Specks findSpecksFor(SpeckStrength strength) =>
      findSpecks(_pixels, geometry.width, geometry.height, smallerThan: strength.smallerThan);

  /// Turns all small groups of wall cells into free floor (one step that can
  /// be undone). Returns what was removed.
  Specks removeSpecks(SpeckStrength strength) {
    endStroke();
    final specks = findSpecksFor(strength);
    if (specks.isEmpty) return specks;
    final before = Uint8List(specks.cells.length);
    final after = Uint8List(specks.cells.length);
    for (var k = 0; k < specks.cells.length; k++) {
      before[k] = _pixels[specks.cells[k]];
      after[k] = kGreyFree;
    }
    final change = PixelChange(specks.cells, before, after);
    change.apply(_pixels);
    _push(change);
    pixelsRevision.value++;
    notifyListeners();
    return specks;
  }

  // ---- undo, redo, saving ---------------------------------------------------

  void _push(PixelChange change) {
    final id = _nextId++;
    _undo.add(_Step(change, _stateId, id));
    if (_undo.length > maxUndo) _undo.removeAt(0);
    _redo.clear();
    _stateId = id;
  }

  void undo() {
    if (!canUndo) return;
    final step = _undo.removeLast();
    step.change.revert(_pixels);
    _redo.add(step);
    _stateId = step.beforeId;
    pixelsRevision.value++;
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    final step = _redo.removeLast();
    step.change.apply(_pixels);
    _undo.add(step);
    _stateId = step.afterId;
    pixelsRevision.value++;
    notifyListeners();
  }

  /// The picture as it is now is the one on the server.
  void markSaved() {
    if (_savedId == _stateId) return;
    _savedId = _stateId;
    notifyListeners();
  }

  /// Starts over with another picture of the same size (after the server
  /// brought the original back). Nothing can be undone afterwards.
  void reset(List<int> pixels) {
    if (pixels.length != _pixels.length) {
      throw ArgumentError('expected ${_pixels.length} cells, got ${pixels.length}');
    }
    _stroke = false;
    _strokeIndices.clear();
    _strokeBefore.clear();
    _pixels = toThreeGreys(pixels);
    _touched = Uint8List(_pixels.length);
    _undo.clear();
    _redo.clear();
    _stateId = _nextId++;
    _savedId = _stateId;
    pixelsRevision.value++;
    notifyListeners();
  }

  @override
  void dispose() {
    pixelsRevision.dispose();
    super.dispose();
  }
}

/// The cells of a [MapCleanupModel] as a picture a map view can draw.
///
/// Making a picture takes a moment, so the previous one stays until the next
/// is ready, and while one is being made further changes are collected: the
/// picture is made at most once at a time, always from the newest cells.
class CleanupRaster extends ChangeNotifier implements ValueListenable<DecodedMap?> {
  CleanupRaster(this._model, {required this.name, this._makeImage = greyToMapImage}) {
    _model.pixelsRevision.addListener(_onChanged);
    _onChanged();
  }

  final MapCleanupModel _model;
  final GreyImageMaker _makeImage;

  /// Name of the saved map.
  final String name;

  DecodedMap? _value;
  bool _busy = false;
  bool _again = false;
  bool _disposed = false;

  @override
  DecodedMap? get value => _value;

  void _onChanged() {
    if (_busy) {
      _again = true;
      return;
    }
    unawaited(_make());
  }

  Future<void> _make() async {
    _busy = true;
    final revision = _model.pixelsRevision.value;
    final g = _model.geometry;
    ui.Image? image;
    try {
      // A copy: the cells go on changing while the picture is made.
      image = await _makeImage(Uint8List.fromList(_model.pixels), g.width, g.height);
    } catch (_) {
      image = null; // keep what is shown
    }
    _busy = false;
    if (_disposed) {
      image?.dispose();
      return;
    }
    if (image != null) {
      final old = _value;
      _value = DecodedMap(image: image, geometry: g, name: name, building: false, revision: Int64(revision));
      notifyListeners();
      if (old != null) _disposeAfterFrame(old.image);
    }
    if (_again) {
      _again = false;
      unawaited(_make());
    }
  }

  /// A painter may still draw the old picture in the frame that is being
  /// built, so it is released only after the next frame.
  static void _disposeAfterFrame(ui.Image image) {
    SchedulerBinding.instance.addPostFrameCallback((_) => image.dispose());
  }

  @override
  void dispose() {
    _disposed = true;
    _model.pixelsRevision.removeListener(_onChanged);
    final old = _value;
    _value = null;
    if (old != null) _disposeAfterFrame(old.image);
    super.dispose();
  }
}
