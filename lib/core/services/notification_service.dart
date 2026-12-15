import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/firebase_providers.dart';
import '../providers/backend_providers.dart';
import '../../app/app_keys.dart';
import '../../app/app_router.dart';
import '../../features/local/data/local_store.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService(ref);
  ref.onDispose(service.dispose);
  return service;
});

class NotificationService {
  NotificationService(this.ref);
  final Ref ref;
  StreamSubscription? _token, _message, _opened;
  Future<String> _device() async {
    final prefs = SharedPreferencesAsync();
    final saved = await prefs.getString('annrh.device.v1');
    if (saved != null) return saved;
    final id =
        '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';
    await prefs.setString('annrh.device.v1', id);
    return id;
  }

  Future<void> _save(String token) async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid == null) return;
    await ref
        .read(firestoreProvider)
        .doc('users/$uid/devices/${await _device()}')
        .set({
          'fid': token,
          'platform': Platform.operatingSystem,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> enable() async {
    if (demoMode || useFirebaseEmulators || usesSupabase) {
      throw const LocalFailure(
        'Push cần Firebase thật và cấu hình APNs trên iOS.',
      );
    }
    final messaging = ref.read(firebaseMessagingProvider);
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      throw const LocalFailure(
        'Thông báo đang bị tắt. Bạn có thể bật lại trong Cài đặt.',
      );
    }
    if (Platform.isIOS && await messaging.getAPNSToken() == null) {
      throw const LocalFailure('APNs chưa sẵn sàng. Hãy thử lại.');
    }
    _token ??= messaging.onRegistered.listen((value) {
      _save(value).catchError((_) {});
    });
    await messaging.register();
    _message ??= FirebaseMessaging.onMessage.listen((message) {
      appMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: const Text('Bạn có tin nhắn mới trên duolet.'),
          action: SnackBarAction(
            label: 'Mở',
            onPressed: () {
              ref.read(appRouterProvider).go('/conversations');
            },
          ),
        ),
      );
    });
    _opened ??= FirebaseMessaging.onMessageOpenedApp.listen((message) {
      ref.read(appRouterProvider).go('/conversations');
    });
  }

  Future<void> unlink() async {
    if (demoMode || useFirebaseEmulators || usesSupabase) return;
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid != null) {
      await ref
          .read(firestoreProvider)
          .doc('users/$uid/devices/${await _device()}')
          .delete();
    }
    await _token?.cancel();
    await _message?.cancel();
    await _opened?.cancel();
    _token = null;
    _message = null;
    _opened = null;
  }

  void dispose() {
    _token?.cancel();
    _message?.cancel();
    _opened?.cancel();
  }
}
