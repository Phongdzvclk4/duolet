import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/data/local_store.dart';
import '../data/board_game_engines.dart';
import '../data/games_repository.dart';
import '../models/game_models.dart';

typedef ActiveCoupleContext = ({
  String coupleId,
  String meId,
  String partnerId,
});

final activeCoupleContextProvider = Provider<ActiveCoupleContext?>((ref) {
  final session = ref.watch(localSessionProvider).asData?.value;
  final couple = session?.activeCouple;
  if (session == null || couple == null) return null;
  return (
    coupleId: couple.id,
    meId: session.selectedId,
    partnerId: couple.partnerOf(session.selectedId),
  );
});

final gamesRoomProvider = StreamProvider.family<GameRoom?, String>((
  ref,
  roomId,
) {
  final ctx = ref.watch(activeCoupleContextProvider);
  if (ctx == null) return Stream.value(null);
  return ref
      .read(gamesRepositoryProvider)
      .watchRoom(coupleId: ctx.coupleId, roomId: roomId);
});

final gamesControllerProvider =
    NotifierProvider<GamesController, AsyncValue<void>>(GamesController.new);

class GamesController extends Notifier<AsyncValue<void>> {
  bool _busy = false;

  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> _guard(Future<void> Function(ActiveCoupleContext ctx) op) async {
    if (_busy) return false;
    final ctx = ref.read(activeCoupleContextProvider);
    if (ctx == null) {
      state = AsyncError(
        const LocalFailure(
          'Hãy ghép cặp trước khi chơi chế độ Online 2 người.',
        ),
        StackTrace.current,
      );
      return false;
    }
    _busy = true;
    state = const AsyncLoading();
    try {
      await op(ctx);
      state = const AsyncData(null);
      return true;
    } catch (error, stack) {
      state = AsyncError(error, stack);
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<bool> startCaroRoom() => _guard((ctx) async {
    final room = GameRoom(
      id: GameKind.caro.wire,
      coupleId: ctx.coupleId,
      kind: GameKind.caro,
      status: GameRoomStatus.playing,
      hostId: ctx.meId,
      guestId: ctx.partnerId,
      turnUserId: ctx.meId,
      updatedAt: DateTime.now().toUtc(),
      payload: CaroEngine.emptyPayload(),
    );
    await ref.read(gamesRepositoryProvider).saveRoom(room);
  });

  Future<bool> playCaroMove({required GameRoom room, required int index}) =>
      _guard((ctx) async {
        if (room.status != GameRoomStatus.playing) {
          throw const LocalFailure('Ván đấu đã kết thúc.');
        }
        if (room.turnUserId != ctx.meId) {
          throw const LocalFailure('Chưa đến lượt của bạn.');
        }
        await ref
            .read(gamesRepositoryProvider)
            .mutateRoom(
              coupleId: ctx.coupleId,
              roomId: room.id,
              expectedRevision: room.revision,
              transform: (current) {
                if (current.turnUserId != ctx.meId) {
                  throw const LocalFailure('Chưa đến lượt của bạn.');
                }
                final symbol = current.hostId == ctx.meId ? 'X' : 'O';
                final res = CaroEngine.applyMove(
                  payload: current.payload,
                  index: index,
                  symbol: symbol,
                );
                return current.copyWith(
                  status: res.won || res.draw
                      ? GameRoomStatus.finished
                      : GameRoomStatus.playing,
                  winnerId: res.won ? ctx.meId : null,
                  turnUserId: res.won || res.draw ? ctx.meId : ctx.partnerId,
                  payload: res.payload,
                );
              },
            );
      });

  Future<bool> startBattleshipRoom({GameRoom? previous}) => _guard((ctx) async {
    if (previous != null && previous.coupleId != ctx.coupleId) {
      throw const LocalFailure('Kết nối đã thay đổi. Hãy mở lại phòng chơi.');
    }
    final host = previous?.hostId ?? ctx.meId;
    final guest = previous?.guestId ?? ctx.partnerId;
    final room = GameRoom(
      id: GameKind.battleship.wire,
      coupleId: ctx.coupleId,
      kind: GameKind.battleship,
      status: GameRoomStatus.setup,
      hostId: host,
      guestId: guest,
      turnUserId: host,
      updatedAt: DateTime.now().toUtc(),
      payload: BattleshipEngine.emptyPayload(hostId: host, guestId: guest),
    );
    await ref.read(gamesRepositoryProvider).saveRoom(room);
  });

  Future<bool> submitBattleshipFleet({
    required GameRoom room,
    required List<int> ships,
  }) => _guard((ctx) async {
    await ref
        .read(gamesRepositoryProvider)
        .mutateRoom(
          coupleId: ctx.coupleId,
          roomId: room.id,
          expectedRevision: room.revision,
          transform: (current) {
            if (current.status != GameRoomStatus.setup ||
                current.turnUserId != ctx.meId) {
              throw const LocalFailure('Chưa đến lượt giấu tàu của bạn.');
            }
            if (!BattleshipEngine.validFleet(ships)) {
              throw const LocalFailure(
                'Cần đủ 5 tàu: 2, 3, 3, 4, 5 ô, không chồng nhau.',
              );
            }
            final nextShips = Map<String, dynamic>.from(
              (current.payload['ships'] as Map?) ?? const {},
            );
            nextShips[ctx.meId] = ships;

            final nextReady = Map<String, dynamic>.from(
              (current.payload['ready'] as Map?) ?? const {},
            );
            nextReady[ctx.meId] = true;

            final hostReady = nextReady[current.hostId] == true;
            final guestReady = nextReady[current.guestId] == true;

            return current.copyWith(
              status: hostReady && guestReady
                  ? GameRoomStatus.playing
                  : GameRoomStatus.setup,
              turnUserId: hostReady && guestReady
                  ? current.hostId
                  : current.guestId,
              payload: {
                ...current.payload,
                'ships': nextShips,
                'ready': nextReady,
              },
            );
          },
        );
  });

  Future<bool> fireBattleshipShot({
    required GameRoom room,
    required int index,
    required BattleshipAmmo ammo,
  }) => _guard((ctx) async {
    if (room.status != GameRoomStatus.playing) {
      throw const LocalFailure('Trận Phá tàu chưa bắt đầu hoặc đã kết thúc.');
    }
    if (room.turnUserId != ctx.meId) {
      throw const LocalFailure('Chưa đến lượt bắn của bạn.');
    }
    await ref
        .read(gamesRepositoryProvider)
        .mutateRoom(
          coupleId: ctx.coupleId,
          roomId: room.id,
          expectedRevision: room.revision,
          transform: (current) {
            if (current.status != GameRoomStatus.playing ||
                current.turnUserId != ctx.meId) {
              throw const LocalFailure('Chưa đến lượt bắn của bạn.');
            }
            final res = BattleshipEngine.applyShot(
              payload: current.payload,
              shooterId: ctx.meId,
              targetId: ctx.partnerId,
              index: index,
              ammo: ammo,
            );
            return current.copyWith(
              status: res.won
                  ? GameRoomStatus.finished
                  : GameRoomStatus.playing,
              winnerId: res.won ? ctx.meId : null,
              turnUserId: res.won || res.hitCount > 0
                  ? ctx.meId
                  : ctx.partnerId,
              payload: res.payload,
            );
          },
        );
  });

  Future<bool> syncLightGameState({
    required GameKind kind,
    required Map<String, dynamic> payload,
  }) => _guard((ctx) async {
    final room = GameRoom(
      id: kind.wire,
      coupleId: ctx.coupleId,
      kind: kind,
      status: GameRoomStatus.playing,
      hostId: ctx.meId,
      guestId: ctx.partnerId,
      turnUserId: ctx.partnerId,
      updatedAt: DateTime.now().toUtc(),
      payload: payload,
    );
    await ref.read(gamesRepositoryProvider).saveRoom(room);
  });
}
