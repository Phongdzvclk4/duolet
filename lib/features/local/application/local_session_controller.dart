import 'dart:math';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../models/local_session.dart';
import '../../cloud/cloud_repository.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/backend_providers.dart';

import 'package:flutter/painting.dart';

import '../../../core/services/notification_service.dart';

final utcClockProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);
final localTickProvider = StreamProvider<DateTime>((ref) async* {
  yield ref.read(utcClockProvider)();
  yield* Stream.periodic(
    const Duration(seconds: 20),
    (_) => ref.read(utcClockProvider)(),
  );
});
final localNowProvider = Provider<DateTime>(
  (ref) =>
      ref.watch(localTickProvider).asData?.value ??
      ref.read(utcClockProvider)(),
);

final localSessionProvider =
    AsyncNotifierProvider<LocalSessionController, LocalSession>(
      LocalSessionController.new,
    );

final sessionSyncErrorProvider = NotifierProvider<SessionSyncError, Object?>(
  SessionSyncError.new,
);

class SessionSyncError extends Notifier<Object?> {
  @override
  Object? build() => null;
  void set(Object? error) {
    if ((state == null) != (error == null)) state = error;
  }
}

class LocalSessionController extends AsyncNotifier<LocalSession> {
  @override
  Future<LocalSession> build() {
    if (!ref.watch(demoModeProvider)) {
      ref.listen(cloudSessionProvider, (_, next) {
        if (next.hasError) {
          final previous = state.asData?.value;
          final uid = ref.read(backendUserIdProvider).asData?.value;
          if (previous != null &&
              previous.loggedIn &&
              previous.selectedId == uid) {
            ref.read(sessionSyncErrorProvider.notifier).set(next.error);
          } else {
            state = AsyncError(next.error!, next.stackTrace!);
          }
        } else if (!next.isLoading && next.hasValue) {
          state = AsyncData(next.requireValue);
          ref.read(sessionSyncErrorProvider.notifier).set(null);
        }
      });
      return ref.read(cloudSessionProvider.future);
    }
    return ref.read(localStoreProvider).load();
  }

  bool get _cloud => !ref.read(demoModeProvider);
  void retrySync() => ref.invalidate(cloudSessionProvider);
  CloudRepository get _api => ref.read(cloudRepositoryProvider);

  Future<void> _remote(
    String name, [
    Map<String, dynamic> data = const {},
  ]) async {
    await _api.call(name, data);
  }

  Future<void> acknowledgeAnniversaries(List<String> keys) async {
    if (_cloud) return _remote('ackAnniversaries', {'keys': keys});
    await _change((s) async {
      final couple = s.activeCouple;
      if (couple == null) throw const LocalFailure('Bạn chưa ghép đôi.');
      return s.copyWith(
        anniversarySeen: {
          ...s.anniversarySeen,
          for (final key in keys) '${s.selectedId}|${couple.id}|$key',
        },
      );
    });
  }

  Future<void> login(String email, String password) async {
    if (!_cloud) return _localLogin(email, password);
    if (usesSupabase) {
      await ref
          .read(supabaseProvider)
          .auth
          .signInWithPassword(email: email.trim(), password: password);
      await _remote('ensureProfile');
      return;
    }
    await ref
        .read(firebaseAuthProvider)
        .signInWithEmailAndPassword(email: email.trim(), password: password);
    await _remote('ensureProfile');
  }

  Future<void> register(
    String name,
    String email,
    String password, {
    required String birthday,
    required String gender,
  }) async {
    final date = DateTime.tryParse(birthday);
    final today = demoDay(ref.read(utcClockProvider)(), 0);
    if (date == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(birthday) ||
        date.toIso8601String().substring(0, 10) != birthday ||
        date.year < 1900 ||
        DateTime.utc(date.year, date.month, date.day).isAfter(today)) {
      throw const LocalFailure('Chọn ngày, tháng, năm sinh hợp lệ.');
    }
    if (!profileGenders.containsKey(gender)) {
      throw const LocalFailure('Hãy chọn giới tính.');
    }
    if (!_cloud) return _localRegister(name, email, password, birthday, gender);
    if (name.trim().isEmpty || password.length < 8) {
      throw const LocalFailure('Nhập tên và mật khẩu từ 8 ký tự.');
    }
    if (usesSupabase) {
      final result = await ref
          .read(supabaseProvider)
          .auth
          .signUp(
            email: email.trim(),
            password: password,
            data: {'name': name.trim(), 'birthday': birthday, 'gender': gender},
          );
      if (result.session == null) {
        throw const LocalFailure(
          'Đăng ký chưa hoàn tất. Hãy thử đăng nhập hoặc thử lại sau.',
        );
      }
      await _remote('ensureProfile', {'name': name.trim()});
      return;
    }
    await ref
        .read(firebaseAuthProvider)
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
    await _remote('ensureProfile', {
      'name': name.trim(),
      'birthday': birthday,
      'gender': gender,
    });
  }

  Future<void> logout() async {
    imageCache.clear();
    imageCache.clearLiveImages();
    if (_cloud) {
      if (usesSupabase) {
        await ref.read(supabaseProvider).auth.signOut();
        return;
      }
      await ref.read(notificationServiceProvider).unlink();
      await ref.read(firebaseAuthProvider).signOut();
    } else {
      await _localLogout();
    }
  }

  Future<void> editProfile(String name, String? birthday) => _cloud
      ? _remote('updateProfile', {
          'name': name,
          'birthday': birthday ?? state.asData?.value.me.birthday,
        })
      : _localEditProfile(name, birthday);
  Future<void> systemMatch() =>
      _cloud ? _remote('findMatch') : _localSystemMatch();
  Future<void> cancelMatch() =>
      _cloud ? _remote('cancelMatch') : Future.value();
  Future<void> react(String postId, String emoji) => _cloud
      ? _remote('reactPost', {
          'postId': postId,
          'emoji':
              state.asData?.value.posts
                      .where((p) => p.id == postId)
                      .firstOrNull
                      ?.reactions[state.asData?.value.selectedId] ==
                  emoji
              ? null
              : emoji,
        })
      : _localReact(postId, emoji);
  Future<void> reply(String postId, String message) => _cloud
      ? _api.send(message, replyToPost: postId)
      : _localReply(postId, message);
  Future<void> publish(
    String path,
    String actor,
    String? cid, {
    String caption = '',
    PostLocation? location,
  }) => _cloud
      ? _api.publish(path, actor, cid, caption, location: location)
      : _localPublish(path, actor, cid, caption: caption, location: location);
  Future<String> createInvite() async => _cloud
      ? (await _api.call('createInvite'))['code'] as String
      : _localCreateInvite();
  Future<void> join(String code) =>
      _cloud ? _remote('acceptInvite', {'code': code}) : _localJoin(code);
  Future<void> unpair() => _cloud ? _remote('unpair') : _localUnpair();
  Future<void> sendText(String content) =>
      _cloud ? _api.send(content) : _localSendText(content);
  Future<void> sendImage(String path, String actor, String cid) => _cloud
      ? _api.publish(path, actor, cid, '')
      : _localSendImage(path, actor, cid);
  Future<void> advanceDay() {
    if (_cloud) throw const LocalFailure('Đồng hồ thật dùng giờ server.');
    return _localAdvanceDay();
  }

  DateTime _now(LocalSession session) => ref
      .read(utcClockProvider)()
      .toUtc()
      .add(Duration(days: session.offsetDays));
  String _id() =>
      '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';

  Future<void> _change(
    Future<LocalSession> Function(LocalSession) update, {
    bool public = false,
  }) async {
    final previous = state.asData?.value;
    if (previous == null) {
      throw const LocalFailure('Dữ liệu chưa sẵn sàng. Hãy thử lại.');
    }
    if (previous.busy) {
      throw const LocalFailure('Đang lưu, vui lòng chờ một chút.');
    }
    if (!public && !previous.loggedIn) {
      throw const LocalFailure('Bạn cần đăng nhập trước.');
    }
    state = AsyncData(previous.copyWith(busy: true));
    try {
      final next = await update(previous);
      await ref.read(localStoreProvider).save(next);
      if (ref.mounted) state = AsyncData(next.copyWith(busy: false));
    } catch (_) {
      if (ref.mounted) state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> switchUser(String id) => _change((s) async {
    if (!s.profiles.any((p) => p.id == id)) {
      throw const LocalFailure('Hồ sơ không tồn tại.');
    }
    return s.copyWith(selectedId: id, loggedIn: false);
  });

  Future<void> _localLogin(String email, String password) => _change((s) async {
    final found = s.profiles.where(
      (p) => p.email == email.trim().toLowerCase(),
    );
    if (found.isEmpty) {
      throw const LocalFailure('mật khẩu hoặc tài khoản không đúng.');
    }
    final p = found.first;
    final valid = p.passwordHash == null
        ? demoUsers.containsKey(p.id) && password == 'Annrh123!'
        : await compute(passwordDigest, [password, p.salt!]) == p.passwordHash;
    if (!valid) throw const LocalFailure('mật khẩu hoặc tài khoản không đúng.');
    return s.copyWith(selectedId: p.id, loggedIn: true);
  }, public: true);

  Future<void> _localRegister(
    String name,
    String email,
    String password,
    String birthday,
    String gender,
  ) => _change((s) async {
    final address = email.trim().toLowerCase();
    if (name.trim().isEmpty ||
        name.length > 50 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address) ||
        password.length < 8) {
      throw const LocalFailure(
        'Nhập tên, email hợp lệ và mật khẩu ít nhất 8 ký tự.',
      );
    }
    if (s.profiles.any((p) => p.email == address)) {
      throw const LocalFailure('Email đã tồn tại.');
    }
    final salt = base64Encode(
      List.generate(16, (_) => Random.secure().nextInt(256)),
    );
    final p = LocalProfile(
      id: _id(),
      name: name.trim(),
      email: address,
      birthday: birthday,
      gender: gender,
      salt: salt,
      passwordHash: await compute(passwordDigest, [password, salt]),
    );
    return s.copyWith(
      profiles: [...s.profiles, p],
      selectedId: p.id,
      loggedIn: true,
    );
  }, public: true);

  Future<void> _localLogout() =>
      _change((s) async => s.copyWith(loggedIn: false), public: true);

  Future<void> _localEditProfile(String name, String? birthday) =>
      _change((s) async {
        if (name.trim().isEmpty || name.length > 50) {
          throw const LocalFailure('Tên từ 1 đến 50 ký tự.');
        }
        return s.copyWith(
          profiles: s.profiles
              .map(
                (p) => p.id != s.selectedId
                    ? p
                    : LocalProfile(
                        id: p.id,
                        name: name.trim(),
                        email: p.email,
                        salt: p.salt,
                        passwordHash: p.passwordHash,
                        birthday: birthday ?? p.birthday,
                        gender: p.gender,
                      ),
              )
              .toList(),
        );
      });

  Future<void> _localSystemMatch() => _change((s) async {
    if (s.activeCouple != null) {
      throw const LocalFailure('Hãy hủy cặp trước khi tìm người mới.');
    }
    final candidates =
        s.profiles
            .where((p) => p.id != s.selectedId && s.coupleFor(p.id) == null)
            .toList()
          ..shuffle();
    if (candidates.isEmpty) {
      throw const LocalFailure('Chưa có người phù hợp. Hãy thử lại sau.');
    }
    final partner = candidates.first.id;
    return s.copyWith(
      couples: [
        ...s.couples,
        LocalCouple(
          id: _id(),
          members: [s.selectedId, partner],
          created: _now(s),
          systemMatched: true,
        ),
      ],
      invites: s.invites
          .where((i) => ![s.selectedId, partner].contains(i.owner))
          .toList(),
    );
  });

  Future<void> _localReact(String postId, String emoji) => _change((s) async {
    if (!['❤️', '🥰', '😂', '😮', '🥺', '🔥'].contains(emoji)) {
      throw const LocalFailure('Cảm xúc không hợp lệ.');
    }
    final p = s.posts.where((p) => p.id == postId).firstOrNull;
    if (p == null ||
        p.owner == s.selectedId ||
        p.coupleId != s.activeCouple?.id ||
        s.activeCouple == null) {
      throw const LocalFailure('Chỉ thả cảm xúc ảnh của người đang ghép.');
    }
    final reactions = {...p.reactions};
    if (reactions[s.selectedId] == emoji) {
      reactions.remove(s.selectedId);
    } else {
      reactions[s.selectedId] = emoji;
    }
    return s.copyWith(
      posts: s.posts
          .map(
            (a) => a.id == p.id
                ? LocalPost(
                    id: p.id,
                    owner: p.owner,
                    filename: p.filename,
                    created: p.created,
                    coupleId: p.coupleId,
                    caption: p.caption,
                    location: p.location,
                    reactions: reactions,
                  )
                : a,
          )
          .toList(),
    );
  });

  Future<void> _localReply(String postId, String message) => _change((s) async {
    final p = s.posts.where((p) => p.id == postId).firstOrNull;
    if (p == null ||
        p.coupleId != s.activeCouple?.id ||
        s.activeCouple == null ||
        p.owner == s.selectedId) {
      throw const LocalFailure('Không thể trả lời ảnh này.');
    }
    final content = message.trim();
    if (content.isEmpty || content.length > 2000) {
      throw const LocalFailure('Tin nhắn từ 1 đến 2000 ký tự.');
    }
    return s.copyWith(
      events: [
        ...s.events,
        LocalEvent(
          id: _id(),
          coupleId: p.coupleId!,
          sender: s.selectedId,
          sentAt: _now(s),
          kind: 'text',
          content: content,
          replyToPost: p.id,
        ),
      ],
    );
  });

  Future<void> _localPublish(
    String path,
    String actor,
    String? cid, {
    String caption = '',
    PostLocation? location,
  }) async {
    if (location != null && !location.isValid) {
      throw const LocalFailure('Vị trí không hợp lệ.');
    }
    String? filename;
    try {
      await _change((s) async {
        if (s.selectedId != actor || s.activeCouple?.id != cid) {
          throw const LocalFailure('Hồ sơ hoặc cặp đã thay đổi. Hãy thử lại.');
        }
        final id = _id();
        filename = await ref.read(localStoreProvider).saveImage(path, id);
        final next = s.copyWith(
          posts: [
            ...s.posts,
            LocalPost(
              id: id,
              owner: actor,
              filename: filename!,
              created: _now(s),
              coupleId: cid,
              location: location,
              caption: caption.trim().substring(
                0,
                min(500, caption.trim().length),
              ),
            ),
          ],
        );
        return cid == null ? next : _append(next, 'image', filename!, id);
      });
    } catch (_) {
      if (filename != null) {
        try {
          await ref.read(localStoreProvider).removeImage(filename!);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<String> _localCreateInvite() async {
    late String code;
    await _change((s) async {
      if (s.activeCouple != null) {
        throw const LocalFailure('Hãy hủy cặp hiện tại trước.');
      }
      do {
        code = (100000 + Random.secure().nextInt(900000)).toString();
      } while (s.invites.any((i) => i.code == code));
      return s.copyWith(
        invites: [
          ...s.invites.where(
            (i) => i.owner != s.selectedId && i.expires.isAfter(_now(s)),
          ),
          LocalInvite(
            code: code,
            owner: s.selectedId,
            expires: _now(s).add(const Duration(hours: 24)),
          ),
        ],
      );
    });
    return code;
  }

  Future<void> _localJoin(String code) => _change((s) async {
    if (s.activeCouple != null) {
      throw const LocalFailure('Bạn đã có cặp. Hãy hủy cặp trước.');
    }
    final matches = s.invites.where((i) => i.code == code.trim());
    if (matches.isEmpty) {
      throw const LocalFailure('Mã mời không tồn tại hoặc đã được sử dụng.');
    }
    final invite = matches.first;
    if (invite.owner == s.selectedId) {
      throw const LocalFailure('Không thể ghép với chính mình. Hãy đổi hồ sơ.');
    }
    if (!invite.expires.isAfter(_now(s))) {
      throw const LocalFailure('Mã mời đã hết hạn. Hãy tạo mã mới.');
    }
    if (s.coupleFor(invite.owner) != null) {
      throw const LocalFailure('Người tạo mã đã có cặp.');
    }
    return s.copyWith(
      couples: [
        ...s.couples,
        LocalCouple(
          id: _id(),
          members: [invite.owner, s.selectedId],
          created: _now(s),
        ),
      ],
      invites: s.invites
          .where((i) => i.owner != invite.owner && i.owner != s.selectedId)
          .toList(),
    );
  });

  Future<void> _localUnpair() => _change((s) async {
    final couple = s.activeCouple;
    if (couple == null) throw const LocalFailure('Bạn chưa ghép cặp.');
    return s.copyWith(
      couples: s.couples
          .map(
            (c) => c.id == couple.id
                ? LocalCouple(
                    id: c.id,
                    members: c.members,
                    created: c.created,
                    ended: _now(s),
                    systemMatched: c.systemMatched,
                  )
                : c,
          )
          .toList(),
    );
  });

  Future<void> _localSendText(String text) => _change((s) async {
    final content = text.trim();
    if (content.isEmpty || content.length > 2000) {
      throw const LocalFailure('Tin nhắn cần từ 1 đến 2000 ký tự.');
    }
    return _append(s, 'text', content, _id());
  });

  LocalSession _append(LocalSession s, String kind, String content, String id) {
    final couple = s.activeCouple;
    if (couple == null) throw const LocalFailure('Hãy ghép cặp trước khi gửi.');
    return s.copyWith(
      events: [
        ...s.events,
        LocalEvent(
          id: id,
          coupleId: couple.id,
          sender: s.selectedId,
          sentAt: _now(s),
          kind: kind,
          content: content,
        ),
      ],
    );
  }

  Future<void> _localSendImage(
    String sourcePath,
    String expectedUser,
    String expectedCouple,
  ) async {
    String? filename;
    try {
      await _change((s) async {
        if (s.selectedId != expectedUser ||
            s.activeCouple?.id != expectedCouple) {
          throw const LocalFailure('Hồ sơ hoặc cặp đã thay đổi. Hãy chụp lại.');
        }
        final id = _id();
        filename = await ref.read(localStoreProvider).saveImage(sourcePath, id);
        return _append(s, 'image', filename!, id);
      });
    } catch (_) {
      if (filename != null) {
        try {
          await ref.read(localStoreProvider).removeImage(filename!);
        } catch (_) {
          /* Preserve original error. */
        }
      }
      rethrow;
    }
  }

  // Forward only: changing dates backwards could manufacture streak history.
  Future<void> _localAdvanceDay() =>
      _change((s) async => s.copyWith(offsetDays: s.offsetDays + 1));
}

Future<String> passwordDigest(List<String> input) async {
  final key =
      await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 600000,
        bits: 256,
      ).deriveKey(
        secretKey: SecretKey(utf8.encode(input[0])),
        nonce: base64Decode(input[1]),
      );
  return base64Encode(await key.extractBytes());
}
