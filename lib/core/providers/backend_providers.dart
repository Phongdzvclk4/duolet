import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_providers.dart';

// Existing Firebase emulator launches remain compatible.
const backend = String.fromEnvironment(
  'BACKEND',
  defaultValue: useFirebaseEmulators ? 'firebase' : 'supabase',
);
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
bool get usesSupabase => backend == 'supabase';

final backendBootstrapProvider = FutureProvider<void>((ref) async {
  if (ref.watch(demoModeProvider)) return;
  if (backend != 'firebase' && backend != 'supabase') {
    throw StateError('BACKEND phải là firebase hoặc supabase.');
  }
  if (!usesSupabase) {
    await ref.watch(firebaseBootstrapProvider.future);
    return;
  }
  if (!supabaseUrl.startsWith('https://') || supabasePublishableKey.isEmpty) {
    throw StateError('Thiếu cấu hình Supabase. Xem docs/SUPABASE.md.');
  }
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
});

final supabaseProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

/// Keep authentication independent of either vendor's User model.
final backendUserIdProvider = StreamProvider<String?>((ref) {
  if (ref.watch(demoModeProvider)) return Stream.value(null);
  if (!usesSupabase) {
    return ref
        .watch(firebaseAuthProvider)
        .authStateChanges()
        .map((u) => u?.uid)
        .distinct();
  }
  final client = ref.watch(supabaseProvider);
  return client.auth.onAuthStateChange
      .map((e) => e.session?.user.id)
      .distinct();
});
