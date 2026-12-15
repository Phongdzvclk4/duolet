import 'dart:io';
import 'dart:typed_data';

import 'package:couple_app/core/providers/backend_providers.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

void main() {
  test(
    'Live Flutter SDK: successive chat and image upload keep a valid session',
    () async {
      const email = String.fromEnvironment('TEST_EMAIL_A');
      const password = String.fromEnvironment('TEST_PASSWORD_A');
      const emailB = String.fromEnvironment('TEST_EMAIL_B');
      const passwordB = String.fromEnvironment('TEST_PASSWORD_B');
      expect(email.endsWith('@annrh-test.invalid'), isTrue);
      final client = SupabaseClient(supabaseUrl, supabasePublishableKey);
      final partner = SupabaseClient(supabaseUrl, supabasePublishableKey);
      final c = ProviderContainer(
        overrides: [
          demoModeProvider.overrideWithValue(false),
          supabaseProvider.overrideWithValue(client),
        ],
      );
      final sub = c.listen(localSessionProvider, (_, _) {});
      final dir = await Directory.systemTemp.createTemp('annrh-sdk-');
      try {
        await c.read(localSessionProvider.future);
        final api = c.read(localSessionProvider.notifier);
        await api.login(email, password);
        await partner.auth.signInWithPassword(
          email: emailB,
          password: passwordB,
        );
        await eventually(
          () => c.read(localSessionProvider).asData?.value.loggedIn == true,
        );
        final code = await api.createInvite();
        await partner.rpc('annrh_accept_invite', params: {'p_code': code});
        await eventually(
          () => c.read(localSessionProvider).asData?.value.activeCouple != null,
        );
        for (var i = 0; i < 3; i++) {
          await api.sendText('Tin SDK $i');
          await partner.rpc(
            'annrh_send_message',
            params: {'p_id': const Uuid().v4(), 'p_content': 'Phản hồi $i'},
          );
        }
        await eventually(
          () => c.read(localSessionProvider).asData?.value.events.length == 6,
        );
        expect(c.read(localSessionProvider).hasError, isFalse);
        final file = File('${dir.path}/camera.jpg');
        await file.writeAsBytes(
          image.encodeJpg(
            image.Image(width: 16, height: 16)
              ..clear(image.ColorRgb8(160, 90, 120)),
          ),
        );
        final s = c.read(localSessionProvider).requireValue;
        await api.publish(file.path, s.selectedId, s.activeCouple!.id);
        await eventually(
          () =>
              c.read(localSessionProvider).asData?.value.posts.isNotEmpty ==
              true,
        );
        final post = c.read(localSessionProvider).requireValue.posts.last;
        final bytes = await partner.functions.invoke(
          'media-download',
          body: {'path': post.filename.substring(9)},
        );
        expect(bytes.data, isA<Uint8List>());
        expect(image.decodeJpg(bytes.data as Uint8List), isNotNull);
        expect(c.read(localSessionProvider).requireValue.serverStreakCount, 1);
        await api.unpair();
        await eventually(
          () => c.read(localSessionProvider).asData?.value.activeCouple == null,
        );
      } finally {
        sub.close();
        c.dispose();
        await client.auth.signOut();
        await client.dispose();
        await partner.dispose();
        await dir.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('LIVE_SUPABASE_TEST'),
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

Future<void> eventually(bool Function() ready) async {
  final end = DateTime.now().add(const Duration(seconds: 35));
  while (!ready() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue);
}
