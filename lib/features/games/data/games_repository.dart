import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/backend_providers.dart';
import '../../cloud/supabase_spaces.dart';

import '../../local/data/local_store.dart';
import '../models/game_models.dart';

abstract class GamesRepository {
  Stream<GameRoom?> watchRoom({
    required String coupleId,
    required String roomId,
  });

  Future<void> saveRoom(GameRoom room);

  Future<GameRoom> mutateRoom({
    required String coupleId,
    required String roomId,
    required int expectedRevision,
    required GameRoom Function(GameRoom current) transform,
  });
}

final gamesRepositoryProvider = Provider<GamesRepository>((ref) {
  if (ref.watch(demoModeProvider)) {
    return LocalGamesRepository();
  }
  if (usesSupabase) return SupabaseGamesRepository(ref.read(supabaseProvider));
  return FirestoreGamesRepository(ref.read(firestoreProvider));
});

class LocalGamesRepository implements GamesRepository {
  final Map<String, GameRoom> _rooms = {};
  final Map<String, StreamController<GameRoom?>> _controllers = {};

  String _key(String coupleId, String roomId) => '${coupleId}_$roomId';
  String _prefsKey(String key) => 'annrh_game_room_v1_$key';

  StreamController<GameRoom?> _controllerFor(String key) => _controllers
      .putIfAbsent(key, () => StreamController<GameRoom?>.broadcast());

  Future<GameRoom?> _load(String coupleId, String roomId) async {
    final key = _key(coupleId, roomId);
    if (_rooms.containsKey(key)) return _rooms[key];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey(key));
      if (raw == null || raw.isEmpty) return null;
      final room = GameRoom.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      _rooms[key] = room;
      return room;
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(GameRoom room) async {
    final key = _key(room.coupleId, room.id);
    _rooms[key] = room;
    final ctrl = _controllerFor(key);
    if (!ctrl.isClosed) ctrl.add(room);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey(key), jsonEncode(room.toJson()));
    } catch (_) {
      // Tests without platform SharedPreferences channel keep in-memory state.
    }
  }

  @override
  Stream<GameRoom?> watchRoom({
    required String coupleId,
    required String roomId,
  }) async* {
    yield await _load(coupleId, roomId);
    yield* _controllerFor(_key(coupleId, roomId)).stream;
  }

  @override
  Future<void> saveRoom(GameRoom room) => _persist(room);

  @override
  Future<GameRoom> mutateRoom({
    required String coupleId,
    required String roomId,
    required int expectedRevision,
    required GameRoom Function(GameRoom current) transform,
  }) async {
    final current = await _load(coupleId, roomId);
    if (current == null) {
      throw const LocalFailure('Phòng chơi chưa được khởi tạo.');
    }
    if (current.revision != expectedRevision) {
      throw const LocalFailure('Lượt chơi vừa được cập nhật, hãy thử lại.');
    }
    final next = transform(current).copyWith(
      revision: current.revision + 1,
      updatedAt: DateTime.now().toUtc(),
    );
    await _persist(next);
    return next;
  }
}

class FirestoreGamesRepository implements GamesRepository {
  FirestoreGamesRepository(this.firestore);

  final FirebaseFirestore firestore;

  DocumentReference<Map<String, dynamic>> _doc(
    String coupleId,
    String roomId,
  ) => firestore.doc('couples/$coupleId/gameRooms/$roomId');

  @override
  Stream<GameRoom?> watchRoom({
    required String coupleId,
    required String roomId,
  }) => _doc(coupleId, roomId).snapshots().map(
    (snap) =>
        snap.exists ? GameRoom.fromFirestore(snap, coupleId: coupleId) : null,
  );

  @override
  Future<void> saveRoom(GameRoom room) => _doc(
    room.coupleId,
    room.id,
  ).set(room.toFirestore(useServerTimestamp: true));

  @override
  Future<GameRoom> mutateRoom({
    required String coupleId,
    required String roomId,
    required int expectedRevision,
    required GameRoom Function(GameRoom current) transform,
  }) {
    final ref = _doc(coupleId, roomId);
    return firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        throw const LocalFailure('Phòng chơi chưa tồn tại.');
      }
      final current = GameRoom.fromFirestore(snap, coupleId: coupleId);
      if (current.revision != expectedRevision) {
        throw const LocalFailure(
          'Trạng thái bàn chơi vừa thay đổi, vui lòng thao tác lại.',
        );
      }
      final next = transform(current).copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
      );
      tx.set(ref, next.toFirestore(useServerTimestamp: true));
      return next;
    });
  }
}
