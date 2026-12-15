import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

void main() {
  testWidgets(
    'Login is required; dashboard has only new cards; swipe profile and logout',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(MemoryLocalStore())],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/login',
      );
      container.read(appRouterProvider).go('/space');
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/login',
      );
      await tester.enterText(find.byType(TextField).at(0), 'an@annrh.local');
      await tester.enterText(find.byType(TextField).at(1), 'wrong');
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pumpAndSettle();
      expect(
        container.read(localSessionProvider).requireValue.loggedIn,
        isFalse,
      );
      await tester.enterText(find.byType(TextField).at(1), 'Annrh123!');
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng annrh'), findsOneWidget);
      expect(find.text('PhotoBooth'), findsOneWidget);
      expect(find.text('Góc vui chơi'), findsNothing);
      expect(find.text('Kho Mẫu'), findsNothing);
      await tester.tap(find.byTooltip('Hồ sơ'));
      await tester.pumpAndSettle();
      expect(find.text('an@annrh.local'), findsOneWidget);
      await tester.ensureVisible(find.text('Đăng xuất'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng xuất'));
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/login',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Calendar and tree empty states remain usable; chat has no arbitrary contacts',
    (tester) async {
      final store = MemoryLocalStore();
      final container = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      await container.read(localSessionProvider.future);
      await container
          .read(localSessionProvider.notifier)
          .login('an@annrh.local', 'Annrh123!');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await tester.pumpAndSettle();
      final router = container.read(appRouterProvider);
      router.go('/calendar');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/calendar');
      expect(find.byTooltip('Tháng trước'), findsOneWidget);
      router.go('/space');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Thêm Ảnh'), findsOneWidget);
      router.go('/chat');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/conversations');
      expect(find.text('Ghép bằng mã mời'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Right swipe/tab shows pair-and-chat when unpaired and live chat when paired',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = MemoryLocalStore();
      final container = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      await container.read(localSessionProvider.future);
      await container
          .read(localSessionProvider.notifier)
          .login('an@annrh.local', 'Annrh123!');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ghép đôi & Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Ghép đôi và bắt đầu chat'), findsOneWidget);

      await tester.tap(find.byTooltip('Về trang chủ'));
      await tester.pumpAndSettle();

      final code = await container
          .read(localSessionProvider.notifier)
          .createInvite();
      await container.read(localSessionProvider.notifier).logout();
      await tester.pumpAndSettle();
      await container
          .read(localSessionProvider.notifier)
          .login('binh@annrh.local', 'Annrh123!');
      await container.read(localSessionProvider.notifier).join(code);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ghép đôi & Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Riêng tư với An'), findsOneWidget);
      expect(find.byTooltip('Gửi tin nhắn'), findsOneWidget);
      expect(find.textContaining('Bên nhau 1 ngày'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.enterText(find.byType(TextField), 'Tin liên tiếp $i');
        await tester.tap(find.byTooltip('Gửi tin nhắn'));
        await tester.pumpAndSettle();
        expect(find.text('Riêng tư với An'), findsOneWidget);
        expect(find.text('Tin liên tiếp $i'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
