const demoUsers = {'an': 'An', 'binh': 'Bình', 'chi': 'Chi'};

const profileGenders = {
  'male': 'Nam',
  'female': 'Nữ',
  'other': 'Khác',
  'undisclosed': 'Không muốn tiết lộ',
};

class LocalProfile {
  const LocalProfile({
    required this.id,
    required this.name,
    required this.email,
    this.salt,
    this.passwordHash,
    this.birthday,
    this.gender,
  });
  final String id, name, email;
  final String? salt, passwordHash, birthday, gender;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'salt': salt,
    'passwordHash': passwordHash,
    'birthday': birthday,
    'gender': gender,
  };
  factory LocalProfile.fromJson(Map<String, dynamic> j) => LocalProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    email: j['email'] as String,
    salt: j['salt'] as String?,
    passwordHash: j['passwordHash'] as String?,
    birthday: j['birthday'] as String?,
    gender: j['gender'] as String?,
  );
}

final seedProfiles = demoUsers.entries
    .map(
      (e) =>
          LocalProfile(id: e.key, name: e.value, email: '${e.key}@annrh.local'),
    )
    .toList();

class PostLocation {
  const PostLocation({
    required this.latitude,
    required this.longitude,
    required this.label,
  });
  final double latitude, longitude;
  final String label;
  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      label.trim().isNotEmpty &&
      label.length <= 120;
  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'label': label,
  };
  static PostLocation? fromJson(dynamic value) {
    if (value is! Map ||
        value['latitude'] is! num ||
        value['longitude'] is! num ||
        value['label'] is! String) {
      return null;
    }
    final location = PostLocation(
      latitude: (value['latitude'] as num).toDouble(),
      longitude: (value['longitude'] as num).toDouble(),
      label: value['label'] as String,
    );
    return location.isValid ? location : null;
  }
}

class LocalPost {
  LocalPost({
    required this.id,
    required this.owner,
    required this.filename,
    required this.created,
    this.coupleId,
    this.caption = '',
    this.location,
    this.mediaType = 'image',
    Map<String, String> reactions = const {},
  }) : reactions = Map.unmodifiable(reactions);
  final String id, owner, filename, caption, mediaType;
  final DateTime created;
  final String? coupleId;
  final PostLocation? location;
  final Map<String, String> reactions;
  Map<String, dynamic> toJson() => {
    'id': id,
    'owner': owner,
    'filename': filename,
    'created': created.toIso8601String(),
    'coupleId': coupleId,
    'caption': caption,
    'location': location?.toJson(),
    'mediaType': mediaType,
    'reactions': reactions,
  };
  factory LocalPost.fromJson(Map<String, dynamic> j) => LocalPost(
    id: j['id'] as String,
    owner: j['owner'] as String,
    filename: j['filename'] as String,
    created: DateTime.parse(j['created'] as String),
    coupleId: j['coupleId'] as String?,
    caption: j['caption'] as String? ?? '',
    location: PostLocation.fromJson(j['location']),
    mediaType: j['mediaType'] as String? ?? 'image',
    reactions: (j['reactions'] as Map? ?? {}).cast<String, String>(),
  );
}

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
    this.systemMatched = false,
  }) : members = List.unmodifiable(members);
  final String id;
  final List<String> members;
  final DateTime created;
  final DateTime? ended;
  final bool systemMatched;
  bool get active => ended == null;
  String partnerOf(String user) => members.firstWhere((id) => id != user);
  Map<String, dynamic> toJson() => {
    'id': id,
    'members': members,
    'created': created.toIso8601String(),
    'ended': ended?.toIso8601String(),
    'systemMatched': systemMatched,
  };
  factory LocalCouple.fromJson(Map<String, dynamic> json) => LocalCouple(
    id: json['id'] as String,
    members: (json['members'] as List).cast<String>(),
    created: DateTime.parse(json['created'] as String),
    ended: json['ended'] == null
        ? null
        : DateTime.parse(json['ended'] as String),
    systemMatched: json['systemMatched'] as bool? ?? false,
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
    this.replyToPost,
  });
  final String id;
  final String coupleId;
  final String sender;
  final DateTime sentAt;
  final String kind; // text or image
  final String content; // text, or app-private image filename
  final String? replyToPost;
  Map<String, dynamic> toJson() => {
    'id': id,
    'coupleId': coupleId,
    'sender': sender,
    'sentAt': sentAt.toIso8601String(),
    'kind': kind,
    'content': content,
    'replyToPost': replyToPost,
  };
  factory LocalEvent.fromJson(Map<String, dynamic> json) => LocalEvent(
    id: json['id'] as String,
    coupleId: json['coupleId'] as String,
    sender: json['sender'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String),
    kind: json['kind'] as String,
    content: json['content'] as String,
    replyToPost: json['replyToPost'] as String?,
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
    this.loggedIn = false,
    List<LocalProfile>? profiles,
    List<LocalPost> posts = const [],
    this.serverStreakCount,
    this.serverLastCompleteDay,
    this.serverTodayKey,
    this.serverTodayMembers = const {},
    this.anniversarySeen = const {},
  }) : invites = List.unmodifiable(invites),
       couples = List.unmodifiable(couples),
       events = List.unmodifiable(events),
       profiles = List.unmodifiable(profiles ?? seedProfiles),
       posts = List.unmodifiable(posts);
  final String selectedId;
  final int offsetDays;
  final List<LocalInvite> invites;
  final List<LocalCouple> couples;
  final List<LocalEvent> events;
  final bool busy;
  final bool loggedIn;
  final List<LocalProfile> profiles;
  final List<LocalPost> posts;
  final int? serverStreakCount;
  final String? serverLastCompleteDay, serverTodayKey;
  final Set<String> serverTodayMembers;
  final Set<String> anniversarySeen;
  String nameOf(String id) =>
      profiles.where((p) => p.id == id).firstOrNull?.name ?? 'Người dùng';
  LocalProfile get me => profiles.firstWhere((p) => p.id == selectedId);
  List<LocalPost> get visiblePosts => posts
      .where(
        (p) =>
            p.owner == selectedId ||
            (activeCouple != null &&
                p.coupleId == activeCouple!.id &&
                activeCouple!.members.contains(p.owner)),
      )
      .toList();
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
    bool? loggedIn,
    List<LocalProfile>? profiles,
    List<LocalPost>? posts,
    int? serverStreakCount,
    String? serverLastCompleteDay,
    String? serverTodayKey,
    Set<String>? serverTodayMembers,
    Set<String>? anniversarySeen,
  }) => LocalSession(
    selectedId: selectedId ?? this.selectedId,
    offsetDays: offsetDays ?? this.offsetDays,
    invites: invites ?? this.invites,
    couples: couples ?? this.couples,
    events: events ?? this.events,
    busy: busy ?? this.busy,
    loggedIn: loggedIn ?? this.loggedIn,
    profiles: profiles ?? this.profiles,
    posts: posts ?? this.posts,
    serverStreakCount: serverStreakCount ?? this.serverStreakCount,
    serverLastCompleteDay: serverLastCompleteDay ?? this.serverLastCompleteDay,
    serverTodayKey: serverTodayKey ?? this.serverTodayKey,
    serverTodayMembers: serverTodayMembers ?? this.serverTodayMembers,
    anniversarySeen: anniversarySeen ?? this.anniversarySeen,
  );
  Map<String, dynamic> toJson() => {
    'version': 2,
    'anniversarySeen': anniversarySeen.toList(),
    'loggedIn': loggedIn,
    'profiles': profiles.map((p) => p.toJson()).toList(),
    'posts': posts.map((p) => p.toJson()).toList(),
    'selectedId': selectedId,
    'offsetDays': offsetDays,
    'invites': invites.map((i) => i.toJson()).toList(),
    'couples': couples.map((c) => c.toJson()).toList(),
    'events': events.map((e) => e.toJson()).toList(),
  };
  factory LocalSession.fromJson(Map<String, dynamic> json) {
    if (![1, 2].contains(json['version'])) {
      throw const FormatException('Dữ liệu local không được hỗ trợ.');
    }
    final result = LocalSession(
      anniversarySeen: (json['anniversarySeen'] as List? ?? [])
          .cast<String>()
          .toSet(),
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
      loggedIn: json['version'] == 2 && json['loggedIn'] == true,
      profiles: (json['profiles'] as List?)
          ?.map((p) => LocalProfile.fromJson(p as Map<String, dynamic>))
          .toList(),
      posts: json['version'] == 1
          ? (json['events'] as List)
                .where((e) => e['kind'] == 'image')
                .map(
                  (e) => LocalPost(
                    id: e['id'] as String,
                    owner: e['sender'] as String,
                    filename: e['content'] as String,
                    created: DateTime.parse(e['sentAt'] as String),
                    coupleId: e['coupleId'] as String,
                  ),
                )
                .toList()
          : (json['posts'] as List? ?? [])
                .map((p) => LocalPost.fromJson(p as Map<String, dynamic>))
                .toList(),
    );
    if (!result.profiles.any((p) => p.id == result.selectedId)) {
      throw const FormatException('Hồ sơ không hợp lệ.');
    }
    final paired = <String>{};
    for (final couple in result.couples.where((c) => c.active)) {
      if (couple.members.length != 2 ||
          couple.members.toSet().length != 2 ||
          couple.members.any(
            (id) => !result.profiles.any((p) => p.id == id) || !paired.add(id),
          )) {
        throw const FormatException('Dữ liệu ghép cặp không hợp lệ.');
      }
    }
    return result;
  }
}
