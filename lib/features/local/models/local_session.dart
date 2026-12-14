const demoUsers = {'an': 'An', 'binh': 'Bình', 'chi': 'Chi'};

DateTime demoTime(DateTime utc, int offsetDays) =>
    utc.toUtc().add(Duration(hours: 7, days: offsetDays));

/// UTC-shaped calendar date in the fixed UTC+7 demo timezone.
DateTime demoDay(DateTime utc, int offsetDays) {
  final time = demoTime(utc, offsetDays);
  return DateTime.utc(time.year, time.month, time.day);
}

class LocalInvite {
  const LocalInvite({
    required this.code,
    required this.owner,
    required this.expires,
  });
  final String code;
  final String owner;
  final DateTime expires;
  Map<String, dynamic> toJson() => {
    'code': code,
    'owner': owner,
    'expires': expires.toIso8601String(),
  };
  factory LocalInvite.fromJson(Map<String, dynamic> json) => LocalInvite(
    code: json['code'] as String,
    owner: json['owner'] as String,
    expires: DateTime.parse(json['expires'] as String),
  );
}

class LocalCouple {
  LocalCouple({
    required this.id,
    required List<String> members,
    required this.created,
    this.ended,
  }) : members = List.unmodifiable(members);
  final String id;
  final List<String> members;
  final DateTime created;
  final DateTime? ended;
  bool get active => ended == null;
  String partnerOf(String user) => members.firstWhere((id) => id != user);
  Map<String, dynamic> toJson() => {
    'id': id,
    'members': members,
    'created': created.toIso8601String(),
    'ended': ended?.toIso8601String(),
  };
  factory LocalCouple.fromJson(Map<String, dynamic> json) => LocalCouple(
    id: json['id'] as String,
    members: (json['members'] as List).cast<String>(),
    created: DateTime.parse(json['created'] as String),
    ended: json['ended'] == null
        ? null
        : DateTime.parse(json['ended'] as String),
  );
}

class LocalEvent {
  const LocalEvent({
    required this.id,
    required this.coupleId,
    required this.sender,
    required this.sentAt,
    required this.kind,
    required this.content,
  });
  final String id;
  final String coupleId;
  final String sender;
  final DateTime sentAt;
  final String kind; // text or image
  final String content; // text, or app-private image filename
  Map<String, dynamic> toJson() => {
    'id': id,
    'coupleId': coupleId,
    'sender': sender,
    'sentAt': sentAt.toIso8601String(),
    'kind': kind,
    'content': content,
  };
  factory LocalEvent.fromJson(Map<String, dynamic> json) => LocalEvent(
    id: json['id'] as String,
    coupleId: json['coupleId'] as String,
    sender: json['sender'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String),
    kind: json['kind'] as String,
    content: json['content'] as String,
  );
}

class LocalSession {
  LocalSession({
    this.selectedId = 'an',
    this.offsetDays = 0,
    List<LocalInvite> invites = const [],
    List<LocalCouple> couples = const [],
    List<LocalEvent> events = const [],
    this.busy = false,
  }) : invites = List.unmodifiable(invites),
       couples = List.unmodifiable(couples),
       events = List.unmodifiable(events);
  final String selectedId;
  final int offsetDays;
  final List<LocalInvite> invites;
  final List<LocalCouple> couples;
  final List<LocalEvent> events;
  final bool busy;
  LocalCouple? coupleFor(String user) {
    for (final couple in couples) {
      if (couple.active && couple.members.contains(user)) return couple;
    }
    return null;
  }

  LocalCouple? get activeCouple => coupleFor(selectedId);
  List<LocalEvent> get visibleEvents =>
      events.where((e) => e.coupleId == activeCouple?.id).toList();
  LocalSession copyWith({
    String? selectedId,
    int? offsetDays,
    List<LocalInvite>? invites,
    List<LocalCouple>? couples,
    List<LocalEvent>? events,
    bool? busy,
  }) => LocalSession(
    selectedId: selectedId ?? this.selectedId,
    offsetDays: offsetDays ?? this.offsetDays,
    invites: invites ?? this.invites,
    couples: couples ?? this.couples,
    events: events ?? this.events,
    busy: busy ?? this.busy,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'selectedId': selectedId,
    'offsetDays': offsetDays,
    'invites': invites.map((i) => i.toJson()).toList(),
    'couples': couples.map((c) => c.toJson()).toList(),
    'events': events.map((e) => e.toJson()).toList(),
  };
  factory LocalSession.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 || !demoUsers.containsKey(json['selectedId'])) {
      throw const FormatException('Dữ liệu local không được hỗ trợ.');
    }
    final result = LocalSession(
      selectedId: json['selectedId'] as String,
      offsetDays: json['offsetDays'] as int,
      invites: (json['invites'] as List)
          .map((i) => LocalInvite.fromJson(i as Map<String, dynamic>))
          .toList(),
      couples: (json['couples'] as List)
          .map((c) => LocalCouple.fromJson(c as Map<String, dynamic>))
          .toList(),
      events: (json['events'] as List)
          .map((e) => LocalEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    final paired = <String>{};
    for (final couple in result.couples.where((c) => c.active)) {
      if (couple.members.length != 2 ||
          couple.members.toSet().length != 2 ||
          couple.members.any(
            (id) => !demoUsers.containsKey(id) || !paired.add(id),
          )) {
        throw const FormatException('Dữ liệu ghép cặp không hợp lệ.');
      }
    }
    return result;
  }
}
