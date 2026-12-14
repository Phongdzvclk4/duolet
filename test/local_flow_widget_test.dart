import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/streak/models/local_streak.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

void main() {
  testWidgets(
    'Local pair/chat UI switches roles and protects a third profile',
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
      await tester.tap(find.text('Kết nối người ấy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạo mã mời mới'));
      await tester.pumpAndSettle();
      final invite = container
          .read(localSessionProvider)
          .requireValue
          .invites
          .single
          .code;
      await _switch(tester, 'Bình');
      await tester.enterText(find.byType(TextField), invite);
      await tester.ensureVisible(find.text('Chấp nhận và ghép cặp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chấp nhận và ghép cặp'));
      await tester.pumpAndSettle();
      expect(find.text('Đã kết nối với An'), findsOneWidget);
      final router = container.read(appRouterProvider);
      router.go('/chat');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Chào An');
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      await _switch(tester, 'An');
      expect(find.text('Chào An'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Chào Bình');
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(
        LocalStreak.calculate(
          container.read(localSessionProvider).requireValue,
          DateTime.now().toUtc(),
        ).count,
        1,
      );
      await tester.enterText(find.byType(TextField), 'Bản nháp riêng');
      await _switch(tester, 'Bình');
      expect(find.text('Bản nháp riêng'), findsNothing);
      await _switch(tester, 'Chi');
      expect(container.read(appRouterProvider), same(router));
      expect(router.routeInformationProvider.value.uri.path, '/pairing');
      expect(find.text('Chào An'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _switch(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('Đổi hồ sơ local'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Dùng hồ sơ $name'));
  await tester.pumpAndSettle();
}
