import 'dart:async';

import '../../../core/services/platform_media.dart';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/data/local_store.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/backend_providers.dart';
import '../../local/application/local_session_controller.dart';

final cloudPhotoProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, filename) async {
    final uid = ref.watch(backendUserIdProvider).asData?.value;
    if (uid == null) throw const LocalFailure('Bạn cần đăng nhập.');
    ref.watch(
      localSessionProvider.select((s) => s.asData?.value.activeCouple?.id),
    );
    if (filename.startsWith('supabase:')) {
      final response = await ref
          .read(supabaseProvider)
          .functions
          .invoke('media-download', body: {'path': filename.substring(9)})
          .timeout(const Duration(seconds: 30));
      final bytes = response.data as Uint8List;
      _retainPhotoBriefly(ref, bytes);
      return bytes;
    }
    final bytes = await ref
        .read(firebaseStorageProvider)
        .ref(filename.substring(6))
        .getData(15 * 1024 * 1024);
    if (bytes == null) throw const LocalFailure('Ảnh không tồn tại.');
    _retainPhotoBriefly(ref, bytes);
    return bytes;
  },
);

// Avoid downloading again when returning from detail/calendar. This cache is
// memory-only; UID/couple changes above invalidate it, including after unpair.
void _retainPhotoBriefly(Ref ref, Uint8List bytes) {
  if (!ref.mounted || bytes.length > 2 * 1024 * 1024) return;
  final link = ref.keepAlive();
  final expiry = Timer(const Duration(seconds: 30), link.close);
  ref.onDispose(expiry.cancel);
}

final localPhotoPathProvider = FutureProvider.family<String, String>(
  (ref, filename) => ref.read(localStoreProvider).imagePath(filename),
);

class LocalPhoto extends ConsumerWidget {
  const LocalPhoto({
    super.key,
    required this.filename,
    this.height = 240,
    this.fit = BoxFit.cover,
    this.radius = 12,
  });
  final String filename;
  final double height;
  final double radius;
  final BoxFit fit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (filename.toLowerCase().endsWith('.mp4') ||
        filename.toLowerCase().endsWith('.mov')) {
      return Container(
        height: height,
        color: const Color(0xFF242027),
        child: const Center(
          child: Icon(Icons.play_circle_outline, color: Colors.white, size: 48),
        ),
      );
    }
    if (filename.startsWith('cloud:') || filename.startsWith('supabase:')) {
      return ref
          .watch(cloudPhotoProvider(filename))
          .when(
            loading: () => SizedBox(
              height: height,
              child: const Center(child: CircularProgressIndicator()),
            ),
            error: (_, stack) => SizedBox(
              height: height,
              child: Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(cloudPhotoProvider(filename)),
                  child: const Text('Tải lại ảnh'),
                ),
              ),
            ),
            data: (bytes) => ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Image.memory(
                bytes,
                width: double.infinity,
                height: height,
                fit: fit,
                cacheWidth: 900,
              ),
            ),
          );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ref
          .watch(localPhotoPathProvider(filename))
          .when(
            loading: () => const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, stack) => const SizedBox(
              height: 120,
              child: Center(child: Text('Không thể đọc ảnh.')),
            ),
            data: (path) => mediaImage(
              path,
              fit: fit,
              width: double.infinity,
              height: height,
              cacheWidth: 900,
              errorBuilder: (_, error, stack) => const SizedBox(
                height: 120,
                child: Center(child: Text('Ảnh không còn trên thiết bị.')),
              ),
            ),
          ),
    );
  }
}
