import 'dart:io';
import 'dart:math';

import 'package:couple_app/features/moments/data/upload_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  test(
    'Large JPEG shrinks with aspect ratio; source stays available for retry',
    () async {
      final root = await Directory.systemTemp.createTemp('duolet-upload-');
      addTearDown(() => root.delete(recursive: true));
      final random = Random(42);
      final source = image.Image(width: 1800, height: 1000);
      for (final pixel in source) {
        pixel.setRgb(
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
        );
      }
      final original = image.encodeJpg(source, quality: 95);
      final file = await File('${root.path}/camera.jpg').writeAsBytes(original);
      final result = await prepareUploadImage(file.path);
      final decoded = image.decodeJpg(result)!;
      expect(decoded.width, 1600);
      expect(decoded.height, closeTo(889, 1));
      expect(result.length, lessThan(original.length ~/ 2));
      expect(await file.length(), original.length);
    },
  );

  test('Small JPEG and transparent PNG retain original bytes', () async {
    final root = await Directory.systemTemp.createTemp('duolet-upload-');
    addTearDown(() => root.delete(recursive: true));
    final source = image.Image(width: 20, height: 20, numChannels: 4);
    for (final extension in ['jpg', 'png']) {
      final bytes = extension == 'jpg'
          ? image.encodeJpg(source)
          : image.encodePng(source);
      final file = await File('${root.path}/image.$extension')
          .writeAsBytes(bytes);
      expect(await prepareUploadImage(file.path), bytes);
    }
  });
}
