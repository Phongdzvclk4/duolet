import 'dart:math';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary, RenderBox;

import 'package:couple_app/features/games/data/board_game_engines.dart';
import 'package:couple_app/features/games/presentation/battleship_board.dart';
import 'package:couple_app/features/games/presentation/battleship_screen.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

void main() {
  test('Fleet has exactly five straight vessels and 17 unique cells', () {
    expect(BattleshipEngine.shipSizes, [2, 3, 3, 4, 5]);
    for (var i = 0; i < 100; i++) {
      final fleet = BattleshipEngine.randomFleet(Random(i));
      expect(BattleshipEngine.validFleet(fleet), isTrue);
      expect(BattleshipEngine.splitFleet(fleet).map((s) => s.length), [
        2,
        3,
        3,
        4,
        5,
      ]);
    }
    expect(
      BattleshipEngine.canPlaceShip(
        occupied: {},
        startIndex: 7,
        length: 2,
        horizontal: true,
      ),
      isFalse,
    );
    expect(
      BattleshipEngine.canPlaceShip(
        occupied: {1},
        startIndex: 0,
        length: 2,
        horizontal: true,
      ),
      isFalse,
    );
    expect(BattleshipEngine.validFleet(List.filled(17, 0)), isFalse);
    var payload = BattleshipEngine.emptyPayload(hostId: 'a', guestId: 'b');
    payload['ships'] = {
      'a': BattleshipEngine.randomFleet(Random(1)),
      'b': BattleshipEngine.randomFleet(Random(2)),
    };
    payload['ready'] = {'a': true, 'b': true};
    final shot = BattleshipEngine.applyShot(
      payload: payload,
      shooterId: 'a',
      targetId: 'b',
      index: 0,
      ammo: BattleshipAmmo.normal,
    );
    expect(shot.payload['fleetVersion'], 2);
    expect(shot.payload['roundId'], payload['roundId']);
    expect(
      () => BattleshipEngine.applyShot(
        payload: shot.payload,
        shooterId: 'a',
        targetId: 'b',
        index: 0,
        ammo: BattleshipAmmo.normal,
      ),
      throwsStateError,
    );
  });

  testWidgets(
    'Hold and drag a vessel, rotate and reject an overlapping placement',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      List<int>? result;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('capture-fleet'),
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FleetEditor(
                  title: 'Hạm đội',
                  onReady: (fleet) => result = fleet,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Xoay · dọc'));
      await tester.pump();
      final roster = find.byKey(const ValueKey('ship-roster-0'));
      final board = find.byType(BattleshipBoard);
      final start = tester.getCenter(roster);
      final top = tester.getTopLeft(board);
      final cell = tester.getSize(board).width / 8;
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(top + Offset(cell / 2, cell / 2));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(find.text('Đã đặt ✓'), findsOneWidget);
      expect(result, isNull);
      final rejected = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('ship-roster-1'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await rejected.moveTo(top + Offset(cell / 2, cell / 2));
      await tester.pump();
      await rejected.up();
      await tester.pump();
      expect(find.text('Đã đặt ✓'), findsOneWidget);
      for (var i = 1; i < 5; i++) {
        await tester.tap(find.byKey(ValueKey('ship-roster-$i')));
        await tester.pump();
        final point =
            tester.getTopLeft(board) + Offset(cell / 2, cell * (i + .5));
        await tester.tapAt(point);
        await tester.pump();
      }
      expect(find.text('Đã đặt ✓'), findsNWidgets(5));
      if (const bool.fromEnvironment('CAPTURE_BATTLESHIP')) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture-fleet')),
        );
        await tester.runAsync(() async {
          final capture = await boundary.toImage(pixelRatio: 1.5);
          final data = await capture.toByteData(format: ui.ImageByteFormat.png);
          final output = File('build/screenshots/battleship-fleet.png');
          await output.parent.create(recursive: true);
          await output.writeAsBytes(data!.buffer.asUint8List());
          capture.dispose();
        });
      }
      final move = await tester.startGesture(
        tester.getTopLeft(board) + Offset(cell / 2, cell / 2),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await move.moveTo(
        tester.getTopLeft(board) + Offset(cell * 6.5, cell * 7.5),
      );
      await tester.pump();
      await move.up();
      await tester.pump();
      await tester.tap(find.text('Xoay · ngang'));
      await tester.pump();
      expect(find.textContaining('Chưa xoay được tại đây'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fleet-ready')));
      await tester.pump();
      expect(BattleshipEngine.validFleet(result!), isTrue);
      expect(result!.take(2), [62, 63]);
    },
  );

  testWidgets(
    'Offline hides fleets, changes turn on misses and keeps firing on hits',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(MemoryLocalStore())],
      );
      addTearDown(c.dispose);
      await c.read(localSessionProvider.future);
      await c
          .read(localSessionProvider.notifier)
          .login('an@annrh.local', 'Annrh123!');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const RepaintBoundary(
            key: ValueKey('capture-arena'),
            child: MaterialApp(home: BattleshipScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> reveal() async {
        await tester.ensureVisible(find.byKey(const ValueKey('reveal-player')));
        await tester.tap(find.byKey(const ValueKey('reveal-player')));
        await tester.pumpAndSettle();
      }

      for (var player = 1; player <= 2; player++) {
        expect(find.text('Chuyển máy cho Người $player'), findsOneWidget);
        expect(find.byType(BattleshipBoard), findsNothing);
        await reveal();
        await tester.tap(find.text('Xoay · dọc'));
        await tester.pump();
        for (var ship = 0; ship < 5; ship++) {
          await tester.ensureVisible(find.byType(BattleshipBoard));
          final board = find.byType(BattleshipBoard);
          final cell = tester.getSize(board).width / 8;
          await tester.tapAt(
            tester.getTopLeft(board) + Offset(cell / 2, (ship + .5) * cell),
          );
          await tester.pump();
        }
        await tester.ensureVisible(find.byKey(const ValueKey('fleet-ready')));
        await tester.tap(find.byKey(const ValueKey('fleet-ready')));
        await tester.pumpAndSettle();
        expect(find.byType(BattleshipBoard), findsNothing);
      }
      final targets = [
        0,
        1,
        8,
        9,
        10,
        16,
        17,
        18,
        24,
        25,
        26,
        27,
        32,
        33,
        34,
        35,
        36,
      ];
      Future<void> fire(int index, {int target = 1}) async {
        final board = find.byKey(ValueKey('battle-player-$target'));
        final render = tester.renderObject<RenderBox>(board);
        final size = render.size.width / 8;
        await tester.tapAt(
          render.localToGlobal(
            Offset((index % 8 + .5) * size, (index ~/ 8 + .5) * size),
          ),
        );
        await tester.pumpAndSettle();
      }

      await reveal();
      if (const bool.fromEnvironment('CAPTURE_BATTLESHIP')) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture-arena')),
        );
        await tester.runAsync(() async {
          final capture = await boundary.toImage(pixelRatio: 1);
          final bytes = await capture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final output = File('build/screenshots/battleship-arena.png');
          await output.parent.create(recursive: true);
          await output.writeAsBytes(bytes!.buffer.asUint8List());
          capture.dispose();
        });
      }
      await fire(63);
      expect(find.byType(BattleshipBoard), findsNWidgets(2));
      expect(find.byKey(const ValueKey('reveal-player')), findsNothing);
      expect(find.textContaining('Lượt bắn · Người 2'), findsOneWidget);
      await fire(63, target: 0);
      expect(find.byType(BattleshipBoard), findsNWidgets(2));
      expect(find.textContaining('Lượt bắn · Người 1'), findsOneWidget);
      for (var i = 0; i < targets.length; i++) {
        expect(find.textContaining('Lượt bắn · Người 1'), findsOneWidget);
        if (i == 1) {
          await fire(targets.first);
          expect(
            find.text('Ô này đã bắn rồi. Hãy chọn ô khác.'),
            findsOneWidget,
          );
        }
        await fire(targets[i]);
        expect(find.byType(BattleshipBoard), findsNWidgets(2));
        if (i < targets.length - 1) {
          expect(
            find.textContaining('Bắn trúng, được bắn tiếp!'),
            findsOneWidget,
          );
        }
      }
      expect(find.text('Người 1 đã thắng!'), findsOneWidget);
      expect(find.text('17 : 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
