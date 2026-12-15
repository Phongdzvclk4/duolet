import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';
import '../data/games_catalog.dart';

enum _FoodPlayMode { wheel, card }

class FoodPickerGameScreen extends StatefulWidget {
  const FoodPickerGameScreen({super.key});

  @override
  State<FoodPickerGameScreen> createState() => _FoodPickerGameScreenState();
}

class _FoodPickerGameScreenState extends State<FoodPickerGameScreen>
    with SingleTickerProviderStateMixin {
  final _random = Random();
  late final AnimationController _spinController;
  late Animation<double> _spinAnimation;

  FoodTier _tier = FoodTier.student;
  _FoodPlayMode _playMode = _FoodPlayMode.wheel;
  List<FoodOption> _items = List<FoodOption>.of(defaultFoodOptions);
  double _currentAngle = 0;
  FoodOption? _selected;
  int? _revealedCardIndex;
  List<FoodOption> _cardDeck = [];

  List<FoodOption> get _activePool =>
      _items.where((item) => item.tier == _tier).toList();

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _spinAnimation = const AlwaysStoppedAnimation(0);
    _shuffleDeck();
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _shuffleDeck() {
    final pool = List<FoodOption>.of(_activePool)..shuffle(_random);
    _cardDeck = pool.take(4).toList();
    _revealedCardIndex = null;
  }

  void _switchTier(FoodTier tier) {
    if (_spinController.isAnimating || _tier == tier) return;
    setState(() {
      _tier = tier;
      _selected = null;
      _shuffleDeck();
    });
  }

  Future<void> _spinWheel() async {
    final pool = _activePool;
    if (pool.isEmpty || _spinController.isAnimating) return;

    final turns = 4 + _random.nextInt(3);
    final extra = _random.nextDouble() * 2 * pi;
    final target = _currentAngle + turns * 2 * pi + extra;

    _spinAnimation = Tween<double>(begin: _currentAngle, end: target).animate(
      CurvedAnimation(parent: _spinController, curve: Curves.easeOutCubic),
    );
    setState(() => _selected = null);
    await _spinController.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _currentAngle = target % (2 * pi);
      final idx = wheelIndexForRotation(_currentAngle, pool.length);
      _selected = pool[idx];
    });
  }

  void _pickCard(int index) {
    if (index < 0 || index >= _cardDeck.length) return;
    setState(() {
      _revealedCardIndex = index;
      _selected = _cardDeck[index];
    });
  }

  Future<void> _addCustomFood() async {
    final created = await showDialog<FoodOption>(
      context: context,
      builder: (_) => _AddCustomFoodDialog(initialTier: _tier),
    );

    if (created != null && mounted) {
      setState(() {
        _items = [created, ..._items];
        _tier = created.tier;
        _selected = created;
        _shuffleDeck();
      });
    }
  }

  void _removeItem(FoodOption item) {
    setState(() {
      _items = _items.where((e) => e.id != item.id).toList();
      if (_selected?.id == item.id) _selected = null;
      _shuffleDeck();
    });
  }

  void _restoreDefaults() {
    setState(() {
      final customOnly = _items.where((e) => e.isCustom).toList();
      _items = [...customOnly, ...defaultFoodOptions];
      _selected = null;
      _shuffleDeck();
    });
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Chọn món đi date',
    builder: (context, ref, session) {
      final pool = _activePool;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SegmentedButton<FoodTier>(
            segments: [
              for (final t in FoodTier.values)
                ButtonSegment(
                  value: t,
                  icon: Icon(
                    t == FoodTier.student
                        ? Icons.school_outlined
                        : Icons.diamond_outlined,
                  ),
                  label: Text(t.label),
                ),
            ],
            selected: {_tier},
            onSelectionChanged: (v) => _switchTier(v.first),
          ),
          const SizedBox(height: 6),
          Text(
            'Gói ${_tier.label}: ${_tier.subtitle}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF716468), fontSize: 13),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  selected: _playMode == _FoodPlayMode.wheel,
                  label: const Center(child: Text('Quay vòng quay')),
                  avatar: const Icon(Icons.explore_outlined, size: 18),
                  onSelected: (_) =>
                      setState(() => _playMode = _FoodPlayMode.wheel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  selected: _playMode == _FoodPlayMode.card,
                  label: const Center(child: Text('Rút thẻ bí ẩn')),
                  avatar: const Icon(Icons.style_outlined, size: 18),
                  onSelected: (_) => setState(() {
                    _playMode = _FoodPlayMode.card;
                    _shuffleDeck();
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (pool.isEmpty)
            Card(
              elevation: 0,
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.no_meals_outlined, size: 44),
                    const SizedBox(height: 10),
                    Text(
                      'Chưa có món nào trong gói ${_tier.label}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _addCustomFood,
                          icon: const Icon(Icons.add),
                          label: const Text('Thêm món tự chọn'),
                        ),
                        OutlinedButton(
                          onPressed: _restoreDefaults,
                          child: const Text('Khôi phục mặc định'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else if (_playMode == _FoodPlayMode.wheel)
            _WheelStage(
              pool: pool,
              animation: _spinAnimation,
              spinning: _spinController.isAnimating,
              onSpin: _spinWheel,
            )
          else
            _CardDeckStage(
              deck: _cardDeck,
              revealedIndex: _revealedCardIndex,
              onPick: _pickCard,
              onShuffle: () => setState(() {
                _selected = null;
                _shuffleDeck();
              }),
            ),
          if (_selected != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFEDCB), Color(0xFFF7D4E8)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  Text(
                    'Hôm nay mình ăn (${_selected!.tier.label})',
                    style: const TextStyle(
                      color: Color(0xFF7D5015),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selected!.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _selected!.note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF5D4C51)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Danh sách món (${pool.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _addCustomFood,
                icon: const Icon(Icons.add),
                label: const Text('Tự chọn món'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in pool)
            Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  item.isCustom
                      ? Icons.star_outline_rounded
                      : Icons.restaurant_outlined,
                  color: const Color(0xFFB9751A),
                ),
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(item.note),
                trailing: IconButton(
                  tooltip: 'Bỏ món này',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _removeItem(item),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _WheelStage extends StatelessWidget {
  const _WheelStage({
    required this.pool,
    required this.animation,
    required this.spinning,
    required this.onSpin,
  });

  final List<FoodOption> pool;
  final Animation<double> animation;
  final bool spinning;
  final VoidCallback onSpin;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SizedBox(
              width: 260,
              height: 260,
              child: AnimatedBuilder(
                animation: animation,
                builder: (_, child) =>
                    Transform.rotate(angle: animation.value, child: child),
                child: CustomPaint(painter: _FoodWheelPainter(pool)),
              ),
            ),
          ),
          const Icon(
            Icons.arrow_drop_down_rounded,
            size: 42,
            color: Color(0xFFBA4D67),
          ),
        ],
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: spinning ? null : onSpin,
        icon: const Icon(Icons.casino_outlined),
        label: Text(spinning ? 'Đang quay...' : 'Quay chọn món'),
      ),
    ],
  );
}

class _FoodWheelPainter extends CustomPainter {
  _FoodWheelPainter(this.items);
  final List<FoodOption> items;

  static const _palette = [
    Color(0xFFFCE2DB),
    Color(0xFFFFF0D1),
    Color(0xFFE6ECFC),
    Color(0xFFF6D9EA),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2;
    final sweep = (2 * pi) / items.length;
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (var i = 0; i < items.length; i++) {
      final start = -pi / 2 - sweep / 2 + i * sweep;
      final paint = Paint()..color = _palette[i % _palette.length];
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(rect, start, sweep, true, paint);
      canvas.drawArc(rect, start, sweep, true, borderPaint);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + sweep / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: items[i].name,
          style: const TextStyle(
            color: Color(0xFF33262A),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: radius * .62);
      tp.paint(canvas, Offset(radius * .28, -tp.height / 2));
      canvas.restore();
    }

    canvas.drawCircle(center, 18, Paint()..color = const Color(0xFFBA4D67));
    canvas.drawCircle(center, 18, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _FoodWheelPainter oldDelegate) =>
      oldDelegate.items != items;
}

class _CardDeckStage extends StatelessWidget {
  const _CardDeckStage({
    required this.deck,
    required this.revealedIndex,
    required this.onPick,
    required this.onShuffle,
  });

  final List<FoodOption> deck;
  final int? revealedIndex;
  final ValueChanged<int> onPick;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text(
        'Chạm vào một thẻ bất kỳ để lật gợi ý hôm nay',
        style: TextStyle(color: Color(0xFF6B5D61)),
      ),
      const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: deck.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.45,
        ),
        itemBuilder: (context, index) {
          final isOpen = revealedIndex == index;
          final option = deck[index];
          return Material(
            color: isOpen ? const Color(0xFFFFF1E4) : const Color(0xFFBA4D67),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => onPick(index),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Center(
                  child: isOpen
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              option.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              option.tier.label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF8C5318),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.favorite_border,
                              color: Colors.white,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Thẻ #${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: onShuffle,
        icon: const Icon(Icons.shuffle),
        label: const Text('Xáo thẻ mới'),
      ),
    ],
  );
}

class _AddCustomFoodDialog extends StatefulWidget {
  const _AddCustomFoodDialog({required this.initialTier});

  final FoodTier initialTier;

  @override
  State<_AddCustomFoodDialog> createState() => _AddCustomFoodDialogState();
}

class _AddCustomFoodDialogState extends State<_AddCustomFoodDialog> {
  final _nameCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late FoodTier _targetTier;

  @override
  void initState() {
    super.initState();
    _targetTier = widget.initialTier;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Thêm món đi date tự chọn'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Tên món hoặc quán',
              hintText: 'Ví dụ: Phở cuốn Ngũ Xã',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteCtrl,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Ghi chú ngắn (không bắt buộc)',
              hintText: 'Ví dụ: Hẹn lúc 19h tối thứ Bảy',
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<FoodTier>(
            segments: [
              for (final t in FoodTier.values)
                ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {_targetTier},
            onSelectionChanged: (v) => setState(() => _targetTier = v.first),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () {
          final name = _nameCtrl.text.trim();
          if (name.isEmpty) return;
          final note = _noteCtrl.text.trim();
          Navigator.pop(
            context,
            FoodOption(
              id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
              name: name,
              note: note.isEmpty ? 'Món đi date hai bạn tự chọn' : note,
              tier: _targetTier,
              isCustom: true,
            ),
          );
        },
        child: const Text('Thêm món'),
      ),
    ],
  );
}
