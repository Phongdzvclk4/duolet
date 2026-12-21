import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

bool get supportsCaptionSuggestions =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<List<String>> suggestPhotoCaptions(String path) async {
  final labeler = ImageLabeler(
    options: ImageLabelerOptions(confidenceThreshold: .65),
  );
  try {
    final labels = await labeler
        .processImage(InputImage.fromFilePath(path))
        .timeout(const Duration(seconds: 15));
    final suggestions = <String>{};
    for (final label in labels) {
      final caption = switch (label.label.toLowerCase()) {
        'food' ||
        'cuisine' ||
        'dish' ||
        'meal' => 'Một món ngon, một khoảnh khắc đáng nhớ.',
        'coffee' || 'drink' => 'Hẹn nhau bên một ly nước.',
        'nature' ||
        'landscape' ||
        'plant' ||
        'flower' => 'Một chút xanh cho ngày hôm nay.',
        'beach' || 'sea' || 'ocean' => 'Gửi một chút gió biển.',
        'sky' || 'sunset' || 'cloud' => 'Giữ lại màu trời hôm nay.',
        'cat' || 'dog' || 'pet' => 'Một vị khách nhỏ trong khung hình.',
        'selfie' || 'portrait' => 'Một tấm ảnh của hôm nay.',
        _ => null,
      };
      if (caption != null) suggestions.add(caption);
      if (suggestions.length == 3) break;
    }
    return suggestions.toList();
  } finally {
    await labeler.close();
  }
}
