import 'package:firebase_core/firebase_core.dart';

/// Local starter only. `flutterfire configure` replaces this entire file.
/// Deliberately contains no fake Firebase credentials.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw StateError(
    'Chưa cấu hình Firebase. Chạy flutterfire configure theo docs/FIREBASE.md, '
    'hoặc chạy lại với --dart-define=DEMO_MODE=true.',
  );
}
