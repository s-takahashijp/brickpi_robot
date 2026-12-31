import 'dart:typed_data';

/// Encodes [pixels] (one byte per pixel, top row first) as an 8-bit greyscale
/// PNG, the format `MapImage.png` uses.
///
/// Only the demo robot needs to *write* PNGs, so this is the smallest valid
/// encoder: the pixel data is stored without compression ("stored" deflate
/// blocks). That keeps the app free of an image library.
Uint8List encodeGreyPng(int width, int height, Uint8List pixels) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('PNG size must be positive: ${width}x$height');
  }
  if (pixels.length != width * height) {
    throw ArgumentError('expected ${width * height} pixels, got ${pixels.length}');
  }

  // Scanlines: a filter byte (0 = none) followed by the row.
  final raw = Uint8List((width + 1) * height);
  for (var row = 0; row < height; row++) {
    final dst = row * (width + 1);
    raw[dst] = 0;
    raw.setRange(dst + 1, dst + 1 + width, pixels, row * width);
  }

  final out = BytesBuilder(copy: false);
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 0) // colour type: greyscale
    ..setUint8(10, 0) // compression: deflate
    ..setUint8(11, 0) // filter method
    ..setUint8(12, 0); // no interlace
  _chunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _chunk(out, 'IDAT', _zlibStored(raw));
  _chunk(out, 'IEND', Uint8List(0));
  return out.toBytes();
}

void _chunk(BytesBuilder out, String type, Uint8List data) {
  final typeBytes = Uint8List.fromList(type.codeUnits);
  final header = ByteData(4)..setUint32(0, data.length);
  out.add(header.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  var crc = _crc32(typeBytes, 0xFFFFFFFF);
  crc = _crc32(data, crc) ^ 0xFFFFFFFF;
  final trailer = ByteData(4)..setUint32(0, crc);
  out.add(trailer.buffer.asUint8List());
}

/// A zlib stream that holds [data] in uncompressed deflate blocks.
Uint8List _zlibStored(Uint8List data) {
  const maxBlock = 0xFFFF;
  final blocks = data.isEmpty ? 1 : (data.length + maxBlock - 1) ~/ maxBlock;
  final out = Uint8List(2 + blocks * 5 + data.length + 4);
  var o = 0;
  out[o++] = 0x78; // deflate, 32 K window
  out[o++] = 0x01; // no preset dictionary, check bits
  var pos = 0;
  for (var b = 0; b < blocks; b++) {
    final len = (data.length - pos).clamp(0, maxBlock);
    final last = b == blocks - 1;
    out[o++] = last ? 1 : 0; // BFINAL, BTYPE = 00 (stored)
    out[o++] = len & 0xFF;
    out[o++] = len >> 8;
    out[o++] = (~len) & 0xFF;
    out[o++] = ((~len) >> 8) & 0xFF;
    out.setRange(o, o + len, data, pos);
    o += len;
    pos += len;
  }
  final adler = _adler32(data);
  out[o++] = (adler >> 24) & 0xFF;
  out[o++] = (adler >> 16) & 0xFF;
  out[o++] = (adler >> 8) & 0xFF;
  out[o++] = adler & 0xFF;
  return out;
}

int _adler32(Uint8List data) {
  var a = 1;
  var b = 0;
  for (final byte in data) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  return (b << 16) | a;
}

final Uint32List _crcTable = () {
  final table = Uint32List(256);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    table[n] = c;
  }
  return table;
}();

int _crc32(Uint8List data, int crc) {
  var c = crc;
  for (final byte in data) {
    c = _crcTable[(c ^ byte) & 0xFF] ^ (c >> 8);
  }
  return c;
}
