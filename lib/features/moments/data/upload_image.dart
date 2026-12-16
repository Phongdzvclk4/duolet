import 'dart:typed_data';

import 'package:image/image.dart' as image;

import '../../../core/services/platform_media.dart';

/// Runs in an isolate: keep the original file for preview and upload retries.
Future<Uint8List> prepareUploadImage(String path) async {
  final original = await readMediaBytes(path);
  final extension = mediaExtension(path);
  // Preserve transparency and animation in other supported image formats.
  if ((extension != 'jpg' && extension != 'jpeg') ||
      original.length < 350 * 1024) {
    return original;
  }
  final decoded = image.decodeJpg(original);
  if (decoded == null) return original;
  final oriented = image.bakeOrientation(decoded);
  final resized = oriented.width > 1600 || oriented.height > 1600
      ? image.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 1600 : null,
          height: oriented.height > oriented.width ? 1600 : null,
          interpolation: image.Interpolation.average,
        )
      : oriented;
  final compressed = image.encodeJpg(resized, quality: 82);
  return compressed.length < original.length ? compressed : original;
}
