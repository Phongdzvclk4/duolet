import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../application/games_controller.dart';
import '../data/board_game_engines.dart';
import '../models/game_models.dart';
import 'battleship_board.dart';

enum _Mode { offline, online, bot }

class BattleshipScreen extends ConsumerStatefulWidget {
  const BattleshipScreen({super.key});
  @override
  ConsumerState<BattleshipScreen> createState() => _BattleshipScreenState();
}

class _BattleshipScreenState extends ConsumerState<BattleshipScreen> {
  _Mode _mode = _Mode.offline;
  final _fleets = <List<int>>[[], []];
  final _shots = <Set<int>>[{}, {}];
  int _setupPlayer = 0, _turn = 0, _round = 0;
  int? _winner;
  bool _playing = false, _covered = true;
  String _lastShot = '';

  void _reset() => setState(() {
    _round++;
    _fleets[0] = [];
    _fleets[1] = [];
    _shots[0].clear();
    _shots[1].clear();
    _setupPlayer = 0;
    _turn = 0;
    _winner = null;
    _playing = false;
    _covered = true;
    _lastShot = '';
  });

  void _ready(List<int> fleet) {
    if (!BattleshipEngine.validFleet(fleet)) return;
    setState(() {
      _fleets[_setupPlayer] = List.of(fleet);
      if (_mode == _Mode.bot) {
        _fleets[1] = BattleshipEngine.randomFleet(Random());
        _playing = true;
        _turn = 0;
      } else if (_setupPlayer == 0) {
        _setupPlayer = 1;
        _covered = true;
      } else {
        _playing = true;
        _turn = 0;
        _covered = true;
      }
    });
  }

  void _fire(int index) {
    if (!_playing ||
        _covered ||
        _winner != null ||
        _shots[_turn].contains(index)) {
      return;
    }
    setState(() {
      final shooter = _turn, target = 1 - shooter;
      _shots[shooter].add(index);
      _lastShot =
          'Người ${shooter + 1} bắn ${String.fromCharCode(65 + index ~/ 8)}${index % 8 + 1}: '
          '${_fleets[target].contains(index) ? 'trúng tàu!' : 'trượt.'}';
      if (_fleets[target].every(_shots[shooter].contains)) {
        _winner = shooter;
        return;
      }
      if (_mode == _Mode.bot) {
        final remaining = List.generate(
          64,
          (i) => i,
        ).where((i) => !_shots[1].contains(i)).toList();
        final shot = remaining[Random().nextInt(remaining.length)];
        _shots[1].add(shot);
        _lastShot +=
            '\nBot bắn ${String.fromCharCode(65 + shot ~/ 8)}${shot % 8 + 1}: ${_fleets[0].contains(shot) ? 'trúng tàu!' : 'trượt.'}';
        if (_fleets[0].every(_shots[1].contains)) _winner = 1;
      } else {
        _turn = target;
        _covered = true;
      }
    });
  }

  Widget _handoff(int player, {required bool placing}) => Container(
    key: const ValueKey('fleet-handoff'),
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(
      color: const Color(0xFF173D59),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        const Icon(Icons.phonelink_lock, size: 64, color: Color(0xFFBBDDEC)),
        const SizedBox(height: 18),
        Text(
          'Chuyển máy cho Người ${player + 1}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          placing
              ? 'Người còn lại quay đi để giữ bí mật vị trí tàu.'
              : 'Bàn đã được che. Mỗi lượt chỉ bắn một ô, trúng cũng đổi lượt.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFC1D8E8)),
        ),
        if (!placing && _lastShot.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _lastShot,
              style: const TextStyle(color: Color(0xFFFFD684)),
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(
          key: const ValueKey('reveal-player'),
          onPressed: () => setState(() => _covered = false),
          child: Text(
            placing
                ? 'Tôi là Người ${player + 1} · Giấu tàu'
                : 'Tôi là Người ${player + 1} · Bắt đầu lượt',
          ),
        ),
      ],
    ),
  );

  Widget _local() {
    if (_covered) {
      return _handoff(_playing ? _turn : _setupPlayer, placing: !_playing);
    }
    if (!_playing) {
      return FleetEditor(
        key: ValueKey('local-fleet-$_round-$_setupPlayer'),
        title: _mode == _Mode.bot
            ? 'Giấu hạm đội của bạn'
            : 'Người ${_setupPlayer + 1} · Giấu hạm đội',
        onReady: _ready,
      );
    }
    final finished = _winner != null;
    final viewer = finished ? _winner! : _turn;
    final enemy = 1 - viewer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headline(
          finished
              ? (_mode == _Mode.bot
                    ? (_winner == 0 ? 'Bạn đã thắng!' : 'Bot đã thắng!')
                    : 'Người ${_winner! + 1} đã thắng!')
              : _mode == _Mode.bot
              ? 'Lượt bắn của bạn'
              : 'Lượt bắn · Người ${_turn + 1}',
        ),
        if (finished)
          const Text(
            'Toàn bộ 5 tàu đối phương đã bị đánh chìm. Hai hạm đội được mở để xem lại.',
          ),
        if (_lastShot.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(_lastShot),
          ),
        _sea(
          'Biển đối phương · Đã trúng ${_shots[viewer].where(_fleets[enemy].contains).length}/17 ô',
          ships: _fleets[enemy],
          shots: _shots[viewer],
          reveal: finished,
          onTap: finished ? null : _fire,
        ),
        const SizedBox(height: 18),
        _sea(
          finished
              ? 'Hạm đội Người ${viewer + 1}'
              : 'Hạm đội của bạn · ${_remaining(_fleets[viewer], _shots[enemy])}/5 tàu còn lại',
          ships: _fleets[viewer],
          shots: _shots[enemy],
          reveal: true,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _confirmReset,
          icon: const Icon(Icons.refresh),
          label: const Text('Chơi lại'),
        ),
      ],
    );
  }

  Future<void> _confirmReset() async {
    if (_winner != null) {
      _reset();
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bắt đầu ván mới?'),
        content: const Text(
          'Vị trí tàu và các lượt bắn trong ván này sẽ được đặt lại.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Tiếp tục chơi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ván mới'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) _reset();
  }

  int _remaining(List<int> ships, Set<int> shots) =>
      BattleshipEngine.splitFleet(ships)
          .where((s) => !s.every(shots.contains))
          .length;
  Widget _headline(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: Color(0xFF214E6B),
      ),
    ),
  );
  Widget _sea(
    String title, {
    required List<int> ships,
    required Set<int> shots,
    required bool reveal,
    ValueChanged<int>? onTap,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      BattleshipBoard(
        ships: BattleshipEngine.splitFleet(ships),
        shots: shots,
        reveal: reveal,
        onTap: onTap == null
            ? null
            : (index) {
                if (shots.contains(index)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Ô này đã bắn rồi. Hãy chọn ô khác.'),
                    ),
                  );
                } else {
                  onTap(index);
                }
              },
      ),
    ],
  );

  Widget _online() {
    final session = ref.watch(localSessionProvider).asData?.value;
    if (session == null) {
      return const StatusView(
        title: 'Phiên chơi chưa sẵn sàng',
        message: 'Kiểm tra kết nối để chơi Online, hoặc chọn Offline.',
      );
    }
    final ctx = ref.watch(activeCoupleContextProvider);
    if (ctx == null) {
      return const StatusView(
        title: 'Chưa ghép đôi',
        message: 'Chọn Offline để chơi hai người trên máy này, hoặc ghép đôi trước khi chơi Online.',
      );
    }
    final room = ref.watch(gamesRoomProvider(GameKind.battleship.wire));
    final busy = ref.watch(gamesControllerProvider).isLoading;
    Future<void> start() async {
      await ref
          .read(gamesControllerProvider.notifier)
          .startBattleshipRoom(previous: room.asData?.value);
    }

    return room.when(
      loading: () => const StatusView(loading: true),
      error: (_, _) => StatusView(
        title: 'Không thể tải ván đấu',
        onRetry: () =>
            ref.invalidate(gamesRoomProvider(GameKind.battleship.wire)),
      ),
      data: (r) {
        if (r == null || r.payload['fleetVersion'] != 2) {
          return Column(
            children: [
              const Text(
                'Mỗi người có 5 tàu (2, 3, 3, 4, 5 ô). Người tạo phòng giấu trước, người thứ hai giấu sau.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : start,
                child: const Text('Tạo ván 5 tàu'),
              ),
            ],
          );
        }
        List<int> cells(String field, String uid) =>
            (((r.payload[field] as Map?)?[uid] as List?) ?? [])
                .cast<num>()
                .map((n) => n.toInt())
                .toList();
        final ready = (r.payload['ready'] as Map?) ?? {};
        final mine = cells('ships', ctx.meId),
            theirs = cells('ships', ctx.partnerId);
        if (r.status == GameRoomStatus.setup) {
          if (ready[ctx.meId] == true || r.turnUserId != ctx.meId) {
            return Column(
              children: [
                const Icon(Icons.lock_outline, size: 52),
                const SizedBox(height: 14),
                Text(
                  'Đang chờ ${session.nameOf(ctx.partnerId)} giấu tàu. Vị trí của đối phương được che.',
                ),
              ],
            );
          }
          return FleetEditor(
            key: ValueKey('online-${r.payload['roundId']}-${ctx.meId}'),
            busy: busy,
            title: 'Lượt giấu tàu của bạn',
            onReady: (fleet) => ref
                .read(gamesControllerProvider.notifier)
                .submitBattleshipFleet(room: r, ships: fleet),
          );
        }
        final finished = r.status == GameRoomStatus.finished;
        final myTurn = r.turnUserId == ctx.meId && !finished;
        final myShots = cells('shots', ctx.meId).toSet(),
            enemyShots = cells('shots', ctx.partnerId).toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _headline(
              finished
                  ? (r.winnerId == ctx.meId
                        ? 'Bạn đã thắng!'
                        : '${session.nameOf(ctx.partnerId)} đã thắng!')
                  : myTurn
                  ? 'Lượt bắn của bạn'
                  : 'Đang chờ đối phương bắn',
            ),
            const Text('Bắn từng ô. Sau mỗi phát bắn sẽ đổi lượt.'),
            const SizedBox(height: 12),
            _sea(
              'Biển đối phương · Đã trúng ${myShots.where(theirs.contains).length}/17 ô',
              ships: theirs,
              shots: myShots,
              reveal: finished,
              onTap: myTurn && !busy
                  ? (i) => ref
                        .read(gamesControllerProvider.notifier)
                        .fireBattleshipShot(
                          room: r,
                          index: i,
                          ammo: BattleshipAmmo.normal,
                        )
                  : null,
            ),
            const SizedBox(height: 18),
            _sea(
              'Hạm đội của bạn',
              ships: mine,
              shots: enemyShots,
              reveal: true,
            ),
            if (finished)
              FilledButton(
                onPressed: busy ? null : start,
                child: const Text('Ván mới'),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gamesControllerProvider, (_, next) {
      if (next.hasError) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(backendError(next.error!))));
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Phá tàu')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(
                value: _Mode.offline,
                label: Text('Offline'),
                icon: Icon(Icons.people_alt_outlined),
              ),
              ButtonSegment(
                value: _Mode.online,
                label: Text('Online'),
                icon: Icon(Icons.wifi),
              ),
              ButtonSegment(
                value: _Mode.bot,
                label: Text('Bot'),
                icon: Icon(Icons.smart_toy_outlined),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) {
              setState(() => _mode = s.first);
              _reset();
            },
          ),
          const SizedBox(height: 12),
          Text(
            _mode == _Mode.offline
                ? '2 người · 1 máy · Không cần mạng'
                : _mode == _Mode.bot
                ? 'Luyện tập với Bot'
                : '2 người đã ghép đôi · Chơi trên hai máy',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF638397)),
          ),
          const SizedBox(height: 20),
          _mode == _Mode.online ? _online() : _local(),
        ],
      ),
    );
  }
}
