import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/presentation/local_scaffold.dart';
import '../application/games_controller.dart';
import '../data/board_game_engines.dart';
import '../models/game_models.dart';

enum _CaroMode { online, passAndPlay }

class CaroScreen extends ConsumerStatefulWidget {
  const CaroScreen({super.key});

  @override
  ConsumerState<CaroScreen> createState() => _CaroScreenState();
}

class _CaroScreenState extends ConsumerState<CaroScreen> {
  _CaroMode _mode = _CaroMode.online;
  bool _modeInitialized = false;

  // Local pass-and-play state.
  List<String> _localBoard = List<String>.filled(CaroEngine.totalCells, '');
  String _localTurn = 'X';
  int _localLastMove = -1;
  List<int> _localWinLine = const [];
  String? _localWinner;
  bool _localDraw = false;

  void _resetLocal() {
    setState(() {
      _localBoard = List<String>.filled(CaroEngine.totalCells, '');
      _localTurn = 'X';
      _localLastMove = -1;
      _localWinLine = const [];
      _localWinner = null;
      _localDraw = false;
    });
  }

  void _playLocal(int index) {
    if (_localWinner != null || _localDraw) return;
    if (_localBoard[index].isNotEmpty) return;
    final res = CaroEngine.applyMove(
      payload: {
        'board': _localBoard,
        'lastMove': _localLastMove,
        'winningLine': _localWinLine,
      },
      index: index,
      symbol: _localTurn,
    );
    setState(() {
      _localBoard = List<String>.from(res.payload['board'] as List);
      _localLastMove = res.payload['lastMove'] as int;
      _localWinLine = List<int>.from(res.payload['winningLine'] as List);
      if (res.won) {
        _localWinner = _localTurn;
      } else if (res.draw) {
        _localDraw = true;
      } else {
        _localTurn = _localTurn == 'X' ? 'O' : 'X';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<void>>(gamesControllerProvider, (_, next) {
      if (next.hasError && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${next.error}')));
      }
    });

    return LocalScaffold(
      title: 'Caro 5 ô',
      builder: (context, ref, session) {
        final hasPartner = session.activeCouple != null;
        if (!_modeInitialized) {
          _modeInitialized = true;
          _mode = hasPartner ? _CaroMode.online : _CaroMode.passAndPlay;
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
          children: [
            SegmentedButton<_CaroMode>(
              segments: [
                ButtonSegment(
                  value: _CaroMode.online,
                  enabled: hasPartner,
                  icon: const Icon(Icons.wifi_tethering),
                  label: const Text('Online 2 người'),
                ),
                const ButtonSegment(
                  value: _CaroMode.passAndPlay,
                  icon: Icon(Icons.people_outline),
                  label: Text('Chơi chung 1 máy'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            if (!hasPartner)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Ghép đôi để chơi Caro Online realtime với người ấy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF716468)),
                ),
              ),
            const SizedBox(height: 12),
            if (_mode == _CaroMode.online)
              _buildOnlineCaro(ref, session)
            else
              _buildLocalCaro(),
          ],
        );
      },
    );
  }

  Widget _buildOnlineCaro(WidgetRef ref, dynamic session) {
    final coupleCtx = ref.watch(activeCoupleContextProvider);
    if (coupleCtx == null) {
      return const StatusView(
        title: 'Chưa ghép cặp',
        message: 'Hãy ghép cặp trước khi chơi Caro Online.',
      );
    }
    final roomAsync = ref.watch(gamesRoomProvider(GameKind.caro.wire));
    final busy = ref.watch(gamesControllerProvider).isLoading;

    return roomAsync.when(
      loading: () => const StatusView(loading: true),
      error: (err, _) => StatusView(
        title: 'Không thể tải bàn Caro',
        message: '$err',
        onRetry: () => ref.invalidate(gamesRoomProvider(GameKind.caro.wire)),
      ),
      data: (room) {
        if (room == null) {
          return Card(
            elevation: 0,
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Icon(
                    Icons.grid_on_rounded,
                    size: 48,
                    color: Color(0xFFBA4D67),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Chưa có ván Caro nào',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Bắt đầu ván Caro 5 quân (13×13) đồng bộ từng nước đi realtime.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => ref
                              .read(gamesControllerProvider.notifier)
                              .startCaroRoom(),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Bắt đầu ván Caro'),
                  ),
                ],
              ),
            ),
          );
        }

        final board = List<String>.from(
          (room.payload['board'] as List?)?.cast<String>() ??
              List<String>.filled(CaroEngine.totalCells, ''),
        );
        final lastMove = (room.payload['lastMove'] as num?)?.toInt() ?? -1;
        final winLine = ((room.payload['winningLine'] as List?) ?? const [])
            .cast<num>()
            .map((e) => e.toInt())
            .toSet();
        final mySymbol = room.hostId == coupleCtx.meId ? 'X' : 'O';
        final myTurn =
            room.status == GameRoomStatus.playing &&
            room.turnUserId == coupleCtx.meId;
        final finished = room.status == GameRoomStatus.finished;
        final iWon = room.winnerId == coupleCtx.meId;
        final isDraw = finished && room.winnerId == null;
        final partnerName = session.nameOf(coupleCtx.partnerId) as String;

        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: finished
                    ? (iWon ? const Color(0xFFE7F6EC) : const Color(0xFFFFEEF1))
                    : (myTurn
                          ? const Color(0xFFE8F1FF)
                          : const Color(0xFFF6F2EF)),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      finished
                          ? (isDraw
                                ? 'Hòa rồi! Chơi ván mới nhé.'
                                : iWon
                                ? 'Bạn ($mySymbol) đã thắng!'
                                : '$partnerName đã thắng!')
                          : (myTurn
                                ? 'Lượt của bạn (quân $mySymbol)'
                                : 'Đang chờ $partnerName đánh…'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => ref
                              .read(gamesControllerProvider.notifier)
                              .startCaroRoom(),
                    child: const Text('Ván mới'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _CaroBoardWidget(
              board: board,
              lastMove: lastMove,
              winLine: winLine,
              onTapCell: myTurn && !busy
                  ? (idx) {
                      if (board[idx].isNotEmpty) return;
                      ref
                          .read(gamesControllerProvider.notifier)
                          .playCaroMove(room: room, index: idx);
                    }
                  : null,
            ),
          ],
        );
      },
    );
  }

  Widget _buildLocalCaro() => Column(
    children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _localWinner != null
              ? const Color(0xFFE7F6EC)
              : const Color(0xFFF6F2EF),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _localWinner != null
                    ? 'Người chơi $_localWinner thắng!'
                    : _localDraw
                    ? 'Hòa cờ!'
                    : 'Đang đến lượt: $_localTurn',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(onPressed: _resetLocal, child: const Text('Ván mới')),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _CaroBoardWidget(
        board: _localBoard,
        lastMove: _localLastMove,
        winLine: _localWinLine.toSet(),
        onTapCell: _localWinner == null && !_localDraw ? _playLocal : null,
      ),
    ],
  );
}

class _CaroBoardWidget extends StatelessWidget {
  const _CaroBoardWidget({
    required this.board,
    required this.lastMove,
    required this.winLine,
    required this.onTapCell,
  });

  final List<String> board;
  final int lastMove;
  final Set<int> winLine;
  final ValueChanged<int>? onTapCell;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5E6D3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD5BEAA)),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: CaroEngine.totalCells,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: CaroEngine.boardSize,
          crossAxisSpacing: 1.5,
          mainAxisSpacing: 1.5,
        ),
        itemBuilder: (context, index) {
          final value = board[index];
          final isWin = winLine.contains(index);
          final isLast = lastMove == index;
          return GestureDetector(
            onTap: onTapCell == null ? null : () => onTapCell!(index),
            child: Container(
              decoration: BoxDecoration(
                color: isWin
                    ? const Color(0xFFCDEFD8)
                    : isLast
                    ? const Color(0xFFFFF0C7)
                    : const Color(0xFFFFFAF2),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Center(
                child: Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: value == 'X'
                        ? const Color(0xFFBA4D67)
                        : const Color(0xFF2869CC),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
