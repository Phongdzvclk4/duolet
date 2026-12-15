import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/presentation/local_scaffold.dart';
import '../application/games_controller.dart';
import '../data/board_game_engines.dart';
import '../models/game_models.dart';

enum _BattleshipMode { online, soloBot }

class BattleshipScreen extends ConsumerStatefulWidget {
  const BattleshipScreen({super.key});

  @override
  ConsumerState<BattleshipScreen> createState() => _BattleshipScreenState();
}

class _BattleshipScreenState extends ConsumerState<BattleshipScreen> {
  final _random = Random();
  _BattleshipMode _mode = _BattleshipMode.online;
  bool _modeInitialized = false;

  // Ship placement state (shared across online setup and solo bot setup).
  bool _horizontal = true;
  int _placingIndex = 0;
  final List<int> _myPlacedCells = [];
  BattleshipAmmo _selectedAmmo = BattleshipAmmo.normal;

  // Solo bot state.
  bool _botPlaying = false;
  bool _botFinished = false;
  bool _botUserWon = false;
  List<int> _botShips = [];
  final Set<int> _userShots = {};
  final Set<int> _botShots = {};
  int _botAreaAmmo = 1;
  int _botDoubleAmmo = 2;

  void _resetPlacement() {
    setState(() {
      _placingIndex = 0;
      _myPlacedCells.clear();
    });
  }

  void _randomizePlacement() {
    setState(() {
      _myPlacedCells
        ..clear()
        ..addAll(BattleshipEngine.randomFleet(_random));
      _placingIndex = BattleshipEngine.shipSizes.length;
    });
  }

  void _tapPlacementCell(int index) {
    if (_placingIndex >= BattleshipEngine.shipSizes.length) return;
    final size = BattleshipEngine.shipSizes[_placingIndex];
    final occupied = _myPlacedCells.toSet();
    if (!BattleshipEngine.canPlaceShip(
      occupied: occupied,
      startIndex: index,
      length: size,
      horizontal: _horizontal,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Không thể đặt tàu $size ô tại vị trí này. Thử xoay hoặc chọn ô khác.',
          ),
        ),
      );
      return;
    }
    final cells = BattleshipEngine.shipCells(
      startIndex: index,
      length: size,
      horizontal: _horizontal,
    )!;
    setState(() {
      _myPlacedCells.addAll(cells);
      _placingIndex++;
    });
  }

  void _startSoloBotMatch() {
    if (_myPlacedCells.length < 12) return;
    setState(() {
      _botShips = BattleshipEngine.randomFleet(_random);
      _userShots.clear();
      _botShots.clear();
      _botAreaAmmo = 1;
      _botDoubleAmmo = 2;
      _selectedAmmo = BattleshipAmmo.normal;
      _botPlaying = true;
      _botFinished = false;
      _botUserWon = false;
    });
  }

  void _fireSoloBot(int index) {
    if (!_botPlaying || _botFinished) return;
    if (_selectedAmmo == BattleshipAmmo.area3x3 && _botAreaAmmo <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã hết Đạn nổ 3×3.')));
      return;
    }
    if (_selectedAmmo == BattleshipAmmo.doubleShot && _botDoubleAmmo <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã hết Đạn đôi.')));
      return;
    }
    final targets = BattleshipEngine.targetCellsForAmmo(
      index: index,
      ammo: _selectedAmmo,
    );
    var added = false;
    for (final c in targets) {
      if (_userShots.add(c)) added = true;
    }
    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn đã bắn toàn bộ ô này rồi.')),
      );
      return;
    }

    if (_selectedAmmo == BattleshipAmmo.area3x3) _botAreaAmmo--;
    if (_selectedAmmo == BattleshipAmmo.doubleShot) _botDoubleAmmo--;
    if (_selectedAmmo != BattleshipAmmo.normal) {
      _selectedAmmo = BattleshipAmmo.normal;
    }

    if (_botShips.every(_userShots.contains)) {
      setState(() {
        _botFinished = true;
        _botUserWon = true;
      });
      return;
    }

    // Bot counter-shot on an unshot cell.
    final candidates = List<int>.generate(
      BattleshipEngine.totalCells,
      (i) => i,
    ).where((c) => !_botShots.contains(c)).toList();
    if (candidates.isNotEmpty) {
      _botShots.add(candidates[_random.nextInt(candidates.length)]);
    }

    final myWon = _myPlacedCells.every(_botShots.contains);
    setState(() {
      if (myWon) {
        _botFinished = true;
        _botUserWon = false;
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
      title: 'Phá tàu',
      builder: (context, ref, session) {
        final hasPartner = session.activeCouple != null;
        if (!_modeInitialized) {
          _modeInitialized = true;
          _mode = hasPartner ? _BattleshipMode.online : _BattleshipMode.soloBot;
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            SegmentedButton<_BattleshipMode>(
              segments: [
                ButtonSegment(
                  value: _BattleshipMode.online,
                  enabled: hasPartner,
                  icon: const Icon(Icons.wifi_tethering),
                  label: const Text('Online 2 người'),
                ),
                const ButtonSegment(
                  value: _BattleshipMode.soloBot,
                  icon: Icon(Icons.smart_toy_outlined),
                  label: Text('Đấu nhanh (Bot)'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            if (!hasPartner)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Ghép đôi để chơi Phá tàu Online 2 người realtime qua Firestore.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF716468)),
                ),
              ),
            const SizedBox(height: 14),
            if (_mode == _BattleshipMode.online)
              _buildOnlineBody(ref, session)
            else
              _buildSoloBody(),
          ],
        );
      },
    );
  }

  Widget _buildOnlineBody(WidgetRef ref, dynamic session) {
    final coupleCtx = ref.watch(activeCoupleContextProvider);
    if (coupleCtx == null) {
      return const StatusView(
        title: 'Chưa ghép cặp',
        message: 'Hãy ghép cặp ở Hồ sơ để tạo phòng Phá tàu Online 2 người.',
      );
    }
    final roomAsync = ref.watch(gamesRoomProvider(GameKind.battleship.wire));
    final busy = ref.watch(gamesControllerProvider).isLoading;

    return roomAsync.when(
      loading: () => const StatusView(loading: true),
      error: (err, _) => StatusView(
        title: 'Không thể tải phòng Phá tàu',
        message: '$err',
        onRetry: () =>
            ref.invalidate(gamesRoomProvider(GameKind.battleship.wire)),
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
                    Icons.directions_boat_outlined,
                    size: 48,
                    color: Color(0xFF2B679B),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Chưa có trận Phá tàu nào',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tạo phòng mới để bạn và người ấy cùng đặt hạm đội 4 tàu và bắn theo lượt realtime.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () {
                            _resetPlacement();
                            ref
                                .read(gamesControllerProvider.notifier)
                                .startBattleshipRoom();
                          },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Tạo phòng Phá tàu'),
                  ),
                ],
              ),
            ),
          );
        }

        final shipsMap = (room.payload['ships'] as Map?) ?? const {};
        final readyMap = (room.payload['ready'] as Map?) ?? const {};
        final shotsMap = (room.payload['shots'] as Map?) ?? const {};
        final ammoMap = (room.payload['ammo'] as Map?) ?? const {};

        final myReady = readyMap[coupleCtx.meId] == true;
        final partnerReady = readyMap[coupleCtx.partnerId] == true;
        final partnerName = session.nameOf(coupleCtx.partnerId) as String;

        if (room.status == GameRoomStatus.setup) {
          if (myReady && !partnerReady) {
            final mySavedShips =
                ((shipsMap[coupleCtx.meId] as List?) ?? const [])
                    .cast<num>()
                    .map((e) => e.toInt())
                    .toSet();
            return Column(
              children: [
                Card(
                  elevation: 0,
                  color: const Color(0xFFE9F3FF),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          'Bạn đã đặt tàu xong! Đang chờ $partnerName đặt tàu…',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _FleetGrid(
                  title: 'Tàu của bạn',
                  ships: mySavedShips,
                  shots: const {},
                  revealShips: true,
                ),
              ],
            );
          }

          return _buildPlacementSection(
            onReady: busy || _myPlacedCells.length < 12
                ? null
                : () => ref
                      .read(gamesControllerProvider.notifier)
                      .submitBattleshipFleet(
                        room: room,
                        ships: List<int>.of(_myPlacedCells),
                      ),
          );
        }

        final myShips = ((shipsMap[coupleCtx.meId] as List?) ?? const [])
            .cast<num>()
            .map((e) => e.toInt())
            .toSet();
        final enemyShips =
            ((shipsMap[coupleCtx.partnerId] as List?) ?? const [])
                .cast<num>()
                .map((e) => e.toInt())
                .toSet();
        final myShots = ((shotsMap[coupleCtx.meId] as List?) ?? const [])
            .cast<num>()
            .map((e) => e.toInt())
            .toSet();
        final enemyShots =
            ((shotsMap[coupleCtx.partnerId] as List?) ?? const [])
                .cast<num>()
                .map((e) => e.toInt())
                .toSet();
        final myAmmo = Map<String, int>.from(
          ((ammoMap[coupleCtx.meId] as Map?) ?? const {}).map(
            (k, v) => MapEntry(k.toString(), (v as num).toInt()),
          ),
        );
        final myTurn =
            room.status == GameRoomStatus.playing &&
            room.turnUserId == coupleCtx.meId;
        final finished = room.status == GameRoomStatus.finished;
        final iWon = room.winnerId == coupleCtx.meId;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TurnBanner(
              finished: finished,
              iWon: iWon,
              myTurn: myTurn,
              partnerName: partnerName,
              onRestart: busy
                  ? null
                  : () {
                      _resetPlacement();
                      ref
                          .read(gamesControllerProvider.notifier)
                          .startBattleshipRoom();
                    },
            ),
            const SizedBox(height: 12),
            _AmmoSelector(
              selected: _selectedAmmo,
              areaRemaining: myAmmo[BattleshipAmmo.area3x3.wire] ?? 0,
              doubleRemaining: myAmmo[BattleshipAmmo.doubleShot.wire] ?? 0,
              enabled: myTurn && !busy,
              onChanged: (ammo) => setState(() => _selectedAmmo = ammo),
            ),
            const SizedBox(height: 12),
            _FleetGrid(
              title: 'Tấn công đối thủ ($partnerName)',
              ships: enemyShips,
              shots: myShots,
              revealShips: finished,
              onTapCell: myTurn && !busy
                  ? (index) async {
                      final ok = await ref
                          .read(gamesControllerProvider.notifier)
                          .fireBattleshipShot(
                            room: room,
                            index: index,
                            ammo: _selectedAmmo,
                          );
                      if (ok &&
                          mounted &&
                          _selectedAmmo != BattleshipAmmo.normal) {
                        setState(() => _selectedAmmo = BattleshipAmmo.normal);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 14),
            _FleetGrid(
              title: 'Tàu của bạn',
              ships: myShips,
              shots: enemyShots,
              revealShips: true,
            ),
          ],
        );
      },
    );
  }

  Widget _buildSoloBody() {
    if (!_botPlaying) {
      return _buildPlacementSection(
        onReady: _myPlacedCells.length < 12 ? null : _startSoloBotMatch,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TurnBanner(
          finished: _botFinished,
          iWon: _botUserWon,
          myTurn: !_botFinished,
          partnerName: 'Bot',
          onRestart: () {
            _resetPlacement();
            setState(() => _botPlaying = false);
          },
        ),
        const SizedBox(height: 12),
        _AmmoSelector(
          selected: _selectedAmmo,
          areaRemaining: _botAreaAmmo,
          doubleRemaining: _botDoubleAmmo,
          enabled: !_botFinished,
          onChanged: (ammo) => setState(() => _selectedAmmo = ammo),
        ),
        const SizedBox(height: 12),
        _FleetGrid(
          title: 'Tấn công đối thủ (Bot)',
          ships: _botShips.toSet(),
          shots: _userShots,
          revealShips: _botFinished,
          onTapCell: _botFinished ? null : _fireSoloBot,
        ),
        const SizedBox(height: 14),
        _FleetGrid(
          title: 'Tàu của bạn',
          ships: _myPlacedCells.toSet(),
          shots: _botShots,
          revealShips: true,
        ),
      ],
    );
  }

  Widget _buildPlacementSection({required VoidCallback? onReady}) {
    final remaining = _placingIndex < BattleshipEngine.shipSizes.length
        ? BattleshipEngine.shipSizes[_placingIndex]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: 0,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  remaining == null
                      ? 'Đã đặt đủ 4 tàu! Bấm "Sẵn sàng" để bắt đầu.'
                      : 'Đang đặt tàu dài $remaining ô (${_placingIndex + 1}/4)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _horizontal = !_horizontal),
                      icon: Icon(
                        _horizontal ? Icons.swap_horiz : Icons.swap_vert,
                      ),
                      label: Text(_horizontal ? 'Hướng: Ngang' : 'Hướng: Dọc'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _randomizePlacement,
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Xếp ngẫu nhiên'),
                    ),
                    TextButton(
                      onPressed: _resetPlacement,
                      child: const Text('Đặt lại'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _FleetGrid(
          title: 'Tàu của bạn (chạm để đặt)',
          ships: _myPlacedCells.toSet(),
          shots: const {},
          revealShips: true,
          onTapCell: _tapPlacementCell,
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onReady,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Sẵn sàng chiến đấu'),
        ),
      ],
    );
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({
    required this.finished,
    required this.iWon,
    required this.myTurn,
    required this.partnerName,
    required this.onRestart,
  });

  final bool finished;
  final bool iWon;
  final bool myTurn;
  final String partnerName;
  final VoidCallback? onRestart;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: finished
          ? (iWon ? const Color(0xFFE7F6EC) : const Color(0xFFFFEEF1))
          : (myTurn ? const Color(0xFFE8F1FF) : const Color(0xFFF6F2EF)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(
          finished
              ? (iWon ? Icons.emoji_events_outlined : Icons.anchor)
              : (myTurn ? Icons.gps_fixed : Icons.hourglass_top),
          color: finished
              ? (iWon ? const Color(0xFF1F7A3E) : const Color(0xFFBA4D67))
              : const Color(0xFF2B679B),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            finished
                ? (iWon
                      ? 'Chiến thắng! Bạn đã bắn chìm toàn bộ tàu của $partnerName!'
                      : 'Thua mất rồi! $partnerName đã đánh chìm hạm đội của bạn.')
                : (myTurn
                      ? 'Đến lượt bạn: chọn ô trên lưới "Tấn công đối thủ" để bắn!'
                      : 'Đang chờ $partnerName bắn…'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        if (finished || onRestart != null)
          TextButton(onPressed: onRestart, child: const Text('Ván mới')),
      ],
    ),
  );
}

class _AmmoSelector extends StatelessWidget {
  const _AmmoSelector({
    required this.selected,
    required this.areaRemaining,
    required this.doubleRemaining,
    required this.enabled,
    required this.onChanged,
  });

  final BattleshipAmmo selected;
  final int areaRemaining;
  final int doubleRemaining;
  final bool enabled;
  final ValueChanged<BattleshipAmmo> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoiceChip(
        selected: selected == BattleshipAmmo.normal,
        label: const Text('Đạn thường'),
        onSelected: enabled ? (_) => onChanged(BattleshipAmmo.normal) : null,
      ),
      ChoiceChip(
        selected: selected == BattleshipAmmo.area3x3,
        label: Text('Đạn nổ 3×3 ($areaRemaining)'),
        onSelected: enabled && areaRemaining > 0
            ? (_) => onChanged(BattleshipAmmo.area3x3)
            : null,
      ),
      ChoiceChip(
        selected: selected == BattleshipAmmo.doubleShot,
        label: Text('Đạn đôi ($doubleRemaining)'),
        onSelected: enabled && doubleRemaining > 0
            ? (_) => onChanged(BattleshipAmmo.doubleShot)
            : null,
      ),
    ],
  );
}

class _FleetGrid extends StatelessWidget {
  const _FleetGrid({
    required this.title,
    required this.ships,
    required this.shots,
    required this.revealShips,
    this.onTapCell,
  });

  final String title;
  final Set<int> ships;
  final Set<int> shots;
  final bool revealShips;
  final ValueChanged<int>? onTapCell;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),
          AspectRatio(
            aspectRatio: 1,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: BattleshipEngine.totalCells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: BattleshipEngine.gridSize,
                crossAxisSpacing: 3,
                mainAxisSpacing: 3,
              ),
              itemBuilder: (context, index) {
                final hasShip = ships.contains(index);
                final wasShot = shots.contains(index);
                final isHit = hasShip && wasShot;
                final isMiss = !hasShip && wasShot;

                Color bg = const Color(0xFFEAF2FA);
                Widget? mark;
                if (isHit) {
                  bg = const Color(0xFFFFD8D6);
                  mark = const Icon(
                    Icons.local_fire_department,
                    size: 16,
                    color: Color(0xFFD32F2F),
                  );
                } else if (isMiss) {
                  bg = const Color(0xFFD9E6F2);
                  mark = const Icon(
                    Icons.close,
                    size: 14,
                    color: Color(0xFF5D768E),
                  );
                } else if (revealShips && hasShip) {
                  bg = const Color(0xFF2B679B);
                }

                return InkWell(
                  onTap: onTapCell == null ? null : () => onTapCell!(index),
                  child: Container(
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: const Color(0xFFC8D7E6)),
                    ),
                    child: Center(child: mark),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
