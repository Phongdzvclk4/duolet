import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/data/local_store.dart';

final localPhotoPathProvider = FutureProvider.family<String, String>(
  (ref, filename) => ref.read(localStoreProvider).imagePath(filename),
);

class LocalPhoto extends ConsumerWidget {
  const LocalPhoto({super.key, required this.filename});
  final String filename;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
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
          data: (path) => Image.file(
            File(path),
            fit: BoxFit.cover,
            width: double.infinity,
            height: 240,
            cacheWidth: 900,
            errorBuilder: (_, error, stack) => const SizedBox(
              height: 120,
              child: Center(child: Text('Ảnh không còn trên thiết bị.')),
            ),
          ),
        ),
  );
}
