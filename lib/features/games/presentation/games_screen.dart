import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/status_view.dart';
import '../data/game_data_repository.dart';
import '../data/personal_list_repository.dart';
import 'food_wheel.dart';

class GamesScreen extends ConsumerStatefulWidget {
  const GamesScreen({super.key});
  @override
  ConsumerState<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends ConsumerState<GamesScreen> {
  int _tab = 0;
  int _level = 1;
  String _kind = 'truth';
  String? _card;
  bool _revealed = false;
  final _random = Random();
  final _used = <String>{};

  void _draw(List<String> deck) {
    if (deck.isEmpty) return;
    var remaining = deck.where((s) => !_used.contains(s)).toList();
    if (remaining.isEmpty) {
      _used.clear();
      remaining = deck;
    }
    setState(() {
      _card = remaining[_random.nextInt(remaining.length)];
      _used.add(_card!);
      _revealed = false;
    });
  }

  void _resetDeck() {
    _card = null;
    _revealed = false;
    _used.clear();
  }

  Future<void> _editFoods() async {
    final foods = ref.read(personalFoodProvider).asData?.value;
    if (foods == null) return;
    final saved = await showDialog<List<String>>(
      context: context,
      builder: (_) => _FoodEditor(foods: foods),
    );
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu danh sách trên thiết bị này.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final games = ref.watch(gameDataProvider);
    final foods = ref.watch(personalFoodProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Góc vui chơi'),
        leading: IconButton(
          tooltip: 'Quay lại',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Chơi cùng người ấy hoặc hội bạn trên một máy.'),
          const SizedBox(height: 20),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                label: Text('Ăn gì?'),
                icon: Icon(Icons.restaurant),
              ),
              ButtonSegment(value: 1, label: Text('Thật / Thách')),
              ButtonSegment(value: 2, label: Text('Rút thẻ')),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() {
              _tab = value.first;
              _resetDeck();
            }),
          ),
          const SizedBox(height: 24),
          if (_tab == 0)
            foods.when(
              loading: () =>
                  const SizedBox(height: 250, child: StatusView(loading: true)),
              error: (_, stack) => StatusView(
                title: 'Không thể tải danh sách món ăn',
                onRetry: () => ref.invalidate(personalFoodProvider),
              ),
              data: (items) => Column(
                children: [
                  Text(
                    'Hôm nay ăn gì?',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Chưa có món nào. Thêm món để bắt đầu quay.'),
                    )
                  else
                    FoodWheel(key: ValueKey(items.join('|')), foods: items),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _editFoods,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Danh sách của tôi'),
                  ),
                ],
              ),
            )
          else
            games.when(
              loading: () =>
                  const SizedBox(height: 250, child: StatusView(loading: true)),
              error: (_, stack) => StatusView(
                title: 'Không thể tải bộ thẻ',
                onRetry: () => ref.invalidate(gameDataProvider),
              ),
              data: (data) {
                final deck = _tab == 2
                    ? data.drinkingCards
                    : data.truthCards
                          .where(
                            (card) =>
                                card.level == _level && card.kind == _kind,
                          )
                          .map((card) => card.text)
                          .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_tab == 1) ...[
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 1, label: Text('Nhẹ nhàng')),
                          ButtonSegment(value: 2, label: Text('Gần hơn')),
                          ButtonSegment(value: 3, label: Text('Sâu sắc')),
                        ],
                        selected: {_level},
                        onSelectionChanged: (value) => setState(() {
                          _level = value.first;
                          _resetDeck();
                        }),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'truth',
                            label: Text('Nói thật'),
                          ),
                          ButtonSegment(
                            value: 'dare',
                            label: Text('Thử thách'),
                          ),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (value) => setState(() {
                          _kind = value.first;
                          _resetDeck();
                        }),
                      ),
                    ],
                    const SizedBox(height: 24),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Card(
                        key: ValueKey('$_card-$_revealed'),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _card == null
                              ? null
                              : () => setState(() => _revealed = !_revealed),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 220),
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Center(
                                child: Text(
                                  _card == null
                                      ? 'Rút một thẻ để bắt đầu'
                                      : _revealed
                                      ? _card!
                                      : 'Chạm để lật thẻ',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: deck.isEmpty ? null : () => _draw(deck),
                      child: Text(
                        _card == null ? 'Rút thẻ' : 'Rút thẻ tiếp theo',
                      ),
                    ),
                    if (deck.isEmpty)
                      const Text('Chưa có thẻ cho lựa chọn này.'),
                    const SizedBox(height: 16),
                    const Text('Bạn luôn có thể bỏ qua bất kỳ thẻ nào.'),
                    if (_tab == 2)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Bộ thẻ tiệc vui dùng được với nước lọc. Không có hình phạt uống.',
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FoodEditor extends ConsumerStatefulWidget {
  const _FoodEditor({required this.foods});
  final List<String> foods;
  @override
  ConsumerState<_FoodEditor> createState() => _FoodEditorState();
}

class _FoodEditorState extends ConsumerState<_FoodEditor> {
  late final _foods = [...widget.foods];
  final _input = TextEditingController();
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final value = _input.text.trim();
    setState(() {
      if (value.isEmpty) {
        _error = 'Nhập tên món ăn.';
        return;
      }
      if (_foods.length >= 12) {
        _error = 'Tối đa 12 món.';
        return;
      }
      if (_foods.any((s) => s.toLowerCase() == value.toLowerCase())) {
        _error = 'Món này đã có trong danh sách.';
        return;
      }
      _foods.add(value);
      _input.clear();
      _error = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(personalFoodProvider.notifier).save(_foods);
      if (mounted) Navigator.pop(context, _foods);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Không thể lưu. Hãy thử lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Danh sách của tôi'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _input,
                maxLength: 40,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'Tên món ăn'),
                onSubmitted: (_) => _add(),
              ),
              TextButton.icon(
                onPressed: _saving ? null : _add,
                icon: const Icon(Icons.add),
                label: const Text('Thêm món'),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (_foods.isEmpty) const Text('Chưa có món nào.'),
              for (var i = 0; i < _foods.length; i++)
                ListTile(
                  title: Text(_foods[i]),
                  trailing: IconButton(
                    tooltip: 'Xóa ${_foods[i]}',
                    onPressed: _saving
                        ? null
                        : () => setState(() => _foods.removeAt(i)),
                    icon: const Icon(Icons.close),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
        ),
      ],
    ),
  );
}
