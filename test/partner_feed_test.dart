import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:couple_app/features/moments/presentation/moment_draft_fields.dart';
import 'package:couple_app/features/moments/presentation/partner_moment_feed.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

void main() {
  testWidgets(
    'Partner feed replies to the correct photo, reacts and disappears after unpair',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(MemoryLocalStore())],
      );
      addTearDown(c.dispose);
      await c.read(localSessionProvider.future);
      final api = c.read(localSessionProvider.notifier);
      await api.login('an@annrh.local', 'Annrh123!');
      final invite = await api.createInvite();
      await api.login('binh@annrh.local', 'Annrh123!');
      await api.join(invite);
      final cid = c.read(localSessionProvider).requireValue.activeCouple!.id;
      await api.publish(
        '/test.jpg',
        'binh',
        cid,
        caption: 'Hẹn hò hôm nay',
        location: const PostLocation(
          latitude: 21.0285,
          longitude: 105.8542,
          label: 'Hà Nội',
        ),
      );
      final postId = c.read(localSessionProvider).requireValue.posts.last.id;
      await api.login('an@annrh.local', 'Annrh123!');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Scaffold(
              body: CustomScrollView(slivers: [PartnerMomentFeedSliver()]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hẹn hò hôm nay'), findsOneWidget);
      expect(find.text('Hà Nội'), findsOneWidget);
      await tester.tap(find.byTooltip('Thả ❤️'));
      await tester.pumpAndSettle();
      expect(
        c.read(localSessionProvider).requireValue.posts.last.reactions['an'],
        '❤️',
      );
      await tester.enterText(
        find.byKey(ValueKey('reply-input-$postId')),
        'Đi cùng nhau nhé!',
      );
      await tester.tap(find.byTooltip('Gửi trả lời'));
      await tester.pumpAndSettle();
      expect(
        c.read(localSessionProvider).requireValue.events.last.replyToPost,
        postId,
      );
      expect(
        c.read(localSessionProvider).requireValue.events.last.content,
        'Đi cùng nhau nhé!',
      );
      await api.unpair();
      await tester.pumpAndSettle();
      expect(find.byType(PartnerMomentCard), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Caption draft is editable and persists when the dialog closes', (
    tester,
  ) async {
    final caption = TextEditingController();
    addTearDown(caption.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomentDraftFields(
            caption: caption,
            location: null,
            onLocation: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Thêm caption'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('moment-caption')),
      'Một ngày có nhau',
    );
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(caption.text, 'Một ngày có nhau');
    expect(find.text('Một ngày có nhau'), findsOneWidget);
  });
}
