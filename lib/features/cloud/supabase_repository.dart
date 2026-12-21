import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/providers/backend_providers.dart';
import '../../core/services/platform_media.dart';
import '../local/data/local_store.dart';
import '../local/models/local_session.dart';
import '../moments/data/upload_image.dart';
import 'cloud_repository.dart';

/// RPCs derive identity, membership, time and streak entirely on the server.
class SupabaseRepository extends CloudRepository {
  SupabaseRepository(super.ref) {
    ref.onDispose(_changes.close);
  }
  final _changes = StreamController<void>.broadcast();
  SupabaseClient get client => ref.read(supabaseProvider);
  final _pending = <String, String>{};
  final _uploads = <String>{};
  static const bucket = 'annrh-media';

  @override
  String id() => const Uuid().v4();

  @override
  Future<Map<String, dynamic>> call(
    String name, [
    Map<String, dynamic> data = const {},
  ]) async {
    final (rpc, params) = switch (name) {
      'ensureProfile' => ('annrh_ensure_profile', {'p_name': data['name']}),
      'updateProfile' => (
        'annrh_update_profile',
        {'p_name': data['name'], 'p_birthday': data['birthday']},
      ),
      'createInvite' => ('annrh_create_invite', <String, dynamic>{}),
      'acceptInvite' => ('annrh_accept_invite', {'p_code': data['code']}),
      'unpair' => ('annrh_unpair', <String, dynamic>{}),
      'findMatch' => ('annrh_find_match', <String, dynamic>{}),
      'cancelMatch' => ('annrh_cancel_match', <String, dynamic>{}),
      'ackAnniversaries' => (
        'annrh_ack_anniversaries',
        {'p_keys': data['keys']},
      ),
      'reactPost' => (
        'annrh_react',
        {'p_post': data['postId'], 'p_emoji': data['emoji']},
      ),
      _ => throw const LocalFailure('Thao tác chưa được hỗ trợ.'),
    };
    final result = await client
        .rpc(rpc, params: params)
        .timeout(const Duration(seconds: 20));
    final map = result is Map
        ? Map<String, dynamic>.from(result)
        : <String, dynamic>{};
    if (map['error'] != null) throw LocalFailure(map['error'] as String);
    _changes.add(null);
    return map;
  }

  @override
  Future<void> send(String content, {String? replyToPost}) async {
    final key = '${client.auth.currentUser?.id}|$replyToPost|$content';
    final request = _pending.putIfAbsent(key, id);
    await client
        .rpc(
          'annrh_send_message',
          params: {
            'p_id': request,
            'p_content': content,
            'p_reply_to': replyToPost,
          },
        )
        .timeout(const Duration(seconds: 20));
    _pending.remove(key);
    _changes.add(null);
  }

  static ({String type, String mime, String extension}) media(String path) {
    final ext = mediaExtension(path);
    return switch (ext) {
      'mp4' => (type: 'video', mime: 'video/mp4', extension: 'mp4'),
      'mov' => (type: 'video', mime: 'video/quicktime', extension: 'mov'),
      'png' => (type: 'image', mime: 'image/png', extension: 'png'),
      'webp' => (type: 'image', mime: 'image/webp', extension: 'webp'),
      'jpg' || 'jpeg' => (type: 'image', mime: 'image/jpeg', extension: 'jpg'),
      _ => throw const LocalFailure(
        'Chọn ảnh JPG/PNG/WebP hoặc video MP4/MOV.',
      ),
    };
  }

  Future<String> upload(String path, String request) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw const LocalFailure('Bạn cần đăng nhập.');
    final kind = media(path);
    final limit = (kind.type == 'video' ? 50 : 15) * 1024 * 1024;
    if (await mediaLength(path) > limit) {
      throw LocalFailure(
        kind.type == 'video' ? 'Video lớn hơn 50 MB.' : 'Ảnh lớn hơn 15 MB.',
      );
    }
    final bytes = kind.type == 'image'
        ? await compute(prepareUploadImage, path)
        : await readMediaBytes(path);
    return uploadPrepared(
      uid,
      request,
      kind.extension,
      kind.mime,
      bytes,
      timeout: Duration(seconds: kind.type == 'video' ? 90 : 30),
    );
  }

  Future<String> uploadPrepared(
    String uid,
    String request,
    String extension,
    String mime,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (client.auth.currentUser?.id != uid) {
      throw const LocalFailure('Tài khoản đã thay đổi.');
    }
    final object = '$uid/$request.$extension';
    try {
      final options = FileOptions(
        contentType: mime,
        upsert: false,
        cacheControl: '0',
      );
      final storage = client.storage.from(bucket);
      final operation = storage.uploadBinary(
        object,
        bytes,
        fileOptions: options,
        retryAttempts: 0,
      );
      await operation.timeout(timeout);
    } on TimeoutException {
      throw const LocalFailure(
        'Chưa nhận được kết quả tải lên. Ảnh/video vẫn được giữ; hãy kiểm tra mạng và thử đăng lại.',
      );
    } on StorageException catch (e) {
      // Immutable UUID key retained across retries after ambiguous upload timeouts.
      if (e.statusCode != '409' && e.error != 'Duplicate') rethrow;
    }
    return object;
  }

  @override
  Future<void> publish(
    String path,
    String actor,
    String? coupleId,
    String caption, {
    PostLocation? location,
  }) async {
    if (client.auth.currentUser?.id != actor) {
      throw const LocalFailure('Tài khoản đã thay đổi.');
    }
    if (location != null && !location.isValid) {
      throw const LocalFailure('Vị trí không hợp lệ.');
    }
    final key = '$actor|$path|$coupleId|$caption|${location?.toJson()}';
    final request = _pending.putIfAbsent(key, id);
    final kind = media(path);
    final object = '$actor/$request.${kind.extension}';
    if (!_uploads.contains(key)) {
      await upload(path, request);
      _uploads.add(key);
    }
    await client
        .rpc(
          'annrh_publish_post',
          params: {
            'p_id': request,
            'p_path': object,
            'p_expected_couple': coupleId,
            'p_caption': caption,
            'p_location': location?.toJson(),
            'p_media_type': kind.type,
          },
        )
        .timeout(const Duration(seconds: 20));
    _pending.remove(key);
    _uploads.remove(key);
    _changes.add(null);
  }

  @override
  Stream<LocalSession> watch(String uid, String email) => watchRpc(
    client,
    () async {
      final raw = Map<String, dynamic>.from(
        await client.rpc('annrh_session').timeout(const Duration(seconds: 12))
            as Map,
      );
      return LocalSession.fromJson(raw).copyWith(
        serverStreakCount: raw['serverStreakCount'] as int? ?? 0,
        serverLastCompleteDay: raw['serverLastCompleteDay'] as String?,
        serverTodayKey: raw['serverTodayKey'] as String?,
        serverTodayMembers: (raw['serverTodayMembers'] as List? ?? [])
            .cast<String>()
            .toSet(),
      );
    },
    invalidations: _changes.stream,
    tables: const [
      'profiles',
      'active_links',
      'couples',
      'posts',
      'messages',
      'reactions',
      'couple_days',
    ],
  );
}

/// Realtime is an invalidation signal; RPC is the authorized snapshot source.
/// Periodic refresh also covers delete events, reconnects, midnight and revocation.
Stream<T> watchRpc<T>(
  SupabaseClient client,
  Future<T> Function() load, {
  required List<String> tables,
  Stream<void>? invalidations,
}) {
  late StreamController<T> controller;
  RealtimeChannel? channel;
  Timer? timer, debounce;
  StreamSubscription<void>? writes;
  var loading = false, again = false, closed = false;
  Future<void> refresh() async {
    if (closed) return;
    if (loading) {
      again = true;
      return;
    }
    loading = true;
    try {
      final value = await load();
      if (!closed) controller.add(value);
    } catch (e, s) {
      if (!closed) controller.addError(e, s);
    } finally {
      loading = false;
      if (again && !closed) {
        again = false;
        unawaited(refresh());
      }
    }
  }

  controller = StreamController<T>(
    onListen: () {
      channel = client.channel('annrh-${const Uuid().v4()}');
      for (final table in tables) {
        channel!.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 100), refresh);
          },
        );
      }
      channel!.subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed) unawaited(refresh());
      });
      timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
      writes = invalidations?.listen((_) => refresh());
      unawaited(refresh());
    },
    onCancel: () async {
      closed = true;
      timer?.cancel();
      debounce?.cancel();
      await writes?.cancel();
      if (channel != null) await client.removeChannel(channel!);
    },
  );
  return controller.stream;
}
