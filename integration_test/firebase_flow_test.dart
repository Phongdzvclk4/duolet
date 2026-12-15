import 'dart:io';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/streak/models/local_streak.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as image;
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Firebase Auth + callable + Firestore + Storage end-to-end', (
    tester,
  ) async {
    expect(
      useFirebaseEmulators,
      isTrue,
      reason: 'This test must never run against production.',
    );
    final c = ProviderContainer();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final emailA = 'a$stamp@example.test', emailB = 'b$stamp@example.test';
    final password = 'EmulatorTest123!';
    File? file;
    try {
      await c.read(firebaseBootstrapProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const CoupleApp()),
      );
      await tester.pumpAndSettle();
      final api = c.read(localSessionProvider.notifier);
      await api.register(
        'Alpha',
        emailA,
        password,
        birthday: '2000-05-20',
        gender: 'female',
      );
      await _until(
        tester,
        () => c.read(localSessionProvider).asData?.value.loggedIn == true,
      );
      final uidA = c.read(firebaseAuthProvider).currentUser!.uid;
      final code = await api.createInvite();
      await api.logout();
      await tester.pumpAndSettle();
      await api.register(
        'Beta',
        emailB,
        password,
        birthday: '2000-05-20',
        gender: 'female',
      );
      await _until(
        tester,
        () =>
            c.read(localSessionProvider).asData?.value.selectedId ==
            c.read(firebaseAuthProvider).currentUser?.uid,
      );
      final uidB = c.read(firebaseAuthProvider).currentUser!.uid;
      await api.join(code);
      await _until(
        tester,
        () => c.read(localSessionProvider).asData?.value.activeCouple != null,
      );
      final cid = c.read(localSessionProvider).requireValue.activeCouple!.id;
      final root = await getTemporaryDirectory();
      file = File('${root.path}/firebase_test_$stamp.jpg');
      await file.writeAsBytes(
        image.encodeJpg(
          image.Image(width: 60, height: 60)
            ..clear(image.ColorRgb8(210, 160, 130)),
        ),
      );
      await api.publish(file.path, uidB, cid);
      await _until(
        tester,
        () =>
            c.read(localSessionProvider).asData?.value.posts.isNotEmpty == true,
      );
      final id = c.read(localSessionProvider).requireValue.posts.single.id;
      await api.logout();
      await tester.pumpAndSettle();
      await api.login(emailA, password);
      await _until(
        tester,
        () =>
            c.read(localSessionProvider).asData?.value.selectedId == uidA &&
            c.read(localSessionProvider).asData?.value.posts.isNotEmpty == true,
      );
      await api.react(id, '❤️');
      await api.reply(id, 'Chào từ Firebase Emulator');
      await _until(
        tester,
        () =>
            c.read(localSessionProvider).asData?.value.events.isNotEmpty ==
                true &&
            c.read(localSessionProvider).asData?.value.serverStreakCount == 1,
      );
      final s = c.read(localSessionProvider).requireValue;
      expect(s.posts.single.reactions[uidA], '❤️');
      expect(s.events.single.replyToPost, id);
      expect(LocalStreak.calculate(s, DateTime.now().toUtc()).count, 1);
      final bytes = await c
          .read(firebaseStorageProvider)
          .ref(s.posts.single.filename.substring(6))
          .getData();
      expect(bytes, isNotEmpty);
      await api.unpair();
      await _until(
        tester,
        () => c.read(localSessionProvider).asData?.value.activeCouple == null,
      );
      await api.logout();
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
      if (file != null && await file.exists()) await file.delete();
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  final end = DateTime.now().add(const Duration(seconds: 40));
  while (!ready()) {
    if (DateTime.now().isAfter(end)) {
      fail('Firebase session did not update in time.');
    }
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}
