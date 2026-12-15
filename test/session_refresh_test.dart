import 'dart:async';

import 'package:couple_app/core/providers/backend_providers.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:couple_app/features/cloud/cloud_repository.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'A temporary cloud error preserves the current user and chat snapshot',
    () async {
      final stream = StreamController<LocalSession>();
      final c = ProviderContainer(
        overrides: [
          demoModeProvider.overrideWithValue(false),
          backendUserIdProvider.overrideWith((ref) => Stream.value('an')),
          cloudSessionProvider.overrideWith((ref) => stream.stream),
        ],
      );
      final authSub = c.listen(backendUserIdProvider, (_, _) {});
      final sub = c.listen(localSessionProvider, (_, _) {});
      addTearDown(() {
        sub.close();
        authSub.close();
        c.dispose();
        stream.close();
      });
      await c
          .read(backendUserIdProvider.future)
          .timeout(
            const Duration(seconds: 2),
            onTimeout: () => throw StateError('Auth fixture did not emit'),
          );
      final first = c.read(localSessionProvider.future);
      await Future<void>.delayed(Duration.zero);
      final couple = LocalCouple(
        id: 'ab',
        members: ['an', 'binh'],
        created: DateTime.now(),
      );
      stream.add(LocalSession(loggedIn: true, couples: [couple]));
      await first.timeout(
        const Duration(seconds: 2),
        onTimeout: () => throw StateError('Session fixture did not emit'),
      );
      stream.addError(StateError('temporary offline'));
      await Future<void>.delayed(Duration.zero);
      expect(c.read(localSessionProvider).requireValue.activeCouple!.id, 'ab');
      expect(c.read(sessionSyncErrorProvider), isNotNull);
      stream.add(LocalSession(loggedIn: true, couples: [couple]));
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sessionSyncErrorProvider), isNull);
    },
  );
}
