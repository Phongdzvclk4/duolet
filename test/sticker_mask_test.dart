import 'package:couple_app/features/moments/data/sticker_mask.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  test(
    'Sticker crops and preserves transparency, soft edges and subject pixels',
    () {
      final photo = image.Image(width: 5, height: 5)
        ..clear(image.ColorRgb8(220, 130, 90));
      final confidence = List<double>.filled(25, 0);
      confidence[6] = 1;
      confidence[12] = .55;
      confidence[18] = 1;
      final output = image.decodePng(
        applyStickerMask(
          StickerMaskRequest(image.encodePng(photo), 5, 5, confidence),
        ),
      )!;
      expect((output.width, output.height), (3, 3));
      expect(output.getPixel(0, 0).a, 255);
      expect(output.getPixel(2, 0).a, 0);
      expect(output.getPixel(2, 0).r, 0);
      expect(output.getPixel(1, 1).a, inInclusiveRange(110, 145));
    },
  );

  test('Images with no detected person do not produce empty stickers', () {
    final bytes = image.encodePng(image.Image(width: 2, height: 2));
    expect(
      () => applyStickerMask(StickerMaskRequest(bytes, 2, 2, [.1, .1, .1, .1])),
      throwsFormatException,
    );
  });
}
