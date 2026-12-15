import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/board_game_engines.dart';

const navyShipColors = [
  Color(0xFF2F8D91),
  Color(0xFF4878B9),
  Color(0xFF7767B2),
  Color(0xFFB27C35),
  Color(0xFF456272),
];

/// A top-down vessel, drawn as a complete hull across its occupied cells.
class NavyShip extends StatelessWidget {
  const NavyShip({
    super.key,
    required this.length,
    required this.index,
    this.horizontal = true,
    this.selected = false,
  });
  final int length, index;
  final bool horizontal, selected;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ShipPainter(
      navyShipColors[index % 5],
      horizontal,
      selected,
      length,
    ),
  );
}

class _ShipPainter extends CustomPainter {
  _ShipPainter(this.color, this.horizontal, this.selected, this.length);
  final Color color;
  final bool horizontal, selected;
  final int length;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (!horizontal) {
      canvas.translate(0, size.height);
      canvas.rotate(-math.pi / 2);
    }
    final w = horizontal ? size.width : size.height;
    final h = horizontal ? size.height : size.width;
    canvas.translate(2, h * .12);
    final width = w - 4, height = h * .76;
    final hull = Path()
      ..moveTo(width * .07, 0)
      ..lineTo(width * .76, 0)
      ..quadraticBezierTo(width * .94, height * .08, width, height * .5)
      ..quadraticBezierTo(width * .94, height * .92, width * .76, height)
      ..lineTo(width * .07, height)
      ..quadraticBezierTo(0, height * .95, 0, height * .8)
      ..lineTo(0, height * .2)
      ..quadraticBezierTo(0, 0, width * .07, 0)
      ..close();
    canvas.drawShadow(hull, Colors.black, 3, false);
    canvas.drawPath(hull, Paint()..color = color);
    canvas.drawPath(
      hull,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.5 : 1.2
        ..color = selected ? const Color(0xFFFFD36A) : const Color(0xFFD0E9EC),
    );
    final deck = RRect.fromRectAndRadius(
      Rect.fromLTWH(width * .24, height * .18, width * .35, height * .64),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      deck,
      Paint()..color = color.withValues(red: .65, green: .76, blue: .79),
    );
    canvas.drawRect(
      Rect.fromLTWH(width * .39, height * .25, width * .12, height * .5),
      Paint()..color = const Color(0xFF243D50),
    );
    for (final x in [width * .15, width * .7]) {
      canvas.drawCircle(
        Offset(x, height / 2),
        height * .18,
        Paint()..color = const Color(0xFFB7D2D6),
      );
      canvas.drawLine(
        Offset(x, height / 2),
        Offset(x + height * .33, height / 2),
        Paint()
          ..color = const Color(0xFF203A4D)
          ..strokeWidth = 2.5,
      );
    }
    for (var i = 0; i < length; i++) {
      canvas.drawCircle(
        Offset(width * (.1 + i * .65 / length), height * .1),
        1,
        Paint()..color = Colors.white70,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShipPainter old) =>
      old.color != color ||
      old.horizontal != horizontal ||
      old.selected != selected ||
      old.length != length;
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
    this.horizontal = true,
    this.selected = 0,
  });

  /// Exactly five entries in roster order. An empty entry means not placed.
  final List<List<int>> ships;
  final Set<int> shots;
  final bool reveal, horizontal;
  final int selected;
  final ValueChanged<int>? onTap, onSelect;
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
                            border: Border.all(color: const Color(0xFFB9D9EA)),
                            color: _preview.contains(i)
                                ? (_validPreview
                                      ? const Color(0xFFBCE3C1)
                                      : const Color(0xFFF3BABA))
                                : const Color(0xFFE1F0F8),
                          ),
                          child: fired
                              ? Center(
                                  child: Icon(
                                    hit
                                        ? Icons.local_fire_department
                                        : Icons.water_drop_outlined,
                                    size: cell * .52,
                                    color: hit
                                        ? const Color(0xFFD94B38)
                                        : const Color(0xFF7396B3),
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
                child: const IgnorePointer(
                  child: Center(
                    child: Icon(
                      Icons.local_fire_department,
                      color: Color(0xFFFF552F),
                      size: 22,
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
              onDragStarted: () => widget.onSelect?.call(ship),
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
  });
  final ValueChanged<List<int>> onReady;
  final String title;
  final bool busy;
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

  @override
  Widget build(BuildContext context) {
    final placed = _ships.where((s) => s.isNotEmpty).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Hạm đội: 5 tàu · 17 ô\n1 tàu 2 ô · 2 tàu 3 ô · 1 tàu 4 ô · 1 tàu 5 ô',
        ),
        const SizedBox(height: 10),
        const Text(
          'Giữ tàu để nhấc, kéo tới ô bắt đầu rồi thả. Có thể chọn tàu rồi chạm ô để đặt. Kéo lại tàu trên biển để đổi vị trí.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 5; i++)
              LongPressDraggable<int>(
                data: i,
                onDragStarted: () => setState(() => _selected = i),
                maxSimultaneousDrags: widget.busy ? 0 : 1,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: _horizontal
                        ? BattleshipEngine.shipSizes[i] * 30
                        : 30,
                    height: _horizontal
                        ? 30
                        : BattleshipEngine.shipSizes[i] * 30,
                    child: NavyShip(
                      length: BattleshipEngine.shipSizes[i],
                      index: i,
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
                            _horizontal = _ships[i][1] == _ships[i][0] + 1;
                          }
                        }),
                  child: Container(
                    width: 96,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _selected == i
                          ? const Color(0xFFFFF1CE)
                          : Colors.white,
                      border: Border.all(
                        color: _selected == i
                            ? const Color(0xFFD9A134)
                            : const Color(0xFFC8DFEA),
                      ),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 26,
                          width: 76,
                          child: NavyShip(
                            length: BattleshipEngine.shipSizes[i],
                            index: i,
                          ),
                        ),
                        Text(
                          'Tàu ${i + 1} · ${BattleshipEngine.shipSizes[i]} ô',
                          style: const TextStyle(fontSize: 11),
                        ),
                        Text(
                          _ships[i].isEmpty ? 'Chưa đặt' : 'Đã đặt ✓',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.busy ? null : _rotate,
              icon: const Icon(Icons.rotate_90_degrees_ccw),
              label: Text('Xoay · ${_horizontal ? 'ngang' : 'dọc'}'),
            ),
            TextButton(
              onPressed: widget.busy
                  ? null
                  : () => setState(() => _ships = List.generate(5, (_) => [])),
              child: const Text('Đặt lại'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        BattleshipBoard(
          ships: _ships,
          selected: _selected,
          horizontal: _horizontal,
          canPlace: _canPlace,
          onPlace: widget.busy ? null : _place,
          onSelect: (ship) => setState(() {
            _selected = ship;
            _horizontal = _ships[ship][1] == _ships[ship][0] + 1;
          }),
          onTap: widget.busy ? null : (i) => _place(_selected, i),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('fleet-ready'),
          onPressed: placed == 5 && !widget.busy
              ? () => widget.onReady(_ships.expand((s) => s).toList())
              : null,
          icon: const Icon(Icons.lock_outline),
          label: Text(widget.busy ? 'Đang lưu…' : 'Giấu xong · $placed/5 tàu'),
        ),
      ],
    );
  }
}
