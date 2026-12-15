import 'package:couple_app/features/games/presentation/battleship_board.dart';
import 'package:couple_app/features/games/presentation/battleship_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android offline: random fleets, opposing boards and hit keeps turn',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: BattleshipScreen())),
      );
      await tester.pumpAndSettle();
      Future<void> reveal() async {
        await tester.ensureVisible(find.byKey(const ValueKey('reveal-player')));
        await tester.tap(find.byKey(const ValueKey('reveal-player')));
        await tester.pumpAndSettle();
      }

      for (var player = 1; player <= 2; player++) {
        await reveal();
        await tester.ensureVisible(find.byKey(const ValueKey('random-fleet')));
        await tester.tap(find.byKey(const ValueKey('random-fleet')));
        await tester.pumpAndSettle();
        expect(find.text('Đã đặt ✓'), findsNWidgets(5));
        await tester.ensureVisible(find.byType(BattleshipBoard));
        await tester.ensureVisible(find.byKey(const ValueKey('fleet-ready')));
        await tester.tap(find.byKey(const ValueKey('fleet-ready')));
        await tester.pumpAndSettle();
        expect(find.byType(BattleshipBoard), findsNothing);
      }
      await reveal();
      Future<void> fire(int index) async {
        final finder = find.byKey(const ValueKey('battle-player-1'));
        final render = tester.renderObject<RenderBox>(finder);
        final cell = render.size.width / 8;
        await tester.tapAt(
          render.localToGlobal(
            Offset((index % 8 + .5) * cell, (index ~/ 8 + .5) * cell),
          ),
        );
        await tester.pumpAndSettle();
      }

      final fleet = tester
          .widget<BattleshipBoard>(
            find.byKey(const ValueKey('battle-player-1')),
          )
          .ships
          .expand((s) => s)
          .toSet();
      await fire(fleet.first);
      expect(find.textContaining('Bắn trúng, được bắn tiếp!'), findsOneWidget);
      expect(find.byType(BattleshipBoard), findsNWidgets(2));
      await fire(
        List.generate(64, (i) => i).firstWhere((i) => !fleet.contains(i)),
      );
      expect(find.byType(BattleshipBoard), findsNWidgets(2));
      expect(find.byKey(const ValueKey('reveal-player')), findsNothing);
      expect(find.textContaining('Lượt bắn · Người 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
