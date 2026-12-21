import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/platform_media.dart';
import '../games/data/games_repository.dart';
import '../games/models/game_models.dart';
import '../local/data/local_store.dart';
import '../moments/data/pinboard_repository.dart';
import '../moments/data/canvas_photo.dart';
import '../moments/models/pinboard_item.dart';
import 'supabase_repository.dart';

class SupabaseGamesRepository implements GamesRepository {
  SupabaseGamesRepository(this.client);
  final SupabaseClient client;
  Future<GameRoom?> _load(String couple, String room) async {
    final raw = await client.rpc(
      'annrh_game',
      params: {'p_couple': couple, 'p_room': room},
    );
    return raw == null
        ? null
        : GameRoom.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Stream<GameRoom?> watchRoom({
    required String coupleId,
    required String roomId,
  }) => watchRpc(
    client,
    () => _load(coupleId, roomId),
    tables: const ['game_rooms', 'profiles'],
  );
  Future<GameRoom> _save(GameRoom room, int expected) async {
    final raw = await client.rpc(
      'annrh_save_game',
      params: {
        'p_couple': room.coupleId,
        'p_room': room.id,
        'p_expected_revision': expected,
        'p_payload': room.toJson(),
      },
    );
    return GameRoom.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<void> saveRoom(GameRoom room) async {
    final current = await _load(room.coupleId, room.id);
    await _save(room, current?.revision ?? 0);
  }

  @override
  Future<GameRoom> mutateRoom({
    required String coupleId,
    required String roomId,
    required int expectedRevision,
    required GameRoom Function(GameRoom current) transform,
  }) async {
    final current = await _load(coupleId, roomId);
    if (current == null || current.revision != expectedRevision) {
      throw const LocalFailure('Bàn chơi vừa thay đổi. Hãy thử lại.');
    }
    return _save(transform(current), expectedRevision);
  }
}

class SupabasePinboardRepository implements PinboardRepository {
  SupabasePinboardRepository(this.api);
  final SupabaseRepository api;
  final _pendingPins = <(String, String, String), String>{};
  final _changes = StreamController<void>.broadcast();
  void dispose() => unawaited(_changes.close());
  SupabaseClient get client => api.client;
  Future<List<PinboardItem>> _load(String scope, bool paired) async {
    final raw = await client
        .rpc('annrh_pins', params: {'p_scope': scope, 'p_paired': paired})
        .timeout(const Duration(seconds: 12));
    return (raw as List)
        .map((j) => PinboardItem.fromJson(Map<String, dynamic>.from(j as Map)))
        .toList();
  }

  @override
  Stream<List<PinboardItem>> watchItems(
    String scopeId, {
    required bool paired,
  }) => watchRpc(
    client,
    () => _load(scopeId, paired),
    tables: const ['pinboard_items', 'profiles'],
    invalidations: _changes.stream,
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
    if (ownerId != client.auth.currentUser?.id) {
      throw const LocalFailure('Tài khoản đã thay đổi.');
    }
    final key = (ownerId, scopeId, localImagePath);
    final request = _pendingPins.putIfAbsent(key, api.id);
    final CanvasPhoto? variants = isSticker
        ? null
        : await compute(
            prepareCanvasPhoto,
            await readMediaBytes(localImagePath),
          );
    final String path;
    String? thumbnail;
    if (variants == null) {
      path = await api.upload(localImagePath, request);
    } else {
      final uploads = await Future.wait([
        api.uploadPrepared(ownerId, request, 'jpg', 'image/jpeg', variants.hd),
        api.uploadPrepared(
          ownerId,
          '$request-ab',
          'jpg',
          'image/jpeg',
          variants.thumbnail,
        ),
      ]);
      path = uploads[0];
      thumbnail = uploads[1];
    }
    await client
        .rpc(
          'annrh_add_pin',
          params: {
            'p_id': request,
            'p_path': path,
            'p_expected_couple': paired ? scopeId : null,
            'p_x': x,
            'p_y': y,
            'p_is_sticker': isSticker,
            'p_thumbnail_path': thumbnail,
            'p_color': variants?.color,
          },
        )
        .timeout(const Duration(seconds: 15));
    final saved = (await _load(
      scopeId,
      paired,
    )).firstWhere((p) => p.id == request);
    _pendingPins.remove(key);
    _changes.add(null);
    return saved;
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
    final result = await client
        .rpc(
          'annrh_move_pin',
          params: {
            'p_id': itemId,
            'p_x': x,
            'p_y': y,
            'p_scale': scale,
            'p_rotation': rotation,
          },
        )
        .timeout(const Duration(seconds: 12));
    _changes.add(null);
    return (result as Map)['revision'] as int;
  }

  @override
  Future<void> deleteItem({
    required String scopeId,
    required bool paired,
    required String ownerId,
    required String itemId,
  }) async {
    final raw = await client.rpc('annrh_delete_pin', params: {'p_id': itemId});
    final path = (raw as Map)['path'] as String?;
    final thumbnail = raw['thumbnailPath'] as String?;
    _changes.add(null);
    if (path != null) {
      await client.storage.from(SupabaseRepository.bucket).remove([
        path,
        ?thumbnail,
      ]);
    }
  }
}
