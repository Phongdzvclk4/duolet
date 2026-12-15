import 'dart:math';

enum BattleshipAmmo {
  normal('normal', 'Đạn thường', 'Bắn 1 ô'),
  area3x3('area3x3', 'Đạn nổ 3×3', 'Nổ vùng 3×3'),
  doubleShot('double', 'Đạn đôi', 'Bắn 2 ô ngang');

  const BattleshipAmmo(this.wire, this.label, this.subtitle);
  final String wire;
  final String label;
  final String subtitle;
}

class CaroEngine {
  static const int boardSize = 13;
  static const int totalCells = boardSize * boardSize;

  static Map<String, dynamic> emptyPayload() => {
    'board': List<String>.filled(totalCells, ''),
    'lastMove': -1,
    'winningLine': <int>[],
  };

  static ({Map<String, dynamic> payload, bool won, bool draw}) applyMove({
    required Map<String, dynamic> payload,
    required int index,
    required String symbol,
  }) {
    if (index < 0 || index >= totalCells) {
      throw StateError('Ô cờ không hợp lệ.');
    }
    final board = List<String>.from(
      (payload['board'] as List?)?.cast<String>() ??
          List<String>.filled(totalCells, ''),
    );
    if (board.length != totalCells) {
      throw StateError('Bàn cờ không đúng kích thước.');
    }
    if (board[index].isNotEmpty) {
      throw StateError('Ô này đã được đánh.');
    }
    board[index] = symbol;
    final winLine = findWinningLine(board, index, symbol);
    final won = winLine.isNotEmpty;
    final draw = !won && board.every((cell) => cell.isNotEmpty);
    return (
      payload: {'board': board, 'lastMove': index, 'winningLine': winLine},
      won: won,
      draw: draw,
    );
  }

  static List<int> findWinningLine(
    List<String> board,
    int lastIndex,
    String symbol,
  ) {
    final row = lastIndex ~/ boardSize;
    final col = lastIndex % boardSize;
    const dirs = [(0, 1), (1, 0), (1, 1), (1, -1)];

    for (final (dr, dc) in dirs) {
      final line = <int>[lastIndex];
      for (final sign in [-1, 1]) {
        var r = row + dr * sign;
        var c = col + dc * sign;
        while (r >= 0 &&
            r < boardSize &&
            c >= 0 &&
            c < boardSize &&
            board[r * boardSize + c] == symbol) {
          final idx = r * boardSize + c;
          if (sign < 0) {
            line.insert(0, idx);
          } else {
            line.add(idx);
          }
          r += dr * sign;
          c += dc * sign;
        }
      }
      if (line.length >= 5) return line;
    }
    return const [];
  }
}

class BattleshipEngine {
  static const int gridSize = 8;
  static const int totalCells = gridSize * gridSize;
  static const List<int> shipSizes = [2, 3, 3, 4, 5];
  static const int fleetCells = 17;

  /// Ships are serialized in roster order, preserving their boundaries even
  /// when two different vessels touch each other on the board.
  static List<List<int>> splitFleet(List<int> cells) {
    if (cells.length != fleetCells) return const [];
    var offset = 0;
    return [
      for (final length in shipSizes) cells.sublist(offset, offset += length),
    ];
  }

  static bool validFleet(List<int> cells) {
    if (cells.length != fleetCells || cells.toSet().length != fleetCells) {
      return false;
    }
    for (final ship in splitFleet(cells)) {
      final horizontal = ship[1] == ship[0] + 1;
      final expected = shipCells(
        startIndex: ship.first,
        length: ship.length,
        horizontal: horizontal,
      );
      if (expected == null ||
          !List.generate(
            ship.length,
            (i) => ship[i] == expected[i],
          ).every((v) => v)) {
        return false;
      }
    }
    return true;
  }

  static Map<String, dynamic> emptyPayload({
    required String hostId,
    required String guestId,
  }) => {
    'fleetVersion': 2,
    'roundId': DateTime.now().microsecondsSinceEpoch.toString(),
    'ships': <String, List<int>>{hostId: [], guestId: []},
    'ready': <String, bool>{hostId: false, guestId: false},
    'shots': <String, List<int>>{hostId: [], guestId: []},
    'ammo': <String, Map<String, int>>{
      hostId: {
        BattleshipAmmo.area3x3.wire: 1,
        BattleshipAmmo.doubleShot.wire: 2,
      },
      guestId: {
        BattleshipAmmo.area3x3.wire: 1,
        BattleshipAmmo.doubleShot.wire: 2,
      },
    },
    'lastTargets': <int>[],
    'lastHitCount': 0,
  };

  static List<int>? shipCells({
    required int startIndex,
    required int length,
    required bool horizontal,
  }) {
    if (startIndex < 0 || startIndex >= totalCells) return null;
    final row = startIndex ~/ gridSize;
    final col = startIndex % gridSize;
    final cells = <int>[];
    for (var i = 0; i < length; i++) {
      final r = horizontal ? row : row + i;
      final c = horizontal ? col + i : col;
      if (r >= gridSize || c >= gridSize) return null;
      cells.add(r * gridSize + c);
    }
    return cells;
  }

  static bool canPlaceShip({
    required Set<int> occupied,
    required int startIndex,
    required int length,
    required bool horizontal,
  }) {
    final cells = shipCells(
      startIndex: startIndex,
      length: length,
      horizontal: horizontal,
    );
    if (cells == null) return false;
    return cells.every((c) => !occupied.contains(c));
  }

  static List<int> randomFleet(Random rng) {
    final occupied = <int>{};
    final fleet = <int>[];
    for (final size in shipSizes) {
      var placed = false;
      for (var attempt = 0; attempt < 200; attempt++) {
        final start = rng.nextInt(totalCells);
        final horizontal = rng.nextBool();
        if (canPlaceShip(
          occupied: occupied,
          startIndex: start,
          length: size,
          horizontal: horizontal,
        )) {
          final cells = shipCells(
            startIndex: start,
            length: size,
            horizontal: horizontal,
          )!;
          occupied.addAll(cells);
          fleet.addAll(cells);
          placed = true;
          break;
        }
      }
      if (!placed) {
        return randomFleet(rng);
      }
    }
    return fleet;
  }

  static List<int> targetCellsForAmmo({
    required int index,
    required BattleshipAmmo ammo,
  }) {
    if (index < 0 || index >= totalCells) return const [];
    final row = index ~/ gridSize;
    final col = index % gridSize;
    switch (ammo) {
      case BattleshipAmmo.normal:
        return [index];
      case BattleshipAmmo.doubleShot:
        final secondCol = col + 1 < gridSize ? col + 1 : col - 1;
        return [index, row * gridSize + secondCol];
      case BattleshipAmmo.area3x3:
        final cells = <int>[];
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            final r = row + dr;
            final c = col + dc;
            if (r >= 0 && r < gridSize && c >= 0 && c < gridSize) {
              cells.add(r * gridSize + c);
            }
          }
        }
        return cells;
    }
  }

  static ({Map<String, dynamic> payload, int hitCount, bool won}) applyShot({
    required Map<String, dynamic> payload,
    required String shooterId,
    required String targetId,
    required int index,
    required BattleshipAmmo ammo,
  }) {
    final shipsRaw = (payload['ships'] as Map?) ?? const {};
    final shotsRaw = (payload['shots'] as Map?) ?? const {};
    final readyRaw = (payload['ready'] as Map?) ?? const {};
    final ammoRaw = (payload['ammo'] as Map?) ?? const {};
    if (shooterId == targetId ||
        readyRaw[shooterId] != true ||
        readyRaw[targetId] != true) {
      throw StateError('Cả hai người phải giấu xong tàu trước khi bắn.');
    }

    final targetShips = ((shipsRaw[targetId] as List?) ?? const [])
        .cast<num>()
        .map((e) => e.toInt())
        .toSet();
    final shooterShots = ((shotsRaw[shooterId] as List?) ?? const [])
        .cast<num>()
        .map((e) => e.toInt())
        .toList();
    final shooterAmmo = Map<String, int>.from(
      ((ammoRaw[shooterId] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k.toString(), (v as num).toInt()),
      ),
    );

    if (ammo != BattleshipAmmo.normal) {
      final remaining = shooterAmmo[ammo.wire] ?? 0;
      if (remaining <= 0) {
        throw StateError('Đã hết ${ammo.label}.');
      }
      shooterAmmo[ammo.wire] = remaining - 1;
    }

    final targets = targetCellsForAmmo(index: index, ammo: ammo);
    final newHits = <int>[];
    final existingSet = shooterShots.toSet();
    var added = false;
    for (final cell in targets) {
      if (existingSet.add(cell)) {
        shooterShots.add(cell);
        added = true;
        if (targetShips.contains(cell)) {
          newHits.add(cell);
        }
      }
    }
    if (!added) {
      throw StateError('Bạn đã bắn toàn bộ các ô này rồi.');
    }

    final won =
        targetShips.isNotEmpty && targetShips.every(existingSet.contains);

    final nextShots = <String, List<int>>{};
    for (final entry in shotsRaw.entries) {
      nextShots[entry.key.toString()] = (entry.value as List)
          .cast<num>()
          .map((e) => e.toInt())
          .toList();
    }
    nextShots[shooterId] = shooterShots;

    final nextAmmo = <String, Map<String, int>>{};
    for (final entry in ammoRaw.entries) {
      nextAmmo[entry.key.toString()] = Map<String, int>.from(
        (entry.value as Map).map(
          (k, v) => MapEntry(k.toString(), (v as num).toInt()),
        ),
      );
    }
    nextAmmo[shooterId] = shooterAmmo;

    return (
      payload: {
        ...payload,
        'ships': shipsRaw,
        'ready': readyRaw,
        'shots': nextShots,
        'ammo': nextAmmo,
        'lastTargets': targets,
        'lastHitCount': newHits.length,
      },
      hitCount: newHits.length,
      won: won,
    );
  }
}
