import 'package:couple_app/core/providers/backend_providers.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/core/services/platform_media.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'Web browser uploads a picked Blob with caption/location and partner downloads it',
    () async {
      final client = SupabaseClient(supabaseUrl, supabasePublishableKey);
      final partner = SupabaseClient(supabaseUrl, supabasePublishableKey);
      final c = ProviderContainer(
        overrides: [
          demoModeProvider.overrideWithValue(false),
          supabaseProvider.overrideWithValue(client),
        ],
      );
      final subscription = c.listen(localSessionProvider, (_, _) {});
      String? path;
      try {
        await c.read(localSessionProvider.future);
        final api = c.read(localSessionProvider.notifier);
        await api.login(
          const String.fromEnvironment('TEST_EMAIL_A'),
          const String.fromEnvironment('TEST_PASSWORD_A'),
        );
        await partner.auth.signInWithPassword(
          email: const String.fromEnvironment('TEST_EMAIL_B'),
          password: const String.fromEnvironment('TEST_PASSWORD_B'),
        );
        await _eventually(
          () => c.read(localSessionProvider).asData?.value.loggedIn == true,
        );
        final invite = await api.createInvite();
        await partner.rpc('annrh_accept_invite', params: {'p_code': invite});
        await _eventually(
          () => c.read(localSessionProvider).asData?.value.activeCouple != null,
        );
        final bytes = image.encodeJpg(
          image.Image(width: 32, height: 24)
            ..clear(image.ColorRgb8(230, 140, 160)),
        );
        path = await stagePickedMedia(
          XFile.fromData(
            bytes,
            name: 'browser-camera.jpg',
            mimeType: 'image/jpeg',
          ),
        );
        expect(path.startsWith('blob:'), isTrue);
        const location = PostLocation(
          latitude: 16.0544,
          longitude: 108.2022,
          label: 'Đà Nẵng',
        );
        final s = c.read(localSessionProvider).requireValue;
        await api.publish(
          path,
          s.selectedId,
          s.activeCouple!.id,
          caption: 'Ảnh từ trình duyệt',
          location: location,
        );
        await _eventually(
          () =>
              c.read(localSessionProvider).asData?.value.posts.isNotEmpty ==
              true,
        );
        final session = await partner.rpc('annrh_session') as Map;
        final post = (session['posts'] as List).last as Map;
        expect(post['caption'], 'Ảnh từ trình duyệt');
        expect(post['location'], location.toJson());
        final response = await partner.functions.invoke(
          'media-download',
          body: {'path': (post['filename'] as String).substring(9)},
        );
        expect(image.decodeJpg(response.data as Uint8List)!.width, 32);
        await api.unpair();
      } finally {
        if (path != null) await removeTempMedia(path);
        subscription.close();
        c.dispose();
        await client.dispose();
        await partner.dispose();
      }
    },
    skip: !kIsWeb || !const bool.fromEnvironment('LIVE_SUPABASE_TEST'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

Future<void> _eventually(bool Function() ready) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue);
}
