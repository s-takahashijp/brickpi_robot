import 'dart:typed_data';
import 'dart:ui' as ui;

/// The grey values of a map picture: one byte per pixel, top row first.
class GreyPicture {
  GreyPicture(this.width, this.height, this.pixels) : assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;
}

/// Reads an 8-bit greyscale PNG (the format of `MapImage.png`) and returns
/// its grey values exactly as they were written.
///
/// The browser's own decoder is not used here on purpose: the clean-up tool
/// sends the values back to the server, so they must not pass through any
/// colour handling of the platform. Returns null for every other kind of PNG
/// (colour, palette, 16 bit, interlaced) and for broken data; the caller can
/// then fall back to [decodeGreyWithEngine].
GreyPicture? decodeGreyPng(Uint8List png) {
  try {
    return _decode(png);
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

/// Reads the grey values of any picture with the platform's decoder (the red
/// channel is taken). Throws when the picture cannot be decoded.
Future<GreyPicture> decodeGreyWithEngine(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw StateError('the pixels of the map picture could not be read');
      final rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final grey = Uint8List(image.width * image.height);
      for (var i = 0; i < grey.length; i++) {
        grey[i] = rgba[i * 4];
      }
      return GreyPicture(image.width, image.height, grey);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

const List<int> _signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// More pixels than any map of a home has; protects against nonsense sizes.
const int _maxPixels = 16 * 1024 * 1024;

GreyPicture _decode(Uint8List png) {
  if (png.length < _signature.length) throw const FormatException('too short');
  for (var i = 0; i < _signature.length; i++) {
    if (png[i] != _signature[i]) throw const FormatException('not a PNG');
  }
  final view = ByteData.sublistView(png);
  var width = 0;
  var height = 0;
  var haveHeader = false;
  final packed = BytesBuilder(copy: false);
  var pos = _signature.length;
  while (pos + 8 <= png.length) {
    final length = view.getUint32(pos);
    final type = String.fromCharCodes(png, pos + 4, pos + 8);
    final start = pos + 8;
    final end = start + length;
    if (end + 4 > png.length) throw const FormatException('chunk past the end');
    if (type == 'IHDR') {
      if (length < 13) throw const FormatException('short header');
      width = view.getUint32(start);
      height = view.getUint32(start + 4);
      final depth = png[start + 8];
      final colourType = png[start + 9];
      final interlace = png[start + 12];
      if (depth != 8 || colourType != 0 || interlace != 0) throw const FormatException('not plain 8-bit grey');
      if (width <= 0 || height <= 0 || width * height > _maxPixels) throw const FormatException('bad size');
      haveHeader = true;
    } else if (type == 'IDAT') {
      packed.add(Uint8List.sublistView(png, start, end));
    } else if (type == 'IEND') {
      break;
    }
    pos = end + 4; // skip the checksum
  }
  if (!haveHeader) throw const FormatException('no header');

  final stride = width + 1;
  final raw = _inflateZlib(packed.toBytes(), stride * height);
  final out = Uint8List(width * height);
  for (var row = 0; row < height; row++) {
    final src = row * stride;
    final dst = row * width;
    final up = dst - width;
    final filter = raw[src];
    switch (filter) {
      case 0:
        out.setRange(dst, dst + width, raw, src + 1);
      case 1: // difference to the pixel on the left
        var left = 0;
        for (var x = 0; x < width; x++) {
          left = (raw[src + 1 + x] + left) & 0xFF;
          out[dst + x] = left;
        }
      case 2: // difference to the pixel above
        for (var x = 0; x < width; x++) {
          final above = row == 0 ? 0 : out[up + x];
          out[dst + x] = (raw[src + 1 + x] + above) & 0xFF;
        }
      case 3: // difference to the mean of left and above
        var left = 0;
        for (var x = 0; x < width; x++) {
          final above = row == 0 ? 0 : out[up + x];
          left = (raw[src + 1 + x] + ((left + above) >> 1)) & 0xFF;
          out[dst + x] = left;
        }
      case 4: // Paeth
        var left = 0;
        var aboveLeft = 0;
        for (var x = 0; x < width; x++) {
          final above = row == 0 ? 0 : out[up + x];
          final p = left + above - aboveLeft;
          final pa = (p - left).abs();
          final pb = (p - above).abs();
          final pc = (p - aboveLeft).abs();
          final predicted = (pa <= pb && pa <= pc) ? left : (pb <= pc ? above : aboveLeft);
          left = (raw[src + 1 + x] + predicted) & 0xFF;
          out[dst + x] = left;
          aboveLeft = above;
        }
      default:
        throw const FormatException('unknown row filter');
    }
  }
  return GreyPicture(width, height, out);
}

// ---------------------------------------------------------------------------
// Inflate (RFC 1951), the decompression inside a PNG. Written after the
// reference decoder "puff" of zlib: simple, not fast, enough for a map.
// ---------------------------------------------------------------------------

class _Bits {
  _Bits(this.data, this.pos);

  final Uint8List data;
  int pos;
  int _buffer = 0;
  int _count = 0;

  int take(int need) {
    var value = _buffer;
    while (_count < need) {
      if (pos >= data.length) throw const FormatException('data ends too early');
      value |= data[pos++] << _count;
      _count += 8;
    }
    _buffer = value >> need;
    _count -= need;
    return value & ((1 << need) - 1);
  }

  /// Drops the rest of the current byte (before a stored block).
  void alignToByte() {
    _buffer = 0;
    _count = 0;
  }
}

class _Huffman {
  _Huffman(List<int> lengths) : symbols = Uint16List(lengths.length) {
    for (final l in lengths) {
      counts[l]++;
    }
    final offsets = Uint16List(16);
    for (var len = 1; len < 15; len++) {
      offsets[len + 1] = offsets[len] + counts[len];
    }
    for (var s = 0; s < lengths.length; s++) {
      final l = lengths[s];
      if (l != 0) symbols[offsets[l]++] = s;
    }
  }

  final Uint16List counts = Uint16List(16);
  final Uint16List symbols;

  int decode(_Bits bits) {
    var code = 0;
    var first = 0;
    var index = 0;
    for (var len = 1; len <= 15; len++) {
      code |= bits.take(1);
      final count = counts[len];
      if (code - count < first) return symbols[index + (code - first)];
      index += count;
      first = (first + count) << 1;
      code <<= 1;
    }
    throw const FormatException('bad code');
  }
}

const List<int> _lengthBase = [
  3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, //
  35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258,
];
const List<int> _lengthExtra = [
  0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, //
  3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0,
];
const List<int> _distBase = [
  1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, //
  257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
];
const List<int> _distExtra = [
  0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, //
  7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13,
];
const List<int> _codeLengthOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

final _Huffman _fixedLengths = _Huffman([
  for (var i = 0; i < 288; i++) i < 144 ? 8 : (i < 256 ? 9 : (i < 280 ? 7 : 8)),
]);
final _Huffman _fixedDistances = _Huffman(List<int>.filled(30, 5));

/// Unpacks a zlib stream into exactly [size] bytes.
Uint8List _inflateZlib(Uint8List data, int size) {
  if (data.length < 2 || (data[0] & 0x0F) != 8) throw const FormatException('not a zlib stream');
  if ((data[1] & 0x20) != 0) throw const FormatException('preset dictionary');
  final bits = _Bits(data, 2);
  final out = Uint8List(size);
  var o = 0;

  void codes(_Huffman lengths, _Huffman distances) {
    while (true) {
      final symbol = lengths.decode(bits);
      if (symbol < 256) {
        if (o >= size) throw const FormatException('too much data');
        out[o++] = symbol;
      } else if (symbol == 256) {
        return;
      } else {
        final li = symbol - 257;
        if (li >= _lengthBase.length) throw const FormatException('bad length');
        final length = _lengthBase[li] + bits.take(_lengthExtra[li]);
        final di = distances.decode(bits);
        if (di >= _distBase.length) throw const FormatException('bad distance');
        final distance = _distBase[di] + bits.take(_distExtra[di]);
        if (distance > o || o + length > size) throw const FormatException('bad copy');
        for (var i = 0; i < length; i++) {
          out[o] = out[o - distance];
          o++;
        }
      }
    }
  }

  var last = false;
  while (!last) {
    last = bits.take(1) == 1;
    final type = bits.take(2);
    switch (type) {
      case 0: // stored
        bits.alignToByte();
        var p = bits.pos;
        if (p + 4 > data.length) throw const FormatException('data ends too early');
        final length = data[p] | (data[p + 1] << 8);
        final check = data[p + 2] | (data[p + 3] << 8);
        if (length != (~check & 0xFFFF)) throw const FormatException('bad stored block');
        p += 4;
        if (p + length > data.length || o + length > size) throw const FormatException('bad stored block');
        out.setRange(o, o + length, data, p);
        o += length;
        bits.pos = p + length;
      case 1:
        codes(_fixedLengths, _fixedDistances);
      case 2:
        final nLen = bits.take(5) + 257;
        final nDist = bits.take(5) + 1;
        final nCode = bits.take(4) + 4;
        if (nLen > 286 || nDist > 30) throw const FormatException('bad counts');
        final lengths = List<int>.filled(19, 0);
        for (var i = 0; i < nCode; i++) {
          lengths[_codeLengthOrder[i]] = bits.take(3);
        }
        final codeLengths = _Huffman(lengths);
        final all = List<int>.filled(nLen + nDist, 0);
        var i = 0;
        while (i < nLen + nDist) {
          final symbol = codeLengths.decode(bits);
          if (symbol < 16) {
            all[i++] = symbol;
          } else {
            var value = 0;
            int repeat;
            if (symbol == 16) {
              if (i == 0) throw const FormatException('nothing to repeat');
              value = all[i - 1];
              repeat = 3 + bits.take(2);
            } else if (symbol == 17) {
              repeat = 3 + bits.take(3);
            } else {
              repeat = 11 + bits.take(7);
            }
            if (i + repeat > nLen + nDist) throw const FormatException('too many lengths');
            for (var k = 0; k < repeat; k++) {
              all[i++] = value;
            }
          }
        }
        codes(_Huffman(all.sublist(0, nLen)), _Huffman(all.sublist(nLen)));
      default:
        throw const FormatException('bad block type');
    }
  }
  if (o != size) throw const FormatException('too little data');
  return out;
}
