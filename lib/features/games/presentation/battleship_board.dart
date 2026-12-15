import 'dart:math' as math;

import 'battleship_art.dart';

import 'package:material_ui/material_ui.dart';

import '../data/board_game_engines.dart';

class NavyShip extends StatelessWidget {
  const NavyShip({
    super.key,
    required this.length,
    required this.index,
    this.horizontal = true,
    this.selected = false,
    this.coral = true,
  });
  final int length, index;
  final bool horizontal, selected, coral;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: ShipIllustration(
      coral ? shipRed : shipBlue,
      horizontal,
      selected,
      index,
    ),
  );
}

class BattleshipBoard extends StatefulWidget {
  const BattleshipBoard({
    super.key,
    required this.ships,
    this.shots = const {},
    this.reveal = true,
    this.onTap,
    this.onPlace,
    this.canPlace,
    this.onSelect,
    this.onGrab,
    this.horizontal = true,
    this.selected = 0,
    this.coral = true,
  });

  /// Exactly five entries in roster order. An empty entry means not placed.
  final List<List<int>> ships;
  final Set<int> shots;
  final bool reveal, horizontal, coral;
  final int selected;
  final ValueChanged<int>? onTap, onSelect, onGrab;
  final void Function(int ship, int start)? onPlace;
  final bool Function(int ship, int start)? canPlace;
  @override
  State<BattleshipBoard> createState() => _BattleshipBoardState();
}

class _BattleshipBoardState extends State<BattleshipBoard> {
  Set<int> _preview = {};
  bool _validPreview = true;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cell = constraints.maxWidth / BattleshipEngine.gridSize;
      final occupied = widget.ships.expand((s) => s).toSet();
      return SizedBox(
        height: constraints.maxWidth,
        child: Stack(
          children: [
            for (var i = 0; i < BattleshipEngine.totalCells; i++)
              Positioned(
                left: (i % 8) * cell,
                top: (i ~/ 8) * cell,
                width: cell,
                height: cell,
                child: DragTarget<int>(
                  onWillAcceptWithDetails: (details) {
                    if (widget.onPlace == null) return false;
                    setState(() {
                      _preview =
                          (BattleshipEngine.shipCells(
                                    startIndex: i,
                                    length: BattleshipEngine
                                        .shipSizes[details.data],
                                    horizontal: widget.horizontal,
                                  ) ??
                                  [i])
                              .toSet();
                      _validPreview =
                          widget.canPlace?.call(details.data, i) ?? false;
                    });
                    return _validPreview;
                  },
                  onLeave: (_) => setState(() => _preview = {}),
                  onAcceptWithDetails: (details) {
                    setState(() => _preview = {});
                    widget.onPlace?.call(details.data, i);
                  },
                  builder: (context, candidates, rejected) {
                    final fired = widget.shots.contains(i);
                    final hit = occupied.contains(i) && fired;
                    return Semantics(
                      label:
                          'Ô ${String.fromCharCode(65 + i ~/ 8)}${i % 8 + 1}${fired ? (hit ? ', trúng tàu' : ', trượt') : ''}',
                      button: widget.onTap != null,
                      child: GestureDetector(
                        key: ValueKey('sea-cell-$i'),
                        onTap: () => widget.onTap?.call(i),
                        child: Container(
                          margin: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: Colors.transparent),
                            color: _preview.contains(i)
                                ? (_validPreview
                                      ? const Color(0xFFBCE3C1)
                                      : const Color(0xFFF3BABA))
                                : hit
                                ? battleInk
                                : (widget.coral
                                      ? const Color(0xFF9D624F)
                                      : const Color(0xFF356477)),
                          ),
                          child: fired && !hit
                              ? Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: ShotMark(
                                    hit: hit,
                                    color: widget.coral
                                        ? battleCoral
                                        : battleBlue,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            for (var ship = 0; ship < widget.ships.length; ship++)
              if (widget.ships[ship].isNotEmpty &&
                  (widget.reveal ||
                      widget.ships[ship].every(widget.shots.contains)))
                _positionedShip(ship, cell),
            // Hit markers remain above the hull artwork.
            for (final i in widget.shots.where(occupied.contains))
              Positioned(
                left: i % 8 * cell,
                top: i ~/ 8 * cell,
                width: cell,
                height: cell,
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: ShotMark(
                      hit: true,
                      color: widget.coral ? battleCoral : battleBlue,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _positionedShip(int ship, double cell) {
    final cells = widget.ships[ship];
    final horizontal = cells[1] == cells[0] + 1;
    final width = (horizontal ? cells.length : 1) * cell;
    final height = (horizontal ? 1 : cells.length) * cell;
    final art = SizedBox(
      width: width,
      height: height,
      child: NavyShip(
        length: cells.length,
        index: ship,
        horizontal: horizontal,
        selected: widget.onPlace != null && ship == widget.selected,
        coral: widget.coral,
      ),
    );
    return Positioned(
      left: cells.first % 8 * cell,
      top: cells.first ~/ 8 * cell,
      width: width,
      height: height,
      child: widget.onPlace == null
          ? IgnorePointer(child: art)
          : LongPressDraggable<int>(
              data: ship,
              onDragStarted: () => widget.onGrab?.call(ship),
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: Material(
                color: Colors.transparent,
                child: Opacity(
                  opacity: .8,
                  child: SizedBox(
                    width: (widget.horizontal ? cells.length : 1) * cell,
                    height: (widget.horizontal ? 1 : cells.length) * cell,
                    child: NavyShip(
                      length: cells.length,
                      index: ship,
                      coral: widget.coral,
                      horizontal: widget.horizontal,
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: .25, child: art),
              child: GestureDetector(
                onTap: () => widget.onSelect?.call(ship),
                child: art,
              ),
            ),
    );
  }
}

class FleetEditor extends StatefulWidget {
  const FleetEditor({
    super.key,
    required this.onReady,
    required this.title,
    this.busy = false,
    this.coral = true,
  });
  final ValueChanged<List<int>> onReady;
  final String title;
  final bool busy;
  final bool coral;
  @override
  State<FleetEditor> createState() => _FleetEditorState();
}

class _FleetEditorState extends State<FleetEditor> {
  List<List<int>> _ships = List.generate(5, (_) => []);
  int _selected = 0;
  bool _horizontal = false;
  bool _canPlace(int ship, int start) => BattleshipEngine.canPlaceShip(
    occupied: {
      for (var i = 0; i < _ships.length; i++)
        if (i != ship) ..._ships[i],
    },
    startIndex: start,
    length: BattleshipEngine.shipSizes[ship],
    horizontal: _horizontal,
  );
  void _place(int ship, int start) {
    if (widget.busy) return;
    if (!_canPlace(ship, start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tàu bị chồng hoặc ra ngoài bản đồ. Hãy chọn vị trí khác.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _ships[ship] = BattleshipEngine.shipCells(
        startIndex: start,
        length: BattleshipEngine.shipSizes[ship],
        horizontal: _horizontal,
      )!;
      final next = _ships.indexWhere((s) => s.isEmpty);
      _selected = next < 0 ? ship : next;
    });
  }

  void _rotate() {
    setState(() {
      _horizontal = !_horizontal;
      final current = _ships[_selected];
      if (current.isNotEmpty && !_canPlace(_selected, current.first)) {
        _horizontal = !_horizontal;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa xoay được tại đây. Kéo tàu sang vị trí rộng hơn rồi xoay.',
            ),
          ),
        );
        return;
      }
      if (current.isNotEmpty && _canPlace(_selected, current.first)) {
        _ships[_selected] = BattleshipEngine.shipCells(
          startIndex: current.first,
          length: current.length,
          horizontal: _horizontal,
        )!;
      }
    });
  }

  void _randomize() => setState(() {
    _ships = BattleshipEngine.splitFleet(
      BattleshipEngine.randomFleet(math.Random()),
    );
    _selected = 0;
    _horizontal = _ships[0][1] == _ships[0][0] + 1;
  });

  @override
  Widget build(BuildContext context) {
    final placed = _ships.where((s) => s.isNotEmpty).length;
    final sea = widget.coral ? battleCoral : battleBlue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            children: [
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Giữ để kéo tàu • Chạm tàu đã đặt để xoay',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFBDC4D2),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('random-fleet'),
                onPressed: widget.busy ? null : _randomize,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2589CA),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'NGẪU NHIÊN',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: sea,
            borderRadius: BorderRadius.circular(22),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              const Text(
                '5 TÀU • 17 Ô',
                style: TextStyle(color: battleInk, fontWeight: FontWeight.w900),
              ),
              const Text(
                '1 tàu 2 ô · 2 tàu 3 ô · 1 tàu 4 ô · 1 tàu 5 ô',
                style: TextStyle(color: battleInk, fontSize: 11),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < 5; i++)
                    LongPressDraggable<int>(
                      data: i,
                      maxSimultaneousDrags: widget.busy ? 0 : 1,
                      dragAnchorStrategy: pointerDragAnchorStrategy,
                      onDragStarted: () => setState(() => _selected = i),
                      feedback: Material(
                        color: Colors.transparent,
                        child: SizedBox(
                          width: _horizontal
                              ? BattleshipEngine.shipSizes[i] * 34
                              : 34,
                          height: _horizontal
                              ? 34
                              : BattleshipEngine.shipSizes[i] * 34,
                          child: NavyShip(
                            length: BattleshipEngine.shipSizes[i],
                            index: i,
                            coral: widget.coral,
                            horizontal: _horizontal,
                          ),
                        ),
                      ),
                      child: InkWell(
                        key: ValueKey('ship-roster-$i'),
                        onTap: widget.busy
                            ? null
                            : () => setState(() {
                                _selected = i;
                                if (_ships[i].isNotEmpty) {
                                  _horizontal =
                                      _ships[i][1] == _ships[i][0] + 1;
                                }
                              }),
                        child: Container(
                          width: BattleshipEngine.shipSizes[i] * 27 + 22,
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selected == i
                                  ? const Color(0xFFFFE587)
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 28,
                                width: double.infinity,
                                child: NavyShip(
                                  length: BattleshipEngine.shipSizes[i],
                                  index: i,
                                  coral: widget.coral,
                                ),
                              ),
                              Text(
                                'Tàu ${i + 1} · ${BattleshipEngine.shipSizes[i]} ô',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: battleInk,
                                ),
                              ),
                              Text(
                                _ships[i].isEmpty ? 'Chưa đặt' : 'Đã đặt ✓',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: battleInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: widget.busy ? null : _rotate,
                    icon: const Icon(Icons.rotate_90_degrees_ccw),
                    label: Text('Xoay · ${_horizontal ? 'ngang' : 'dọc'}'),
                    style: TextButton.styleFrom(foregroundColor: battleInk),
                  ),
                  TextButton(
                    onPressed: widget.busy
                        ? null
                        : () => setState(
                            () => _ships = List.generate(5, (_) => []),
                          ),
                    style: TextButton.styleFrom(foregroundColor: battleInk),
                    child: const Text('Đặt lại'),
                  ),
                ],
              ),
              BattleshipBoard(
                ships: _ships,
                coral: widget.coral,
                selected: _selected,
                horizontal: _horizontal,
                canPlace: _canPlace,
                onPlace: widget.busy ? null : _place,
                onSelect: (ship) {
                  setState(() {
                    _selected = ship;
                    _horizontal = _ships[ship][1] == _ships[ship][0] + 1;
                  });
                  _rotate();
                },
                onGrab: (ship) => setState(() {
                  _selected = ship;
                  _horizontal = _ships[ship][1] == _ships[ship][0] + 1;
                }),
                onTap: widget.busy ? null : (i) => _place(_selected, i),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('fleet-ready'),
                  onPressed: placed == 5 && !widget.busy
                      ? () => widget.onReady(_ships.expand((s) => s).toList())
                      : null,
                  icon: const Icon(Icons.bolt),
                  label: Text(
                    widget.busy ? 'Đang lưu…' : 'SẴN SÀNG · $placed/5 tàu',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF3CAE55),
                    disabledBackgroundColor: battleSlate.withValues(alpha: .3),
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
