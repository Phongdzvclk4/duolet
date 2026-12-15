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
import 'battleship_art.dart';
import 'battleship_arena.dart';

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
      final hit = _fleets[target].contains(index);
      if (hit) {
        _lastShot += ' Bắn trúng, được bắn tiếp!';
        return;
      }
      if (_mode == _Mode.bot) {
        while (true) {
          final remaining = List.generate(
            64,
            (i) => i,
          ).where((i) => !_shots[1].contains(i)).toList();
          if (remaining.isEmpty) break;
          final shot = remaining[Random().nextInt(remaining.length)];
          _shots[1].add(shot);
          final botHit = _fleets[0].contains(shot);
          _lastShot =
              'Bot bắn ${String.fromCharCode(65 + shot ~/ 8)}${shot % 8 + 1}: ${botHit ? 'trúng tàu, bắn tiếp!' : 'trượt. Đến lượt bạn.'}';
          if (_fleets[0].every(_shots[1].contains)) {
            _winner = 1;
            break;
          }
          if (!botHit) break;
        }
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
      color: battleSlate,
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
          placing ? 'Người còn lại quay đi để giữ bí mật vị trí tàu.' : 'Bàn đã được che. Bắn trúng được bắn tiếp; chỉ bắn trượt mới đổi lượt.',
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
        coral: _setupPlayer == 0,
        onReady: _ready,
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _confirmReset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thoát ván đấu?'),
        content: const Text(
          'Ván đang chơi trên máy này sẽ kết thúc nếu bạn thoát.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Tiếp tục chơi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Thoát'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        _reset();
      }
    }
  }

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
                style: TextStyle(color: Colors.white),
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
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            );
          }
          return FleetEditor(
            coral: ctx.meId == r.hostId,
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
        final meHost = ctx.meId == r.hostId;
        final hostFleet = meHost ? mine : theirs,
            guestFleet = meHost ? theirs : mine;
        return SizedBox(
          height: MediaQuery.sizeOf(context).height * .85,
          child: BattleshipArena(
            fleets: [hostFleet, guestFleet],
            shots: meHost ? [myShots, enemyShots] : [enemyShots, myShots],
            turn: r.turnUserId == r.hostId ? 0 : 1,
            winner: finished ? (r.winnerId == r.hostId ? 0 : 1) : null,
            canFire: myTurn && !busy,
            names: meHost
                ? ['Bạn', session.nameOf(ctx.partnerId)]
                : [session.nameOf(ctx.partnerId), 'Bạn'],
            message: busy
                ? 'Đang gửi phát bắn…'
                : myTurn
                ? 'Chọn một ô trên biển đối phương.'
                : 'Đang chờ đối phương bắn.',
            onFire: (i) => ref
                .read(gamesControllerProvider.notifier)
                .fireBattleshipShot(
                  room: r,
                  index: i,
                  ammo: BattleshipAmmo.normal,
                ),
            onExit: () => Navigator.of(context).maybePop(),
            onRestart: start,
          ),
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
    if (_mode != _Mode.online && _playing && !_covered) {
      return Scaffold(
        backgroundColor: battleSlate,
        body: SafeArea(
          child: BattleshipArena(
            fleets: _fleets,
            shots: _shots,
            turn: _turn,
            winner: _winner,
            message: _lastShot,
            bot: _mode == _Mode.bot,
            onFire: (index) {
              if (_shots[_turn].contains(index)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Ô này đã bắn rồi. Hãy chọn ô khác.'),
                  ),
                );
              } else {
                _fire(index);
              }
            },
            onExit: _confirmReset,
            onRestart: _reset,
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: battleSlate,
      appBar: AppBar(
        title: const Text('Phá tàu'),
        backgroundColor: battleSlate,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SegmentedButton<_Mode>(
            style: ButtonStyle(
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? battleSlate
                    : Colors.white,
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? const Color(0xFFDAEAF4)
                    : Colors.transparent,
              ),
            ),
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
            style: const TextStyle(color: Color(0xFFBFC8DB)),
          ),
          const SizedBox(height: 20),
          _mode == _Mode.online ? _online() : _local(),
        ],
      ),
    );
  }
}
