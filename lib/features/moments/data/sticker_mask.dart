import 'dart:typed_data';

import 'package:image/image.dart' as image;

/// Normalize EXIF and bound native inference/PNG work, without changing source.
Uint8List prepareSegmentationImage(Uint8List bytes) {
  final decoded = image.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Không thể đọc ảnh.');
  final oriented = image.bakeOrientation(decoded);
  final resized = oriented.width > 1280 || oriented.height > 1280
      ? image.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 1280 : null,
          height: oriented.height > oriented.width ? 1280 : null,
        )
      : oriented;
  return image.encodeJpg(resized, quality: 92);
}

class StickerMaskRequest {
  const StickerMaskRequest(
    this.source,
    this.width,
    this.height,
    this.confidences,
  );
  final Uint8List source;
  final int width, height;
  final List<double> confidences;
}

/// Soft edges, strip hidden background RGB, crop to nontransparent subject.
Uint8List applyStickerMask(StickerMaskRequest request) {
  if (request.width <= 0 ||
      request.height <= 0 ||
      request.confidences.length != request.width * request.height ||
      request.confidences.any((v) => !v.isFinite)) {
    throw const FormatException('Mặt nạ tách nền không hợp lệ.');
  }
  final source = image.decodeImage(request.source);
  if (source == null) throw const FormatException('Không thể đọc ảnh.');
  final mask = image.Image(
    width: request.width,
    height: request.height,
    numChannels: 1,
  );
  var foreground = 0;
  for (var i = 0; i < request.confidences.length; i++) {
    final v = request.confidences[i].clamp(0.0, 1.0);
    if (v > .7) foreground++;
    mask.setPixelRgb(
      i % request.width,
      i ~/ request.width,
      v * 255,
      v * 255,
      v * 255,
    );
  }
  if (foreground < request.confidences.length * .005) {
    throw const FormatException(
      'Không nhận ra người trong ảnh. Hãy chọn ảnh có người rõ hơn.',
    );
  }
  final scaled = image.copyResize(
    mask,
    width: source.width,
    height: source.height,
    interpolation: image.Interpolation.linear,
  );
  final result = source.convert(numChannels: 4);
  var left = result.width, top = result.height, right = -1, bottom = -1;
  for (final pixel in result) {
    final confidence = scaled.getPixel(pixel.x, pixel.y).r / 255;
    final t = ((confidence - .35) / .4).clamp(0.0, 1.0);
    final alpha = (255 * t * t * (3 - 2 * t)).round();
    if (alpha == 0) {
      pixel.setRgba(0, 0, 0, 0);
    } else {
      pixel.a = alpha;
      if (pixel.x < left) left = pixel.x;
      if (pixel.y < top) top = pixel.y;
      if (pixel.x > right) right = pixel.x;
      if (pixel.y > bottom) bottom = pixel.y;
    }
  }
  if (right < left || bottom < top) {
    throw const FormatException('Không nhận ra người trong ảnh.');
  }
  return image.encodePng(
    image.copyCrop(
      result,
      x: left,
      y: top,
      width: right - left + 1,
      height: bottom - top + 1,
    ),
  );
}
