import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/firebase_providers.dart';
import '../../core/providers/backend_providers.dart';
import 'supabase_repository.dart';
import '../local/models/local_session.dart';
import '../local/data/local_store.dart';

final cloudRepositoryProvider = Provider<CloudRepository>(
  (ref) => usesSupabase ? SupabaseRepository(ref) : CloudRepository(ref),
);
final cloudSessionProvider = StreamProvider<LocalSession>((ref) {
  final user = ref.watch(backendUserIdProvider).asData?.value;
  if (user == null) return Stream.value(LocalSession());
  return ref.read(cloudRepositoryProvider).watch(user, '');
});

class CloudRepository {
  CloudRepository(this.ref);
  final Ref ref;
  final _requests = <String, String>{};
  final _uploaded = <String>{};
  Future<void> send(String content, {String? replyToPost}) async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    final key = '$uid|$replyToPost|$content';
    final requestId = _requests.putIfAbsent(key, id);
    await call('sendMessage', {
      'requestId': requestId,
      'content': content,
      'replyToPost': ?replyToPost,
    });
    _requests.remove(key);
  }

  Future<Map<String, dynamic>> call(
    String name, [
    Map<String, dynamic> data = const {},
  ]) async {
    final result = await ref
        .read(firebaseFunctionsProvider)
        .httpsCallable(name)
        .call<Map<String, dynamic>>(data);
    return result.data;
  }

  String id() =>
      '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';
  Future<void> publish(
    String path,
    String actor,
    String? coupleId,
    String caption, {
    PostLocation? location,
  }) async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid != actor) throw const LocalFailure('Tài khoản đã thay đổi.');
    final file = File(path);
    if (await file.length() > 15 * 1024 * 1024) {
      throw const LocalFailure('Ảnh lớn hơn 15 MB.');
    }
    final key = '$uid|$path|$coupleId';
    final requestId = _requests.putIfAbsent(key, id);
    final storage = ref
        .read(firebaseStorageProvider)
        .ref('uploads/$uid/$requestId/image.jpg');
    if (!_uploaded.contains(key)) {
      await storage.putFile(file, SettableMetadata(contentType: 'image/jpeg'));
      _uploaded.add(key);
    }
    // A failed callable is ambiguous: retain the immutable object so a successful
    // server commit never points to a deleted image. A cleanup job can remove orphans.
    await call('publishPost', {
      'requestId': requestId,
      'caption': caption,
      'location': location?.toJson(),
      'expectedCoupleId': coupleId,
    });
    _requests.remove(key);
    _uploaded.remove(key);
  }

  Stream<LocalSession> watch(String uid, String email) {
    final db = ref.read(firestoreProvider);
    late StreamController<LocalSession> output;
    StreamSubscription? userSub;
    StreamSubscription? daySub;
    Timer? dayTimer;
    final children = <StreamSubscription>[];
    var generation = 0;
    LocalSession? current;
    List<LocalPost> mine = [], theirs = [];
    void emit() {
      if (current != null && !output.isClosed) {
        final posts = [...mine, ...theirs]
          ..sort((a, b) => a.created.compareTo(b.created));
        current = current!.copyWith(posts: posts);
        output.add(current!);
      }
    }

    void failed(Object e, StackTrace stack) {
      if (!output.isClosed) output.addError(e, stack);
    }

    LocalPost post(QueryDocumentSnapshot<Map<String, dynamic>> d) {
      final p = d.data();
      return LocalPost(
        id: d.id,
        owner: p['ownerId'] as String,
        filename: 'cloud:${p['storagePath']}',
        created: (p['createdAt'] as Timestamp).toDate(),
        coupleId: p['coupleId'] as String?,
        caption: p['caption'] as String? ?? '',
        location: PostLocation.fromJson(p['location']),
        reactions: (p['reactions'] as Map? ?? {}).cast<String, String>(),
      );
    }

    output = StreamController<LocalSession>(
      onListen: () {
        userSub = db.doc('users/$uid').snapshots().listen((doc) async {
          final gen = ++generation;
          await daySub?.cancel();
          dayTimer?.cancel();
          final previous = [...children];
          children.clear();
          for (final sub in previous) {
            await sub.cancel();
          }
          if (gen != generation || output.isClosed) return;
          mine = [];
          theirs = [];
          final p = doc.data() ?? {};
          current = LocalSession(
            selectedId: uid,
            loggedIn: true,
            profiles: [
              LocalProfile(
                id: uid,
                name: p['name'] as String? ?? 'Bạn',
                email: email,
                birthday: p['birthday'] as String?,
                gender: p['gender'] as String?,
              ),
            ],
          );
          emit();
          children.add(
            db
                .collection('posts')
                .where('ownerId', isEqualTo: uid)
                .snapshots()
                .listen((q) {
                  if (gen == generation) {
                    mine = q.docs.map(post).toList();
                    emit();
                  }
                }, onError: failed),
          );
          final cid = p['activeCoupleId'] as String?;
          if (cid == null) return;
          children.add(
            db.doc('couples/$cid').snapshots().listen((doc) {
              if (gen != generation ||
                  !doc.exists ||
                  doc.data()?['status'] != 'ACTIVE') {
                return;
              }
              final c = doc.data()!;
              current = current!.copyWith(
                serverStreakCount: c['streakCount'] as int? ?? 0,
                serverLastCompleteDay: c['lastCompleteDay'] as String?,
                couples: [
                  LocalCouple(
                    id: cid,
                    members: (c['memberIds'] as List).cast<String>(),
                    created: (c['createdAt'] as Timestamp).toDate(),
                    systemMatched: c['mode'] == 'blind',
                  ),
                ],
              );
              emit();
            }, onError: failed),
          );
          children.add(
            db
                .collection('couples/$cid/messages')
                .orderBy('createdAt', descending: true)
                .limit(200)
                .snapshots()
                .listen((q) {
                  if (gen != generation) return;
                  current = current!.copyWith(
                    events: q.docs.reversed.map((d) {
                      final e = d.data();
                      return LocalEvent(
                        id: d.id,
                        coupleId: cid,
                        sender: e['senderId'] as String,
                        sentAt: (e['createdAt'] as Timestamp).toDate(),
                        kind: 'text',
                        content: e['content'] as String,
                        replyToPost: e['replyToPost'] as String?,
                      );
                    }).toList(),
                  );
                  emit();
                }, onError: failed),
          );
          var watchedDay = '';
          void watchDay() {
            final today = demoDay(
              DateTime.now().toUtc(),
              0,
            ).toIso8601String().substring(0, 10);
            if (today == watchedDay || gen != generation) return;
            watchedDay = today;
            daySub?.cancel();
            daySub = db.doc('couples/$cid/days/$today').snapshots().listen((
              doc,
            ) {
              if (gen != generation) return;
              current = current!.copyWith(
                serverTodayKey: today,
                serverTodayMembers: ((doc.data()?['memberIds'] as List?) ?? [])
                    .cast<String>()
                    .toSet(),
              );
              emit();
            }, onError: failed);
          }

          watchDay();
          dayTimer = Timer.periodic(
            const Duration(seconds: 20),
            (_) => watchDay(),
          );
          DocumentSnapshot<Map<String, dynamic>> c;
          try {
            c = await db.doc('couples/$cid').get();
          } on FirebaseException catch (error, stack) {
            if (gen != generation) return;
            if (error.code == 'permission-denied') {
              theirs = [];
              current = current!.copyWith(couples: [], events: []);
              emit();
            } else {
              failed(error, stack);
            }
            return;
          }
          if (gen != generation ||
              !c.exists ||
              c.data()?['status'] != 'ACTIVE') {
            return;
          }
          final mate = (c.data()!['memberIds'] as List)
              .cast<String>()
              .firstWhere((id) => id != uid);
          children.add(
            db.doc('users/$mate').snapshots().listen((p) {
              if (gen != generation || !p.exists) return;
              current = current!.copyWith(
                profiles: [
                  current!.me,
                  LocalProfile(
                    id: mate,
                    name: p.data()?['name'] as String? ?? 'Người ấy',
                    email: '',
                    birthday: p.data()?['birthday'] as String?,
                    gender: p.data()?['gender'] as String?,
                  ),
                ],
              );
              emit();
            }, onError: failed),
          );
          children.add(
            db
                .collection('posts')
                .where('ownerId', isEqualTo: mate)
                .where('coupleId', isEqualTo: cid)
                .snapshots()
                .listen((q) {
                  if (gen == generation) {
                    theirs = q.docs.map(post).toList();
                    emit();
                  }
                }, onError: failed),
          );
        }, onError: failed);
      },
      onCancel: () async {
        generation++;
        dayTimer?.cancel();
        await daySub?.cancel();
        await userSub?.cancel();
        for (final sub in children) {
          await sub.cancel();
        }
      },
    );
    return output.stream;
  }
}
