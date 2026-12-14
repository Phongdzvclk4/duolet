import 'dart:io';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/streak/models/local_streak.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Pair, switch roles, chat, capture real photo and count streak', (
    tester,
  ) async {
    // Separate app-private directory; never modify the user's demo session.
    final parent = await getApplicationSupportDirectory();
    final directory = await Directory(
      '${parent.path}/flow_test_${DateTime.now().microsecondsSinceEpoch}',
    ).create();
    final store = FileLocalStore(directory: directory);
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    try {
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
      final code = container
          .read(localSessionProvider)
          .requireValue
          .invites
          .single
          .code;
      await tester.tap(find.byTooltip('Đổi hồ sơ local'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dùng hồ sơ Bình'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), code);
      // Hide the keyboard without popping the Flutter route.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chấp nhận và ghép cặp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chấp nhận và ghép cặp'));
      await tester.pumpAndSettle();
      expect(find.text('Đã kết nối với An'), findsOneWidget);
      await tester.tap(find.byTooltip('Về trang chủ'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Trò chuyện'), 250);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trò chuyện'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Chào An từ Bình');
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(find.text('Chào An từ Bình'), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Đổi hồ sơ local'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dùng hồ sơ An'));
      await tester.pumpAndSettle();
      expect(find.text('Chào An từ Bình'), findsOneWidget);
      await tester.tap(find.byTooltip('Chụp ảnh gửi'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 60),
      );
      expect(find.text('Camera chưa sẵn sàng'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Chụp ảnh'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 60),
      );
      expect(find.text('Gửi ảnh'), findsOneWidget);
      await tester.tap(find.text('Gửi ảnh'));
      await tester.pumpAndSettle();
      final session = container.read(localSessionProvider).requireValue;
      expect(session.events.where((e) => e.kind == 'image'), hasLength(1));
      expect(session.events.where((e) => e.kind == 'text'), hasLength(1));
      expect(LocalStreak.calculate(session, DateTime.now().toUtc()).count, 1);
      final photo = session.events.singleWhere((e) => e.kind == 'image');
      expect(
        await File(await store.imagePath(photo.content)).length(),
        greaterThan(0),
      );
      final reloaded = await FileLocalStore(directory: directory).load();
      expect(reloaded.events.length, 2);
      expect(reloaded.activeCouple?.id, session.activeCouple?.id);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await directory.delete(recursive: true);
    }
  });
}
