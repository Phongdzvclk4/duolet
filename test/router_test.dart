import 'dart:async';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/core/providers/firebase_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Unpair redirects off chat without recreating the router', (
    tester,
  ) async {
    final couple = StreamController<String?>();
    addTearDown(couple.close);
    final container = ProviderContainer(
      overrides: [
        demoModeProvider.overrideWithValue(false),
        authStateProvider.overrideWith((ref) => Stream.value(_User())),
        activeCoupleIdProvider.overrideWith((ref) => couple.stream),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CoupleApp()),
    );
    couple.add('couple-1');
    await tester.pumpAndSettle();
    final router = container.read(appRouterProvider);
    router.go('/chat');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/chat');
    couple.add(null);
    await tester.pumpAndSettle();
    expect(container.read(appRouterProvider), same(router));
    expect(router.routeInformationProvider.value.uri.path, '/pairing');
    expect(tester.takeException(), isNull);
    // Dispose the widget tree before closing the stream controller.
    await tester.pumpWidget(const ProviderScope(child: SizedBox.shrink()));
  });

  testWidgets('Games remain available when auth fails', (tester) async {
    final container = ProviderContainer(
      overrides: [
        demoModeProvider.overrideWithValue(false),
        authStateProvider.overrideWith(
          (ref) => Stream.error(StateError('offline')),
        ),
        activeCoupleIdProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CoupleApp()),
    );
    await tester.pumpAndSettle();
    final router = container.read(appRouterProvider);
    expect(router.routeInformationProvider.value.uri.path, '/session');
    router.go('/games');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/games');
    expect(tester.takeException(), isNull);
  });
}

class _User implements User {
  @override
  String get uid => 'test-user';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
