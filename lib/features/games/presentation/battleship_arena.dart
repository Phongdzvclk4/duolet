import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/board_game_engines.dart';
import 'battleship_art.dart';
import 'battleship_board.dart';

/// Two opposing viewpoints, laid out to fit on one phone without scrolling.
class BattleshipArena extends StatelessWidget {
  const BattleshipArena({
    super.key,
    required this.fleets,
    required this.shots,
    required this.turn,
    required this.onFire,
    required this.onExit,
    required this.onRestart,
    required this.message,
    this.winner,
    this.bot = false,
    this.canFire = true,
    this.names = const ['Người 1', 'Người 2'],
  });
  final List<List<int>> fleets;
  final List<Set<int>> shots;
  final int turn;
  final int? winner;
  final bool bot;
  final bool canFire;
  final List<String> names;
  final String message;
  final ValueChanged<int> onFire;
  final VoidCallback onExit, onRestart;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.min(
        box.maxWidth - 20,
        math.max(100.0, (box.maxHeight - 112) / 2 - 44),
      );
      final finished = winner != null;
      Widget panel(int owner) {
        final coral = owner == 0;
        final incoming = shots[1 - owner];
        final groups = BattleshipEngine.splitFleet(fleets[owner]);
        final remaining = groups
            .where((s) => !s.every(incoming.contains))
            .length;
        return Expanded(
          child: ColoredBox(
            color: coral ? battleCoral : battleBlue,
            child: RotatedBox(
              quarterTurns: coral ? 0 : 2,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Semantics(
                        label: 'Hạm đội Người ${owner + 1}',
                        child: Text(
                          '${bot && owner == 1 ? 'BOT' : names[owner].toUpperCase()} • CÒN $remaining/5 TÀU',
                          style: const TextStyle(
                            color: battleInk,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: side,
                        height: side,
                        child: BattleshipBoard(
                          key: ValueKey('battle-player-$owner'),
                          ships: groups,
                          shots: incoming,
                          coral: coral,
                          reveal: finished,
                          onTap: !finished && canFire && owner != turn
                              ? onFire
                              : null,
                        ),
                      ),
                      const SizedBox(height: 7),
                      SizedBox(
                        width: side,
                        child: Row(
                          children: [
                            for (var i = 0; i < 5; i++)
                              Expanded(
                                flex: BattleshipEngine.shipSizes[i],
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: Opacity(
                                    opacity: groups[i].every(incoming.contains)
                                        ? 0.2
                                        : 1.0,
                                    child: SizedBox(
                                      height: 19,
                                      child: NavyShip(
                                        length: BattleshipEngine.shipSizes[i],
                                        index: i,
                                        coral: coral,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!finished && owner == turn)
                    Positioned(
                      bottom: 16,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: (coral ? battleCoral : battleBlue)
                                .withValues(alpha: .65),
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(
                            width: side * .29,
                            height: side * .29,
                            child: BattleCannon(coral: coral),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }

      return Column(
        children: [
          panel(1),
          Container(
            color: battleSlate,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              children: [
                Text(
                  '${shots[0].where(fleets[1].contains).length} : ${shots[1].where(fleets[0].contains).length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    finished
                        ? '${bot ? (winner == 0 ? 'Bạn' : 'Bot') : names[winner!]} đã thắng!'
                        : 'Lượt bắn · ${bot && turn == 1 ? 'Bot' : names[turn]}\nTrúng bắn tiếp • Trượt đổi lượt',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Thoát trận',
                  onPressed: onExit,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: battleSlate,
                  ),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          if (message.isNotEmpty)
            Container(
              width: double.infinity,
              color: battleSlate,
              padding: const EdgeInsets.only(left: 12, right: 12, bottom: 6),
              child: Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFFFE29B), fontSize: 10),
              ),
            ),
          if (finished)
            Container(
              color: battleSlate,
              width: double.infinity,
              child: TextButton(
                onPressed: onRestart,
                child: const Text(
                  'CHƠI LẠI',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          panel(0),
        ],
      );
    },
  );
}
