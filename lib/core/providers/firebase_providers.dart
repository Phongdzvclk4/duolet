import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../firebase_options.dart';

// Explicit mode: Firebase failures never silently switch to demo data.
const demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: true);
const useFirebaseEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
const firebaseEmulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
final demoModeProvider = Provider<bool>((ref) => demoMode);
const functionsRegion = String.fromEnvironment(
  'FUNCTIONS_REGION',
  defaultValue: 'asia-southeast1',
);

@pragma('vm:entry-point')
Future<void> firebaseMessageBackground(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

final firebaseBootstrapProvider = FutureProvider<void>((ref) async {
  if (demoMode) return;
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: useFirebaseEmulators
          ? const FirebaseOptions(
              // Well-formed placeholder for native SDK validation; demo project only.
              apiKey: 'AIzaSy000000000000000000000000000000000',
              appId: '1:1234567890:android:0000000000000000000000',
              messagingSenderId: '1234567890',
              projectId: 'demo-annrh',
              storageBucket: 'demo-annrh.appspot.com',
            )
          : DefaultFirebaseOptions.currentPlatform,
    );
    if (useFirebaseEmulators) {
      await FirebaseAuth.instance.useAuthEmulator(firebaseEmulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(
        firebaseEmulatorHost,
        8080,
      );
      await FirebaseStorage.instance.useStorageEmulator(
        firebaseEmulatorHost,
        9199,
      );
      FirebaseFunctions.instanceFor(region: functionsRegion)
          .useFunctionsEmulator(firebaseEmulatorHost, 5001);
    } else {
      FirebaseMessaging.onBackgroundMessage(firebaseMessageBackground);
    }
  }
});

void _requireFirebase() {
  if (demoMode || Firebase.apps.isEmpty) {
    throw StateError('Firebase chưa sẵn sàng trong phiên chạy này.');
  }
}

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  _requireFirebase();
  return FirebaseAuth.instance;
});
final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  _requireFirebase();
  return FirebaseFirestore.instance;
});
final firebaseStorageProvider = Provider<FirebaseStorage>((ref) {
  _requireFirebase();
  return FirebaseStorage.instance;
});
final firebaseMessagingProvider = Provider<FirebaseMessaging>((ref) {
  _requireFirebase();
  return FirebaseMessaging.instance;
});
final firebaseFunctionsProvider = Provider<FirebaseFunctions>((ref) {
  _requireFirebase();
  return FirebaseFunctions.instanceFor(region: functionsRegion);
});

final authStateProvider = StreamProvider<User?>((ref) {
  if (demoMode) return Stream<User?>.value(null);
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

/// Missing profile / absent couple ID means single, not an authentication error.
/// Rules must protect this field from direct client modification.
final activeCoupleIdProvider = StreamProvider<String?>((ref) {
  if (demoMode) return Stream<String?>.value(null);
  final user = ref.watch(authStateProvider).asData?.value;
  if (user == null) return Stream<String?>.value(null);
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((snapshot) {
        final id = snapshot.data()?['activeCoupleId'];
        return id is String && id.isNotEmpty ? id : null;
      });
});
