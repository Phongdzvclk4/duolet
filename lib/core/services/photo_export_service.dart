import 'dart:io';

import 'package:flutter/foundation.dart';

import 'platform_media.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

class PhotoExportService {
  const PhotoExportService();

  static const _channel = MethodChannel('com.coupleapp.couple_app/media');

  Future<String> saveToDevice(String path) async {
    if (kIsWeb) return downloadWebMedia(path);
    if (Platform.isAndroid) {
      final saved = await _channel.invokeMethod<String>('saveImage', {
        'path': path,
      });
      if (saved != null && saved.isNotEmpty) return saved;
    }
    final dir = await getApplicationDocumentsDirectory();
    final exports = Directory('${dir.path}/exports');
    if (!await exports.exists()) await exports.create(recursive: true);
    final dest =
        '${exports.path}/annrh_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(path).copy(dest);
    return dest;
  }

  Future<void> shareImage(String path, {String text = ''}) async {
    if (kIsWeb) return shareWebMedia(path, text);
    if (Platform.isAndroid) {
      await _channel.invokeMethod<bool>('shareImage', {
        'path': path,
        'text': text,
      });
      return;
    }
    throw UnsupportedError(
      'Chia sẻ trực tiếp hiện chỉ hỗ trợ trên thiết bị Android.',
    );
  }
}

final photoExportServiceProvider = Provider<PhotoExportService>(
  (ref) => const PhotoExportService(),
);
