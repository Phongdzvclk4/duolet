import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';
import '../data/games_catalog.dart';

class TruthOrDareGameScreen extends StatefulWidget {
  const TruthOrDareGameScreen({super.key});

  @override
  State<TruthOrDareGameScreen> createState() => _TruthOrDareGameScreenState();
}

class _TruthOrDareGameScreenState extends State<TruthOrDareGameScreen> {
  final _random = Random();

  TruthDareMode _mode = TruthDareMode.getToKnow;
  TruthDarePrompt? _current;
  int _turn = 0;
  int _drinksTaken = 0;
  bool _initializedNames = false;
  String _playerOne = 'Bạn 1';
  String _playerTwo = 'Bạn 2';

  String get _activePlayer => _turn.isEven ? _playerOne : _playerTwo;

  void _draw(TruthDareKind? kind) {
    final chosenKind =
        kind ?? (_random.nextBool() ? TruthDareKind.truth : TruthDareKind.dare);
    final pool = truthDarePrompts
        .where((p) => p.mode == _mode && p.kind == chosenKind)
        .toList();
    if (pool.isEmpty) return;

    setState(() {
      _current = pickAvoidingLast<TruthDarePrompt>(
        pool,
        (p) => p.id,
        _current?.id,
        _random,
      );
    });
  }

  void _completeTurn({bool tookDrink = false}) {
    setState(() {
      if (tookDrink) _drinksTaken++;
      _turn++;
      _current = null;
    });
  }

  Future<void> _editPlayers() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) =>
          _EditPlayersDialog(playerOne: _playerOne, playerTwo: _playerTwo),
    );
    if (result != null && mounted) {
      setState(() {
        if (result.$1.isNotEmpty) _playerOne = result.$1;
        if (result.$2.isNotEmpty) _playerTwo = result.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Thật hay Thách',
    builder: (context, ref, session) {
      if (!_initializedNames) {
        _initializedNames = true;
        _playerOne = session.me.name;
        if (session.activeCouple != null) {
          _playerTwo = session.nameOf(
            session.activeCouple!.partnerOf(session.selectedId),
          );
        }
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SegmentedButton<TruthDareMode>(
            segments: [
              for (final m in TruthDareMode.values)
                ButtonSegment(
                  value: m,
                  icon: Icon(
                    m == TruthDareMode.getToKnow
                        ? Icons.favorite_outline
                        : Icons.local_bar_outlined,
                  ),
                  label: Text(m.label),
                ),
            ],
            selected: {_mode},
            onSelectionChanged: (v) => setState(() {
              _mode = v.first;
              _current = null;
            }),
          ),
          const SizedBox(height: 6),
          Text(
            _mode.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF716468), fontSize: 13),
          ),
          const SizedBox(height: 14),
          Card(
            elevation: 0,
            color: Colors.white,
            child: ListTile(
              leading: const Icon(Icons.people_outline),
              title: Text(
                'Đến lượt: $_activePlayer',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                _mode == TruthDareMode.drinkKing
                    ? 'Lượt thứ ${_turn + 1} • Đã cụng ly: $_drinksTaken lần'
                    : 'Lượt thứ ${_turn + 1} • $_playerOne & $_playerTwo',
              ),
              trailing: TextButton(
                onPressed: _editPlayers,
                child: const Text('Đổi tên'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _draw(TruthDareKind.truth),
                  icon: const Icon(Icons.question_answer_outlined),
                  label: const Text('Thật (Truth)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _draw(TruthDareKind.dare),
                  icon: const Icon(Icons.flash_on_outlined),
                  label: const Text('Thách (Dare)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _draw(null),
            icon: const Icon(Icons.casino_outlined),
            label: const Text('Chọn ngẫu nhiên Thật hoặc Thách'),
          ),
          const SizedBox(height: 18),
          if (_current == null)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .85),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFEDE1DC)),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.style_outlined,
                    size: 46,
                    color: Color(0xFFBA4D67),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Chọn "Thật", "Thách" hoặc "Ngẫu nhiên" để bắt đầu lượt của bạn!',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _mode == TruthDareMode.drinkKing
                      ? const [Color(0xFFFFE5CC), Color(0xFFF7D4E8)]
                      : const [Color(0xFFE1E9FC), Color(0xFFF7D4E8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(
                        label: Text(
                          '${_current!.kind.label} • ${_current!.mode.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Đổi câu khác',
                        onPressed: () => _draw(_current!.kind),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _current!.text,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  if (_current!.penalty != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.local_bar,
                            color: Color(0xFFB9751A),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _current!.penalty!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _completeTurn(),
                          child: const Text('Hoàn thành • Qua lượt'),
                        ),
                      ),
                      if (_mode == TruthDareMode.drinkKing) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => _completeTurn(tookDrink: true),
                          child: const Text('Chịu phạt uống'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _EditPlayersDialog extends StatefulWidget {
  const _EditPlayersDialog({required this.playerOne, required this.playerTwo});

  final String playerOne;
  final String playerTwo;

  @override
  State<_EditPlayersDialog> createState() => _EditPlayersDialogState();
}

class _EditPlayersDialogState extends State<_EditPlayersDialog> {
  late final TextEditingController _c1;
  late final TextEditingController _c2;

  @override
  void initState() {
    super.initState();
    _c1 = TextEditingController(text: widget.playerOne);
    _c2 = TextEditingController(text: widget.playerTwo);
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tên người chơi'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _c1,
          maxLength: 24,
          decoration: const InputDecoration(labelText: 'Người chơi 1'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _c2,
          maxLength: 24,
          decoration: const InputDecoration(labelText: 'Người chơi 2'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () =>
            Navigator.pop(context, (_c1.text.trim(), _c2.text.trim())),
        child: const Text('Lưu'),
      ),
    ],
  );
}
