import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/backend_providers.dart';
import '../../../core/services/platform_media.dart';
import '../../cloud/supabase_spaces.dart';
import '../../cloud/cloud_repository.dart';
import '../../cloud/supabase_repository.dart';

import '../../local/data/local_store.dart';
import '../models/pinboard_item.dart';
import 'canvas_photo.dart';

abstract class PinboardRepository {
  Stream<List<PinboardItem>> watchItems(String scopeId, {required bool paired});

  Future<PinboardItem> addItem({
    bool isSticker = false,
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String localImagePath,
    required double x,
    required double y,
  });

  Future<int> updateTransform({
    required String scopeId,
    required bool paired,
    required String itemId,
    required String actorId,
    required double x,
    required double y,
    required double scale,
    required double rotation,
  });

  Future<void> deleteItem({
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String itemId,
  });
}

final pinboardRepositoryProvider = Provider<PinboardRepository>((ref) {
  if (ref.watch(demoModeProvider)) {
    return LocalPinboardRepository();
  }
  if (usesSupabase) {
    final repository = SupabasePinboardRepository(
      ref.read(cloudRepositoryProvider) as SupabaseRepository,
    );
    ref.onDispose(repository.dispose);
    return repository;
  }
  return FirestorePinboardRepository(
    firestore: ref.read(firestoreProvider),
    storage: ref.read(firebaseStorageProvider),
  );
});

class LocalPinboardRepository implements PinboardRepository {
  final Map<String, List<PinboardItem>> _cache = {};
  final Map<String, StreamController<List<PinboardItem>>> _controllers = {};

  String _storageKey(String scopeId) => 'annrh_pinboard_v1_$scopeId';

  StreamController<List<PinboardItem>> _controllerFor(String scopeId) =>
      _controllers.putIfAbsent(
        scopeId,
        () => StreamController<List<PinboardItem>>.broadcast(),
      );

  Future<List<PinboardItem>> _load(String scopeId) async {
    final cached = _cache[scopeId];
    if (cached != null) return cached;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(scopeId));
      if (raw == null || raw.isEmpty) {
        _cache[scopeId] = [];
        return _cache[scopeId]!;
      }
      final list = (jsonDecode(raw) as List)
          .cast<Map<String, dynamic>>()
          .map(PinboardItem.fromJson)
          .toList();
      _cache[scopeId] = list;
      return list;
    } catch (_) {
      _cache[scopeId] = [];
      return _cache[scopeId]!;
    }
  }

  Future<void> _save(String scopeId, List<PinboardItem> items) async {
    _cache[scopeId] = List<PinboardItem>.unmodifiable(items);
    final controller = _controllerFor(scopeId);
    if (!controller.isClosed) {
      controller.add(_cache[scopeId]!);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey(scopeId),
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // Tests without platform SharedPreferences channel keep in-memory state.
    }
  }

  Future<String> _persistLocalImage(
    String sourcePath,
    String id,
    bool isSticker,
  ) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/pinboard');
      if (!await folder.exists()) await folder.create(recursive: true);
      final dest = '${folder.path}/$id.${isSticker ? 'png' : 'jpg'}';
      await File(sourcePath).copy(dest);
      return dest;
    } catch (_) {
      if (isSticker) rethrow;
      return sourcePath;
    }
  }

  @override
  Stream<List<PinboardItem>> watchItems(
    String scopeId, {
    required bool paired,
  }) async* {
    yield await _load(scopeId);
    yield* _controllerFor(scopeId).stream;
  }

  @override
  Future<PinboardItem> addItem({
    bool isSticker = false,
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String localImagePath,
    required double x,
    required double y,
  }) async {
    final current = List<PinboardItem>.of(await _load(scopeId));
    final id =
        'pin_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 20)}';
    final variants = isSticker || kIsWeb
        ? null
        : await compute(
            prepareCanvasPhoto,
            await readMediaBytes(localImagePath),
          );
    final String savedPath;
    String? thumbnail;
    if (variants == null) {
      savedPath = await _persistLocalImage(localImagePath, id, isSticker);
    } else {
      final dir = await getApplicationDocumentsDirectory();
      final folder = await Directory('${dir.path}/pinboard')
          .create(recursive: true);
      savedPath = '${folder.path}/$id.jpg';
      thumbnail = '${folder.path}/$id-thumb.jpg';
      await Future.wait([
        File(savedPath).writeAsBytes(variants.hd),
        File(thumbnail).writeAsBytes(variants.thumbnail),
      ]);
    }
    final item = PinboardItem(
      id: id,
      coupleId: scopeId,
      ownerId: ownerId,
      imageRef: savedPath,
      thumbnailRef: thumbnail,
      dominantColor: variants?.color,
      isSticker: isSticker,
      x: x,
      y: y,
      scale: 1.0,
      rotation: 0.0,
      updatedBy: ownerId,
      updatedAt: DateTime.now().toUtc(),
      revision: 1,
    );
    current.add(item);
    await _save(scopeId, current);
    return item;
  }

  @override
  Future<int> updateTransform({
    required String scopeId,
    required bool paired,
    required String itemId,
    required String actorId,
    required double x,
    required double y,
    required double scale,
    required double rotation,
  }) async {
    final current = List<PinboardItem>.of(await _load(scopeId));
    final index = current.indexWhere((e) => e.id == itemId);
    if (index < 0) throw const LocalFailure('Ảnh không còn trên Canvas.');
    final target = current[index];
    current[index] = target.copyWith(
      x: x,
      y: y,
      scale: scale.clamp(0.4, 3.0),
      rotation: rotation,
      updatedBy: actorId,
      updatedAt: DateTime.now().toUtc(),
      revision: target.revision + 1,
    );
    await _save(scopeId, current);
    return target.revision + 1;
  }

  @override
  Future<void> deleteItem({
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String itemId,
  }) async {
    final current = List<PinboardItem>.of(await _load(scopeId));
    current.removeWhere((e) => e.id == itemId);
    await _save(scopeId, current);
  }
}

class FirestorePinboardRepository implements PinboardRepository {
  FirestorePinboardRepository({required this.firestore, required this.storage});

  final FirebaseFirestore firestore;
  final FirebaseStorage storage;

  CollectionReference<Map<String, dynamic>> _collection(
    String scopeId, {
    required bool paired,
  }) => paired
      ? firestore.collection('couples/$scopeId/pinboard')
      : firestore.collection('users/$scopeId/pinboard');

  @override
  Stream<List<PinboardItem>> watchItems(
    String scopeId, {
    required bool paired,
  }) => _collection(scopeId, paired: paired)
      .orderBy('updatedAt', descending: false)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => PinboardItem.fromFirestore(doc, coupleId: scopeId))
            .toList(),
      );

  @override
  Future<PinboardItem> addItem({
    bool isSticker = false,
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String localImagePath,
    required double x,
    required double y,
  }) async {
    final file = File(localImagePath);
    if (!await file.exists()) {
      throw const LocalFailure('Không tìm thấy tệp ảnh đã chọn.');
    }
    if (await file.length() > 15 * 1024 * 1024) {
      throw const LocalFailure('Ảnh lớn hơn 15 MB.');
    }

    final id =
        'pin_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 20)}';
    final storagePath = paired
        ? 'pinboard/$scopeId/$id.${isSticker ? 'png' : 'jpg'}'
        : 'uploads/$ownerId/$id/image.jpg';
    final variants = isSticker
        ? null
        : await compute(prepareCanvasPhoto, await file.readAsBytes());
    String? thumbnail;
    if (variants == null) {
      await storage
          .ref(storagePath)
          .putFile(file, SettableMetadata(contentType: 'image/png'));
    } else {
      thumbnail = paired
          ? 'pinboard/$scopeId/$id-thumb.jpg'
          : 'uploads/$ownerId/$id-thumb/image.jpg';
      final metadata = SettableMetadata(contentType: 'image/jpeg');
      await Future.wait([
        storage.ref(storagePath).putData(variants.hd, metadata),
        storage.ref(thumbnail).putData(variants.thumbnail, metadata),
      ]);
    }

    final item = PinboardItem(
      id: id,
      coupleId: scopeId,
      ownerId: ownerId,
      imageRef: 'cloud:$storagePath',
      thumbnailRef: thumbnail == null ? null : 'cloud:$thumbnail',
      dominantColor: variants?.color,
      isSticker: isSticker,
      x: x,
      y: y,
      scale: 1.0,
      rotation: 0.0,
      updatedBy: ownerId,
      updatedAt: DateTime.now().toUtc(),
      revision: 1,
    );
    await _collection(
      scopeId,
      paired: paired,
    ).doc(id).set(item.toFirestore(useServerTimestamp: true));
    return item;
  }

  @override
  Future<int> updateTransform({
    required String scopeId,
    required bool paired,
    required String itemId,
    required String actorId,
    required double x,
    required double y,
    required double scale,
    required double rotation,
  }) async {
    final docRef = _collection(scopeId, paired: paired).doc(itemId);
    return firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) throw const LocalFailure('Ảnh không còn trên Canvas.');
      final currentRevision = (snap.data()?['revision'] as num?)?.toInt() ?? 1;
      tx.update(docRef, {
        'x': x,
        'y': y,
        'normalizedX': x / pinboardExtent,
        'normalizedY': y / pinboardExtent,
        'scale': scale.clamp(0.4, 3.0),
        'rotation': rotation,
        'updatedBy': actorId,
        'updatedAt': FieldValue.serverTimestamp(),
        'revision': currentRevision + 1,
      });
      return currentRevision + 1;
    });
  }

  @override
  Future<void> deleteItem({
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String itemId,
  }) async {
    final docRef = _collection(scopeId, paired: paired).doc(itemId);
    final paths = await firestore.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return <String>[];
      final data = snap.data()!;
      if (data['ownerId'] != ownerId) {
        throw const LocalFailure('Chỉ người thêm ảnh được xóa.');
      }
      tx.delete(docRef);
      final allowedPaths = paired
          ? {
              'pinboard/$scopeId/$itemId.jpg',
              'pinboard/$scopeId/$itemId.png',
              'pinboard/$scopeId/$itemId-thumb.jpg',
            }
          : {
              'uploads/$ownerId/$itemId/image.jpg',
              'uploads/$ownerId/$itemId-thumb/image.jpg',
            };
      return [data['imageRef'], data['thumbnailRef']]
          .whereType<String>()
          .where((path) => path.startsWith('cloud:'))
          .map((path) => path.substring(6))
          .where(allowedPaths.contains)
          .toList();
    });
    for (final path in paths) {
      try {
        await storage.ref(path).delete();
      } catch (_) {
        // Storage cleanup best-effort after Firestore delete succeeds.
      }
    }
  }
}
