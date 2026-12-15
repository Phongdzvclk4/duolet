import 'package:cloud_firestore/cloud_firestore.dart';

enum GameKind {
  battleship('battleship'),
  caro('caro'),
  foodPicker('food_picker'),
  truthOrDare('truth_or_dare'),
  coupleSync('couple_sync');

  const GameKind(this.wire);
  final String wire;

  static GameKind fromWire(String? value) => GameKind.values.firstWhere(
    (k) => k.wire == value,
    orElse: () => GameKind.caro,
  );
}

enum GameRoomStatus {
  setup('setup'),
  playing('playing'),
  finished('finished');

  const GameRoomStatus(this.wire);
  final String wire;

  static GameRoomStatus fromWire(String? value) => GameRoomStatus.values
      .firstWhere((s) => s.wire == value, orElse: () => GameRoomStatus.setup);
}

class GameRoom {
  const GameRoom({
    required this.id,
    required this.coupleId,
    required this.kind,
    required this.status,
    required this.hostId,
    required this.guestId,
    required this.turnUserId,
    this.winnerId,
    this.revision = 1,
    required this.updatedAt,
    this.payload = const <String, dynamic>{},
  });

  final String id;
  final String coupleId;
  final GameKind kind;
  final GameRoomStatus status;
  final String hostId;
  final String guestId;
  final String turnUserId;
  final String? winnerId;
  final int revision;
  final DateTime updatedAt;
  final Map<String, dynamic> payload;

  GameRoom copyWith({
    GameRoomStatus? status,
    String? turnUserId,
    String? winnerId,
    bool clearWinner = false,
    int? revision,
    DateTime? updatedAt,
    Map<String, dynamic>? payload,
  }) => GameRoom(
    id: id,
    coupleId: coupleId,
    kind: kind,
    status: status ?? this.status,
    hostId: hostId,
    guestId: guestId,
    turnUserId: turnUserId ?? this.turnUserId,
    winnerId: clearWinner ? null : (winnerId ?? this.winnerId),
    revision: revision ?? this.revision,
    updatedAt: updatedAt ?? this.updatedAt,
    payload: payload ?? this.payload,
  );

  Map<String, dynamic> toFirestore({bool useServerTimestamp = false}) => {
    'coupleId': coupleId,
    'kind': kind.wire,
    'status': status.wire,
    'hostId': hostId,
    'guestId': guestId,
    'turnUserId': turnUserId,
    'winnerId': winnerId,
    'revision': revision,
    'updatedAt': useServerTimestamp
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(updatedAt.toUtc()),
    'payload': payload,
  };

  factory GameRoom.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? coupleId,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawUpdated = data['updatedAt'];
    final updatedAt = rawUpdated is Timestamp
        ? rawUpdated.toDate()
        : DateTime.now().toUtc();
    return GameRoom(
      id: doc.id,
      coupleId: data['coupleId'] as String? ?? coupleId ?? '',
      kind: GameKind.fromWire(data['kind'] as String?),
      status: GameRoomStatus.fromWire(data['status'] as String?),
      hostId: data['hostId'] as String? ?? '',
      guestId: data['guestId'] as String? ?? '',
      turnUserId: data['turnUserId'] as String? ?? '',
      winnerId: data['winnerId'] as String?,
      revision: (data['revision'] as num?)?.toInt() ?? 1,
      updatedAt: updatedAt,
      payload: Map<String, dynamic>.from(
        (data['payload'] as Map?) ?? const <String, dynamic>{},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'coupleId': coupleId,
    'kind': kind.wire,
    'status': status.wire,
    'hostId': hostId,
    'guestId': guestId,
    'turnUserId': turnUserId,
    'winnerId': winnerId,
    'revision': revision,
    'updatedAt': updatedAt.toIso8601String(),
    'payload': payload,
  };

  factory GameRoom.fromJson(Map<String, dynamic> json) => GameRoom(
    id: json['id'] as String,
    coupleId: json['coupleId'] as String? ?? '',
    kind: GameKind.fromWire(json['kind'] as String?),
    status: GameRoomStatus.fromWire(json['status'] as String?),
    hostId: json['hostId'] as String? ?? '',
    guestId: json['guestId'] as String? ?? '',
    turnUserId: json['turnUserId'] as String? ?? '',
    winnerId: json['winnerId'] as String?,
    revision: (json['revision'] as num?)?.toInt() ?? 1,
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
        DateTime.now().toUtc(),
    payload: Map<String, dynamic>.from(
      (json['payload'] as Map?) ?? const <String, dynamic>{},
    ),
  );
}
