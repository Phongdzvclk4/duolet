import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/features/games/data/personal_list_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:couple_app/features/local/data/local_store.dart';

import 'support/memory_local_store.dart';

void main() {
  testWidgets('Local home opens games and reveals a truth card', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          personalFoodProvider.overrideWith(_MemoryFoods.new),
          localStoreProvider.overrideWithValue(MemoryLocalStore()),
        ],
        child: const CoupleApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bản local • chưa kết nối Firebase'), findsOneWidget);
    await tester.ensureVisible(find.text('Góc vui chơi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Góc vui chơi'));
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay ăn gì?'), findsOneWidget);
    await tester.tap(find.text('Thật / Thách'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Rút thẻ'));
    await tester.pumpAndSettle();
    expect(find.text('Chạm để lật thẻ'), findsOneWidget);
    await tester.tap(find.text('Chạm để lật thẻ'));
    await tester.pumpAndSettle();
    expect(find.text('Chạm để lật thẻ'), findsNothing);
    expect(find.text('Rút thẻ tiếp theo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Personal list can be saved empty and renders empty state', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          personalFoodProvider.overrideWith(_MemoryFoods.new),
          localStoreProvider.overrideWithValue(MemoryLocalStore()),
        ],
        child: const CoupleApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Góc vui chơi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Góc vui chơi'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Danh sách của tôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Danh sách của tôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Xóa Phở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(
      find.text('Chưa có món nào. Thêm món để bắt đầu quay.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bootstrap error has retry and can recover', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(MemoryLocalStore()),
          firebaseBootstrapProvider.overrideWith((ref) async {
            if (attempts++ == 0) throw StateError('test failure');
          }),
        ],
        child: const CoupleApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Không thể khởi tạo ứng dụng'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Một chút quan tâm,\nmỗi ngày.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Signed-out Firebase session blocks private routes but permits games',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          demoModeProvider.overrideWithValue(false),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          activeCoupleIdProvider.overrideWith((ref) => Stream.value(null)),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await tester.pumpAndSettle();
      final router = container.read(appRouterProvider);
      expect(router.routeInformationProvider.value.uri.path, '/login');
      router.go('/chat');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/login');
      router.go('/games');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/games');
      expect(tester.takeException(), isNull);
    },
  );
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _MemoryFoods extends PersonalFoodController {
  @override
  Future<List<String>> build() async => ['Phở'];
  @override
  Future<void> save(List<String> foods) async {
    state = AsyncData(List.unmodifiable(foods));
  }
}
