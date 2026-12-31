import 'dart:async';
import 'dart:ui' as ui;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';

/// Colours of the map picture on screen.
///
/// The server sends 8-bit greyscale: 0 = wall, 254 = free floor, 205 = not
/// seen yet, values in between = "probably a wall" (darker = more likely).
/// Greys are hard to tell apart, so the picture is recoloured here: white
/// floor, dark walls, and a blue-grey for what has not been seen, which is
/// also the background of the map view (the edge of the picture is invisible).
abstract final class MapColors {
  static const ui.Color free = ui.Color(0xFFFFFFFF);
  static const ui.Color wall = ui.Color(0xFF2F3B42);
  static const ui.Color unknown = ui.Color(0xFFD3DCE2);
}

const int kGreyWall = 0;
const int kGreyFree = 254;
const int kGreyUnknown = 205;

/// The colour (as R, G, B, A bytes) for each of the 256 grey values.
Uint8List buildMapLut({
  ui.Color free = MapColors.free,
  ui.Color wall = MapColors.wall,
  ui.Color unknown = MapColors.unknown,
}) {
  int channel(double v) => (v * 255).round().clamp(0, 255);
  final lut = Uint8List(256 * 4);
  for (var v = 0; v < 256; v++) {
    final ui.Color c;
    if (v == kGreyUnknown) {
      c = unknown;
    } else {
      final t = (v / kGreyFree).clamp(0.0, 1.0);
      c = ui.Color.lerp(wall, free, t)!;
    }
    lut[v * 4] = channel(c.r);
    lut[v * 4 + 1] = channel(c.g);
    lut[v * 4 + 2] = channel(c.b);
    lut[v * 4 + 3] = 255;
  }
  return lut;
}

final Uint8List _defaultLut = buildMapLut();

/// Replaces every pixel of [rgba] (4 bytes per pixel, grey value in the first)
/// by the colour [lut] holds for its grey value.
void recolorMap(Uint8List rgba, [Uint8List? lut]) {
  final table = lut ?? _defaultLut;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    final j = rgba[i] * 4;
    rgba[i] = table[j];
    rgba[i + 1] = table[j + 1];
    rgba[i + 2] = table[j + 2];
    rgba[i + 3] = table[j + 3];
  }
}

/// Turns PNG bytes of a map into a picture ready to draw.
typedef MapPngDecoder = Future<ui.Image> Function(Uint8List png);

/// Decodes a map PNG with the platform's decoder (any PNG flavour works) and
/// recolours it, see [MapColors].
Future<ui.Image> decodeMapPng(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    final frame = await codec.getNextFrame();
    final source = frame.image;
    try {
      final data = await source.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) {
        throw StateError('the pixels of the map picture could not be read');
      }
      final rgba = Uint8List.fromList(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      recolorMap(rgba);
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(rgba, source.width, source.height, ui.PixelFormat.rgba8888, done.complete);
      return await done.future;
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}

MapGeometry geometryOf(pb.MapImage m) =>
    MapGeometry(width: m.width, height: m.height, resolution: m.resolution, originX: m.originX, originY: m.originY);

/// A map picture that can be drawn, with the numbers that say where it lies.
class DecodedMap {
  DecodedMap({
    required this.image,
    required this.geometry,
    required this.name,
    required this.building,
    required this.revision,
  });

  final ui.Image image;
  final MapGeometry geometry;

  /// Name of the saved map; empty for a map that is being built.
  final String name;
  final bool building;
  final Int64 revision;
}

/// Follows a `MapImage` source and offers the decoded picture.
///
/// Decoding takes a moment, so the previous picture stays until the next one
/// is ready (no flicker while a map grows), and when maps arrive faster than
/// they can be decoded only the newest is decoded.
class RasterNotifier extends ChangeNotifier implements ValueListenable<DecodedMap?> {
  RasterNotifier(this._source, {this._decode = decodeMapPng}) {
    _source.addListener(_onSourceChanged);
    _onSourceChanged();
  }

  final ValueListenable<pb.MapImage?> _source;
  final MapPngDecoder _decode;

  DecodedMap? _value;
  bool _busy = false;
  pb.MapImage? _waiting;
  bool _hasWaiting = false;
  bool _disposed = false;

  @override
  DecodedMap? get value => _value;

  void _onSourceChanged() {
    final m = _source.value;
    if (_busy) {
      _waiting = m;
      _hasWaiting = true;
      return;
    }
    unawaited(_process(m));
  }

  Future<void> _process(pb.MapImage? m) async {
    if (m == null) {
      _replace(null);
      return;
    }
    final current = _value;
    if (current != null &&
        current.name == m.name &&
        current.revision == m.revision &&
        current.building == m.building &&
        current.geometry == geometryOf(m)) {
      return; // already shown
    }
    _busy = true;
    ui.Image? image;
    try {
      image = await _decode(Uint8List.fromList(m.png));
    } catch (_) {
      image = null; // a broken picture: keep what is shown
    }
    _busy = false;
    if (_disposed) {
      image?.dispose();
      return;
    }
    if (image != null) {
      _replace(
        DecodedMap(image: image, geometry: geometryOf(m), name: m.name, building: m.building, revision: m.revision),
      );
    }
    if (_hasWaiting) {
      final next = _waiting;
      _waiting = null;
      _hasWaiting = false;
      unawaited(_process(next));
    }
  }

  void _replace(DecodedMap? next) {
    final old = _value;
    if (old == null && next == null) return;
    _value = next;
    notifyListeners();
    if (old != null) _disposeAfterFrame(old.image);
  }

  /// A painter may still draw the old picture in the frame that is being
  /// built, so it is released only after the next frame.
  static void _disposeAfterFrame(ui.Image image) {
    SchedulerBinding.instance.addPostFrameCallback((_) => image.dispose());
  }

  @override
  void dispose() {
    _disposed = true;
    _source.removeListener(_onSourceChanged);
    final old = _value;
    _value = null;
    if (old != null) _disposeAfterFrame(old.image);
    super.dispose();
  }
}
