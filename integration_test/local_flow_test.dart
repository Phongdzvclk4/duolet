import 'dart:io';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Mandatory login, native camera, story reply, calendar and photo tree',
    (tester) async {
      final root = await getApplicationSupportDirectory();
      final directory = await Directory(
        '${root.path}/annrh_test_${DateTime.now().microsecondsSinceEpoch}',
      ).create();
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(
            FileLocalStore(directory: directory),
          ),
        ],
      );
      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(container: c, child: const CoupleApp()),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'an@annrh.local');
        await tester.enterText(find.byType(TextField).at(1), 'Annrh123!');
        await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
        await tester.pumpAndSettle();
        final api = c.read(localSessionProvider.notifier);
        final code = await api.createInvite();
        await api.login('binh@annrh.local', 'Annrh123!');
        await api.join(code);
        final router = c.read(appRouterProvider);
        router.go('/camera');
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 60),
        );
        await tester.tap(find.byTooltip('Chụp ảnh'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Đăng annrh'));
        await tester.pumpAndSettle();
        final post = c.read(localSessionProvider).requireValue.posts.single;
        await api.login('an@annrh.local', 'Annrh123!');
        router.go('/post/${post.id}');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Thả ❤️'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Ảnh xinh quá!');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Gửi trả lời vào chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gửi trả lời vào chat'));
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, '/chat');
        expect(
          c.read(localSessionProvider).requireValue.events.last.replyToPost,
          post.id,
        );
        expect(
          c.read(localSessionProvider).requireValue.events.last.content,
          'Ảnh xinh quá!',
        );
        expect(find.text('Ảnh xinh quá!'), findsOneWidget);
        router.go('/calendar');
        await tester.pumpAndSettle();
        router.go('/space');
        await tester.pumpAndSettle();
        expect(find.text('annrh • 1 ngày kỷ niệm'), findsOneWidget);
        if (const bool.fromEnvironment('CAPTURE_REVIEW')) {
          Future<void> review(String name) async {
            debugPrint('ANNRH_REVIEW:$name');
            await Future<void>.delayed(const Duration(seconds: 20));
          }

          router.go('/');
          await tester.pumpAndSettle();
          await review('dashboard');
          await tester.tap(find.byTooltip('Hồ sơ'));
          await tester.pumpAndSettle();
          await review('profile');
          await tester.tap(find.byTooltip('Máy ảnh'));
          await tester.pumpAndSettle();
          await review('camera');
        }
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        c.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
}
