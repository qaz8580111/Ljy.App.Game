import 'dart:typed_data';
import 'dart:ui' as ui;

String? _format(Uint8List bytes) {
  if (bytes.length < 24) return null;
  final data = ByteData.sublistView(bytes);
  if (data.getUint32(0) == 0x89504e47 &&
      data.getUint32(4) == 0x0d0a1a0a &&
      data.getUint32(8) == 13 &&
      data.getUint32(12) == 0x49484452) {
    // Reject APNG even if a platform decoder exposes only its first frame.
    var offset = 8;
    while (offset + 12 <= bytes.length) {
      final length = data.getUint32(offset);
      final type = data.getUint32(offset + 4);
      offset += 12 + length;
      if (offset > bytes.length || type == 0x6163544c) return null;
      if (type == 0x49454e44) {
        return length == 0 && offset == bytes.length ? 'image/png' : null;
      }
    }
    return null;
  }
  if (data.getUint32(0) == 0x52494646 &&
      data.getUint32(8) == 0x57454250 &&
      data.getUint32(4, Endian.little) + 8 == bytes.length) {
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final type = data.getUint32(offset);
      final size = data.getUint32(offset + 4, Endian.little);
      if (offset + 8 + size > bytes.length) return null;
      if (type == 0x414e494d ||
          type == 0x414e4d46 ||
          (type == 0x56503858 && size >= 1 && (bytes[offset + 8] & 2) != 0)) {
        return null;
      }
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }
    return offset == bytes.length ? 'image/webp' : null;
  }
  return null;
}

Future<bool> validateTidyImage(Uint8List bytes, {String? mime}) async {
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    final format = _format(bytes);
    if (format == null || (mime != null && format != mime)) return false;
    buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    codec = await descriptor.instantiateCodec();
    if (codec.frameCount != 1) return false;
    final frame = await codec.getNextFrame();
    final width = frame.image.width;
    final height = frame.image.height;
    frame.image.dispose();
    return width > 0 &&
        height > 0 &&
        width <= 4096 &&
        height <= 4096 &&
        width * height <= 8000000;
  } catch (_) {
    return false;
  } finally {
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
}
