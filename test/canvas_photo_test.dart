import 'dart:math';

import 'package:couple_app/features/moments/data/canvas_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  test('Canvas photo generates bounded thumbnail and HD with the same aspect ratio', () {
    final source = image.Image(width: 1800, height: 1200);
    final noise = Random(42);
    for (final p in source) {
      p.setRgb(
        180 + noise.nextInt(12),
        55 + noise.nextInt(12),
        75 + noise.nextInt(12),
      );
    }
    final variants = prepareCanvasPhoto(image.encodeJpg(source));
    final thumb = image.decodeJpg(variants.thumbnail)!;
    final hd = image.decodeJpg(variants.hd)!;
    expect(variants.thumbnail.length, lessThanOrEqualTo(48 * 1024));
    expect(variants.hd.length, lessThanOrEqualTo(480 * 1024));
    expect(thumb.width, 420);
    expect(hd.width, greaterThan(thumb.width));
    expect(hd.width / hd.height, closeTo(1.5, .005));
    expect(variants.color >> 16, inInclusiveRange(175, 200));
    expect((variants.color >> 8) & 255, inInclusiveRange(48, 72));
  });
}
