import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';
import '../data/games_catalog.dart';

enum _SyncPhase { playerOnePick, handoff, playerTwoPick, reveal, summary }

class CoupleSyncGameScreen extends StatefulWidget {
  const CoupleSyncGameScreen({super.key});

  @override
  State<CoupleSyncGameScreen> createState() => _CoupleSyncGameScreenState();
}

class _CoupleSyncGameScreenState extends State<CoupleSyncGameScreen> {
  static const _roundCount = 5;

  late final List<CoupleSyncQuestion> _questions;
  int _index = 0;
  int _matches = 0;
  int? _p1Choice;
  int? _p2Choice;
  _SyncPhase _phase = _SyncPhase.playerOnePick;
  bool _initializedNames = false;
  String _playerOne = 'Bạn 1';
  String _playerTwo = 'Bạn 2';

  @override
  void initState() {
    super.initState();
    _questions = coupleSyncQuestions.take(_roundCount).toList();
  }

  void _pickP1(int choice) {
    setState(() {
      _p1Choice = choice;
      _phase = _SyncPhase.handoff;
    });
  }

  void _pickP2(int choice) {
    setState(() {
      _p2Choice = choice;
      if (_p1Choice == choice) _matches++;
      _phase = _SyncPhase.reveal;
    });
  }

  void _nextQuestion() {
    setState(() {
      if (_index + 1 >= _questions.length) {
        _phase = _SyncPhase.summary;
      } else {
        _index++;
        _p1Choice = null;
        _p2Choice = null;
        _phase = _SyncPhase.playerOnePick;
      }
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _matches = 0;
      _p1Choice = null;
      _p2Choice = null;
      _phase = _SyncPhase.playerOnePick;
    });
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Hiểu ý nhau',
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

      final q = _questions[_index];
      final synced = _p1Choice != null && _p1Choice == _p2Choice;

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Row(
            children: [
              Chip(label: Text('Câu ${_index + 1}/${_questions.length}')),
              const SizedBox(width: 8),
              Chip(
                avatar: const Icon(Icons.favorite, size: 16),
                label: Text('Trùng ý: $_matches'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_phase == _SyncPhase.summary)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF7D4E8), Color(0xFFFFEDCB)],
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.celebration_outlined,
                    size: 52,
                    color: Color(0xFFBA4D67),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Độ đồng điệu: $_matches/${_questions.length}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _matches >= 4
                        ? '$_playerOne & $_playerTwo tâm đầu ý hợp cực kỳ!'
                        : _matches >= 2
                        ? 'Khá hiểu nhau rồi đó, chơi thêm ván nữa xem sao!'
                        : 'Càng khác nhau càng nhiều chuyện để tâm sự hôm nay!',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _restart,
                    icon: const Icon(Icons.replay),
                    label: const Text('Chơi lại từ đầu'),
                  ),
                ],
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFEDE1DC)),
              ),
              child: Text(
                q.question,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_phase == _SyncPhase.handoff)
              Card(
                elevation: 0,
                color: const Color(0xFFFFF4E6),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 44,
                        color: Color(0xFFB9751A),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$_playerOne đã chọn xong!',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Hãy đưa điện thoại cho $_playerTwo để chọn đáp án bí mật.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            setState(() => _phase = _SyncPhase.playerTwoPick),
                        child: Text('Đến lượt $_playerTwo'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_phase == _SyncPhase.reveal)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: synced
                      ? const Color(0xFFE7F6EC)
                      : const Color(0xFFFFEEF1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      synced
                          ? 'Trùng ý rồi! (+1 Đồng điệu)'
                          : 'Khác ý nhau mất rồi!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: synced
                            ? const Color(0xFF1F7A3E)
                            : const Color(0xFFBA4D67),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ChoiceResult(
                      player: _playerOne,
                      answer: q.options[_p1Choice!],
                    ),
                    const SizedBox(height: 8),
                    _ChoiceResult(
                      player: _playerTwo,
                      answer: q.options[_p2Choice!],
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _nextQuestion,
                      child: Text(
                        _index + 1 >= _questions.length
                            ? 'Xem tổng kết'
                            : 'Câu tiếp theo',
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Text(
                _phase == _SyncPhase.playerOnePick
                    ? 'Lượt của $_playerOne (chọn bí mật):'
                    : 'Lượt của $_playerTwo (chọn bí mật):',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < q.options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      backgroundColor: Colors.white,
                      alignment: Alignment.centerLeft,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => _phase == _SyncPhase.playerOnePick
                        ? _pickP1(i)
                        : _pickP2(i),
                    child: Text(q.options[i]),
                  ),
                ),
            ],
          ],
        ],
      );
    },
  );
}

class _ChoiceResult extends StatelessWidget {
  const _ChoiceResult({required this.player, required this.answer});

  final String player;
  final String answer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .85),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          player,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF716468),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(answer, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}
