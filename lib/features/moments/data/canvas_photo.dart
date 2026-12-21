import 'dart:typed_data';

import 'package:image/image.dart' as image;

class CanvasPhoto {
  const CanvasPhoto(this.thumbnail, this.hd, this.color);
  final Uint8List thumbnail, hd;
  final int color;
}

CanvasPhoto prepareCanvasPhoto(Uint8List bytes) {
  final decoded = image.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Không thể đọc ảnh.');
  final source = image.bakeOrientation(decoded);
  final sample = image.copyResize(source, width: 32, height: 32);
  final buckets = <int, (int, int, int, int)>{};
  for (final p in sample) {
    final r = p.r.toInt(), g = p.g.toInt(), b = p.b.toInt();
    final key = (r >> 5) << 6 | (g >> 5) << 3 | (b >> 5);
    final (count, red, green, blue) = buckets[key] ?? (0, 0, 0, 0);
    buckets[key] = (count + 1, red + r, green + g, blue + b);
  }
  final (count, r, g, b) = buckets.values.reduce(
    (a, b) => a.$1 >= b.$1 ? a : b,
  );
  final color = (r ~/ count) << 16 | (g ~/ count) << 8 | (b ~/ count);
  return CanvasPhoto(
    _encode(source, 420, 48 * 1024),
    _encode(source, 1600, 480 * 1024),
    color,
  );
}

Uint8List _encode(image.Image source, int maxEdge, int budget) {
  var edge = maxEdge;
  while (true) {
    final current = source.width <= edge && source.height <= edge
        ? source
        : image.copyResize(
            source,
            width: source.width >= source.height ? edge : null,
            height: source.height > source.width ? edge : null,
            interpolation: image.Interpolation.average,
          );
    for (final quality in [88, 78, 68, 56]) {
      final result = image.encodeJpg(current, quality: quality);
      if (result.length <= budget || edge <= 96) return result;
    }
    edge = edge * 3 ~/ 4;
  }
}
