import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';

import '../../../core/services/platform_media.dart';
import '../../local/data/local_store.dart';
import 'sticker_mask.dart';

bool get supportsOfflineStickers =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class StickerService {
  Future<String> removeBackground(String sourcePath) async {
    if (!supportsOfflineStickers) {
      throw const LocalFailure(
        'Tách nền offline cần bản cài Android/iOS. Web vẫn xem và di chuyển sticker được.',
      );
    }
    String? preparedPath;
    final segmenter = SelfieSegmenter(
      mode: SegmenterMode.single,
      enableRawSizeMask: true,
    );
    try {
      final prepared = await compute(
        prepareSegmentationImage,
        await readMediaBytes(sourcePath),
      );
      preparedPath = writeTempMediaSync(prepared);
      final mask = await segmenter
          .processImage(InputImage.fromFilePath(preparedPath))
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () => throw const LocalFailure(
              'Tách nền mất quá lâu. Hãy thử ảnh khác.',
            ),
          );
      if (mask == null) {
        throw const LocalFailure(
          'Chưa nhận được kết quả tách nền. Hãy thử ảnh khác.',
        );
      }
      final bytes = await compute(
        applyStickerMask,
        StickerMaskRequest(prepared, mask.width, mask.height, mask.confidences),
      );
      return writeTempMediaSync(bytes, extension: 'png');
    } on FormatException catch (e) {
      throw LocalFailure(e.message);
    } on PlatformException {
      throw const LocalFailure(
        'Không thể tách nền trên thiết bị này. Hãy thử lại hoặc chọn ảnh khác.',
      );
    } finally {
      try {
        await segmenter.close();
      } catch (_) {
        /* Do not mask an inference error. */
      }
      try {
        if (preparedPath != null) await removeTempMedia(preparedPath);
      } catch (_) {
        // A temporary file cleanup failure does not affect the sticker.
      }
    }
  }
}
