import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../models/local_session.dart';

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

class LocalSessionController extends AsyncNotifier<LocalSession> {
  @override
  Future<LocalSession> build() => ref.read(localStoreProvider).load();

  DateTime _now(LocalSession session) => ref
      .read(utcClockProvider)()
      .toUtc()
      .add(Duration(days: session.offsetDays));
  String _id() =>
      '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';

  Future<void> _change(
    Future<LocalSession> Function(LocalSession) update,
  ) async {
    final previous = state.asData?.value;
    if (previous == null) {
      throw const LocalFailure('Dữ liệu chưa sẵn sàng. Hãy thử lại.');
    }
    if (previous.busy) {
      throw const LocalFailure('Đang lưu, vui lòng chờ một chút.');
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
    if (!demoUsers.containsKey(id)) {
      throw const LocalFailure('Hồ sơ không tồn tại.');
    }
    return s.copyWith(selectedId: id);
  });

  Future<String> createInvite() async {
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

  Future<void> join(String code) => _change((s) async {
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

  Future<void> unpair() => _change((s) async {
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
                  )
                : c,
          )
          .toList(),
    );
  });

  Future<void> sendText(String text) => _change((s) async {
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

  Future<void> sendImage(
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
  Future<void> advanceDay() =>
      _change((s) async => s.copyWith(offsetDays: s.offsetDays + 1));
}
