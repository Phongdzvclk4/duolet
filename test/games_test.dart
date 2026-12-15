import 'dart:math';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/features/games/data/games_catalog.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

Future<ProviderContainer> _bootLoggedInApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [localStoreProvider.overrideWithValue(MemoryLocalStore())],
  );
  addTearDown(container.dispose);

  await container.read(localSessionProvider.future);
  await container
      .read(localSessionProvider.notifier)
      .login('an@annrh.local', 'Annrh123!');

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const CoupleApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  test('Games catalog covers food tiers, truth/dare modes, and helpers', () {
    expect(
      defaultFoodOptions.where((e) => e.tier == FoodTier.student),
      isNotEmpty,
    );
    expect(
      defaultFoodOptions.where((e) => e.tier == FoodTier.premium),
      isNotEmpty,
    );
    expect(
      truthDarePrompts.where((e) => e.mode == TruthDareMode.getToKnow),
      isNotEmpty,
    );
    expect(
      truthDarePrompts.where(
        (e) => e.mode == TruthDareMode.drinkKing && e.penalty != null,
      ),
      isNotEmpty,
    );
    expect(coupleSyncQuestions.length, greaterThanOrEqualTo(5));

    expect(wheelIndexForRotation(0, 4), 0);
    expect(wheelIndexForRotation(-pi / 2, 4), 1);

    final rng = Random(42);
    final pool = defaultFoodOptions.take(2).toList();
    final picked = pickAvoidingLast(pool, (e) => e.id, pool.first.id, rng);
    expect(picked.id, pool.last.id);
  });

  testWidgets(
    'Dashboard Trò chơi opens hub with 3 games and food picker works',
    (tester) async {
      await _bootLoggedInApp(tester);

      expect(find.text('Trò chơi'), findsOneWidget);
      await tester.tap(find.text('Trò chơi'));
      await tester.pumpAndSettle();

      expect(find.text('Góc chơi cùng nhau'), findsOneWidget);
      expect(find.text('Chọn món đi date'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Thật hay Thách'));
      expect(find.text('Thật hay Thách'), findsOneWidget);
      expect(find.text('Hiểu ý nhau'), findsOneWidget);

      await tester.tap(find.text('Chọn món đi date'));
      await tester.pumpAndSettle();
      expect(find.text('Sinh viên'), findsOneWidget);
      expect(find.text('Cao cấp'), findsOneWidget);

      await tester.tap(find.text('Cao cấp'));
      await tester.pumpAndSettle();
      expect(find.text('Steak & Rượu vang'), findsOneWidget);

      await tester.tap(find.text('Rút thẻ bí ẩn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thẻ #1'));
      await tester.pumpAndSettle();
      expect(find.text('Hôm nay mình ăn (Cao cấp)'), findsOneWidget);

      await tester.ensureVisible(find.text('Tự chọn món'));
      await tester.tap(find.text('Tự chọn món'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Bánh mì chảo');
      await tester.tap(find.widgetWithText(FilledButton, 'Thêm món'));
      await tester.pumpAndSettle();
      expect(find.text('Bánh mì chảo'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Truth or Dare and Couple Sync games work end to end', (
    tester,
  ) async {
    await _bootLoggedInApp(tester);

    await tester.tap(find.text('Trò chơi'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thật hay Thách'));
    await tester.tap(find.text('Thật hay Thách'));
    await tester.pumpAndSettle();
    expect(find.text('Tìm hiểu nhau'), findsOneWidget);
    expect(find.text('Drink King'), findsOneWidget);

    await tester.tap(find.text('Drink King'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thật (Truth)'));
    await tester.pumpAndSettle();
    expect(find.text('Chịu phạt uống'), findsOneWidget);

    await tester.tap(find.text('Hoàn thành • Qua lượt'));
    await tester.pumpAndSettle();
    expect(find.text('Đến lượt: Bạn 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Về trang chủ'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hiểu ý nhau'));
    await tester.pumpAndSettle();
    expect(find.text('Lượt của An (chọn bí mật):'), findsOneWidget);

    final firstOption = coupleSyncQuestions.first.options.first;
    await tester.tap(find.text(firstOption));
    await tester.pumpAndSettle();
    expect(find.text('An đã chọn xong!'), findsOneWidget);

    await tester.tap(find.text('Đến lượt Bạn 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(firstOption));
    await tester.pumpAndSettle();

    expect(find.text('Trùng ý rồi! (+1 Đồng điệu)'), findsOneWidget);
    expect(find.text('Trùng ý: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
