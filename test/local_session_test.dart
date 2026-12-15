import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:couple_app/features/streak/models/local_streak.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_local_store.dart';

void main() {
  late ProviderContainer container;
  late MemoryLocalStore store;
  late DateTime now;
  LocalSession read() => container.read(localSessionProvider).requireValue;
  LocalSessionController controller() =>
      container.read(localSessionProvider.notifier);
  Future<void> pair() async {
    final code = await controller().createInvite();
    await controller().login('binh@annrh.local', 'Annrh123!');
    await controller().join(code);
  }

  setUp(() async {
    store = MemoryLocalStore();
    now = DateTime.utc(2026, 12, 14, 16, 59); // 23:59 UTC+7
    container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        utcClockProvider.overrideWithValue(() => now),
      ],
    );
    await container.read(localSessionProvider.future);
    await controller().login('an@annrh.local', 'Annrh123!');
  });
  tearDown(() => container.dispose());

  test(
    'Invite validates self, invalid code, expiration, consumption and 1-1',
    () async {
      var code = await controller().createInvite();
      await expectLater(controller().join(code), throwsA(isA<LocalFailure>()));
      await controller().login('binh@annrh.local', 'Annrh123!');
      await expectLater(
        controller().join('000000'),
        throwsA(isA<LocalFailure>()),
      );
      await controller().advanceDay();
      await expectLater(controller().join(code), throwsA(isA<LocalFailure>()));
      await controller().login('an@annrh.local', 'Annrh123!');
      code = await controller().createInvite();
      await controller().login('binh@annrh.local', 'Annrh123!');
      await controller().join(code);
      expect(read().coupleFor('an')?.id, read().coupleFor('binh')?.id);
      expect(read().invites, isEmpty);
      await expectLater(
        controller().createInvite(),
        throwsA(isA<LocalFailure>()),
      );
      await controller().login('chi@annrh.local', 'Annrh123!');
      await expectLater(controller().join(code), throwsA(isA<LocalFailure>()));
      final otherCode = await controller().createInvite();
      await controller().login('an@annrh.local', 'Annrh123!');
      await expectLater(
        controller().join(otherCode),
        throwsA(isA<LocalFailure>()),
      );
      expect(read().couples.where((c) => c.active), hasLength(1));
    },
  );

  test(
    'Both users count once per day; skipped day resets; UTC+7 midnight works',
    () async {
      await pair();
      await controller().sendText('Bình gửi');
      expect(LocalStreak.calculate(read(), now).count, 0);
      await controller().login('an@annrh.local', 'Annrh123!');
      await controller().sendText('An gửi');
      expect(LocalStreak.calculate(read(), now).count, 1);
      await controller().sendText('Thêm tin không tăng lại');
      expect(LocalStreak.calculate(read(), now).count, 1);
      now = now.add(const Duration(minutes: 2)); // Next calendar day in UTC+7
      expect(LocalStreak.calculate(read(), now).count, 1);
      expect(LocalStreak.calculate(read(), now).todayMembers, isEmpty);
      await controller().sendText('Ngày mới');
      await controller().login('binh@annrh.local', 'Annrh123!');
      final couple = read().activeCouple!;
      await controller().sendImage('/capture.jpg', 'binh', couple.id);
      expect(LocalStreak.calculate(read(), now).count, 2);
      await controller().advanceDay();
      expect(LocalStreak.calculate(read(), now).count, 2);
      await controller().advanceDay();
      expect(LocalStreak.calculate(read(), now).count, 0);
      await controller().sendText('Bắt đầu lại');
      await controller().login('an@annrh.local', 'Annrh123!');
      await controller().sendText('Cùng bắt đầu');
      expect(LocalStreak.calculate(read(), now).count, 1);
    },
  );

  test(
    'Unpair clears both users; new couple has separate chat and streak',
    () async {
      await pair();
      await controller().sendText('Tin cặp cũ');
      final old = read().activeCouple!.id;
      await controller().unpair();
      expect(read().coupleFor('an'), isNull);
      expect(read().coupleFor('binh'), isNull);
      await expectLater(
        controller().sendText('Không được gửi'),
        throwsA(isA<LocalFailure>()),
      );
      final invite = await controller().createInvite();
      await controller().login('chi@annrh.local', 'Annrh123!');
      await controller().join(invite);
      expect(read().activeCouple!.id, isNot(old));
      expect(read().visibleEvents, isEmpty);
      expect(read().events, hasLength(1));
      expect(LocalStreak.calculate(read(), now).count, 0);
      await controller().login('an@annrh.local', 'Annrh123!');
      expect(read().visibleEvents, isEmpty);
      expect(read().activeCouple, isNull);
    },
  );

  test('Failed save rolls back state and removes orphan image', () async {
    await pair();
    store.failSave = true;
    await expectLater(controller().sendText('Không lưu được'), throwsException);
    expect(read().busy, isFalse);
    expect(read().events, isEmpty);
    await expectLater(
      controller().sendImage('/photo.jpg', 'binh', read().activeCouple!.id),
      throwsException,
    );
    expect(store.images, isEmpty);
    expect(read().events, isEmpty);
    store.failSave = false;
    await controller().sendText('Thử lại thành công');
    expect(read().events.single.content, 'Thử lại thành công');
  });

  test('Stale camera actor/couple cannot send into another session', () async {
    await pair();
    final couple = read().activeCouple!;
    await controller().login('an@annrh.local', 'Annrh123!');
    await expectLater(
      controller().sendImage('/photo.jpg', 'binh', couple.id),
      throwsA(isA<LocalFailure>()),
    );
    expect(store.images, isEmpty);
  });

  test('Concurrent send is rejected while snapshot is saving', () async {
    await pair();
    final blocking = _BlockingStore()..saved = read();
    final other = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(blocking)],
    );
    addTearDown(other.dispose);
    await other.read(localSessionProvider.future);
    final ctrl = other.read(localSessionProvider.notifier);
    final pending = ctrl.sendText('Tin đầu');
    await expectLater(
      ctrl.sendText('Bấm lần hai'),
      throwsA(isA<LocalFailure>()),
    );
    blocking.release.complete();
    await pending;
    expect(other.read(localSessionProvider).requireValue.events, hasLength(1));
  });

  test(
    'File snapshot overwrites and reloads; images survive restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'couple_local_test_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final disk = FileLocalStore(directory: directory);
      expect((await disk.load()).events, isEmpty);
      await pair();
      await controller().sendText('Lưu rồi mở lại');
      await disk.save(read());
      await controller().advanceDay();
      await disk.save(read());
      final reloaded = await FileLocalStore(directory: directory).load();
      expect(reloaded.offsetDays, 1);
      expect(reloaded.events.single.content, 'Lưu rồi mở lại');
      final source = File('${directory.path}/capture.tmp');
      await source.writeAsBytes([255, 216, 255, 217]);
      final name = await disk.saveImage(source.path, 'photo_test');
      expect(await File(await disk.imagePath(name)).readAsBytes(), [
        255,
        216,
        255,
        217,
      ]);
      await expectLater(disk.imagePath('../secret.jpg'), throwsFormatException);
      final stateFile = File('${directory.path}/session.json');
      await stateFile.writeAsString('{broken');
      await expectLater(disk.load(), throwsFormatException);
      expect(await stateFile.readAsString(), '{broken');
    },
  );

  test('Malformed snapshot rejects overlapping active memberships', () {
    final c = LocalCouple(id: '1', members: ['an', 'binh'], created: now);
    final d = LocalCouple(id: '2', members: ['an', 'chi'], created: now);
    final json = jsonDecode(
      jsonEncode(LocalSession(couples: [c, d]).toJson()),
    ) as Map<String, dynamic>;
    expect(() => LocalSession.fromJson(json), throwsFormatException);
  });
}

class _BlockingStore extends MemoryLocalStore {
  final release = Completer<void>();
  @override
  Future<void> save(LocalSession session) async {
    await release.future;
    await super.save(session);
  }
}
