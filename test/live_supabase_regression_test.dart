import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:couple_app/core/providers/backend_providers.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:couple_app/features/moments/presentation/local_photo.dart';
import 'package:couple_app/features/moments/data/pinboard_repository.dart';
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
        final source = image.Image(width: 1800, height: 1000);
        final random = Random(42);
        for (final pixel in source) {
          pixel.setRgb(
            random.nextInt(256),
            random.nextInt(256),
            random.nextInt(256),
          );
        }
        await file.writeAsBytes(image.encodeJpg(source, quality: 95));
        final s = c.read(localSessionProvider).requireValue;
        final uploadTimer = Stopwatch()..start();
        const place = PostLocation(
          latitude: 16.0544,
          longitude: 108.2022,
          label: 'Hẹn hò Đà Nẵng',
        );
        await api.publish(
          file.path,
          s.selectedId,
          s.activeCouple!.id,
          caption: 'Một ngày có nhau',
          location: place,
        );
        uploadTimer.stop();
        await eventually(
          () =>
              c.read(localSessionProvider).asData?.value.posts.isNotEmpty ==
              true,
        );
        final post = c.read(localSessionProvider).requireValue.posts.last;
        expect(post.caption, 'Một ngày có nhau');
        expect(post.location?.toJson(), place.toJson());
        final partnerSession = await partner.rpc('annrh_session') as Map;
        expect(
          (partnerSession['posts'] as List).last['location'],
          place.toJson(),
        );
        final downloadTimer = Stopwatch()..start();
        final bytes = await partner.functions.invoke(
          'media-download',
          body: {'path': post.filename.substring(9)},
        );
        downloadTimer.stop();
        expect(bytes.data, isA<Uint8List>());
        final downloaded = bytes.data as Uint8List;
        expect(image.decodeJpg(downloaded)!.width, 1600);
        expect(downloaded.length, lessThan((await file.length()) ~/ 2));
        final photoSubscription = c.listen(
          cloudPhotoProvider(post.filename),
          (_, _) {},
        );
        final firstLoad = await c.read(
          cloudPhotoProvider(post.filename).future,
        );
        photoSubscription.close();
        final cachedLoad = await c.read(
          cloudPhotoProvider(post.filename).future,
        );
        expect(identical(firstLoad, cachedLoad), isTrue);
        // Timings are observations on this network, not a latency guarantee.
        // ignore: avoid_print
        print(
          'Media: ${await file.length()} -> ${downloaded.length} bytes; '
          'upload+publish ${uploadTimer.elapsedMilliseconds} ms; '
          'partner download ${downloadTimer.elapsedMilliseconds} ms; cache reused',
        );
        expect(c.read(localSessionProvider).requireValue.serverStreakCount, 1);
        final pins = c.read(pinboardRepositoryProvider);
        final pin = await pins.addItem(
          scopeId: s.activeCouple!.id,
          paired: true,
          ownerId: s.selectedId,
          localImagePath: file.path,
          x: 600,
          y: 1200,
        );
        final thumbPath = pin.thumbnailRef!.substring(9);
        final thumbnail = await partner.functions.invoke(
          'media-download',
          body: {'path': thumbPath},
        );
        expect(
          (thumbnail.data as Uint8List).length,
          lessThanOrEqualTo(48 * 1024),
        );
        final hd = await partner.functions.invoke(
          'media-download',
          body: {'path': pin.imageRef.substring(9)},
        );
        expect(
          image.decodeJpg(hd.data as Uint8List)!.width,
          greaterThan(image.decodeJpg(thumbnail.data as Uint8List)!.width),
        );
        expect(
          await pins.updateTransform(
            scopeId: s.activeCouple!.id,
            paired: true,
            itemId: pin.id,
            actorId: s.selectedId,
            x: 1200,
            y: 1200,
            scale: 1.3,
            rotation: .2,
          ),
          2,
        );
        await api.unpair();
        await expectLater(
          partner.functions.invoke('media-download', body: {'path': thumbPath}),
          throwsA(isA<FunctionException>()),
        );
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
