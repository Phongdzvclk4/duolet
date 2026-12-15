import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/core/providers/backend_providers.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Supabase thật: Auth, RPC, Realtime, Storage, thu hồi quyền', (
    tester,
  ) async {
    const email = String.fromEnvironment('TEST_EMAIL_A');
    const password = String.fromEnvironment('TEST_PASSWORD_A');
    const emailB = String.fromEnvironment('TEST_EMAIL_B');
    const passwordB = String.fromEnvironment('TEST_PASSWORD_B');
    expect(
      email.endsWith('@annrh-test.invalid'),
      isTrue,
      reason: 'Chỉ dùng fixture được tạo riêng cho lần kiểm thử.',
    );
    final container = ProviderContainer();
    SupabaseClient? partner;
    File? file;
    try {
      await container.read(backendBootstrapProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      final api = container.read(localSessionProvider.notifier);
      await api.login(email, password);
      await until(
        tester,
        () =>
            container.read(localSessionProvider).asData?.value.loggedIn == true,
      );
      partner = SupabaseClient(
        supabaseUrl,
        supabasePublishableKey,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      await partner.auth.signInWithPassword(email: emailB, password: passwordB);
      final code = await api.createInvite();
      await partner.rpc('annrh_accept_invite', params: {'p_code': code});
      await until(
        tester,
        () =>
            container.read(localSessionProvider).asData?.value.activeCouple !=
            null,
      );
      final session = container.read(localSessionProvider).requireValue;
      final cid = session.activeCouple!.id;
      await api.sendText('Tin nhắn từ Flutter Android');
      await partner.rpc(
        'annrh_send_message',
        params: {
          'p_id': const Uuid().v4(),
          'p_content': 'Phản hồi người thứ hai',
        },
      );
      await until(
        tester,
        () =>
            container
                .read(localSessionProvider)
                .asData
                ?.value
                .serverStreakCount ==
            1,
      );
      file = File('${(await getTemporaryDirectory()).path}/supabase-test.png');
      await file.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aC1sAAAAASUVORK5CYII=',
        ),
      );
      await api.publish(file.path, session.selectedId, cid);
      await until(
        tester,
        () =>
            container
                .read(localSessionProvider)
                .asData
                ?.value
                .posts
                .isNotEmpty ==
            true,
      );
      final post = container.read(localSessionProvider).requireValue.posts.last;
      final path = post.filename.substring(9);
      final downloaded = await partner.functions.invoke(
        'media-download',
        body: {'path': path},
      );
      expect(downloaded.data, isA<Uint8List>());
      expect((downloaded.data as Uint8List).length, greaterThan(0));
      await partner.rpc(
        'annrh_react',
        params: {'p_post': post.id, 'p_emoji': '❤️'},
      );
      await until(
        tester,
        () =>
            container
                .read(localSessionProvider)
                .asData
                ?.value
                .posts
                .last
                .reactions
                .isNotEmpty ==
            true,
      );
      await api.unpair();
      await until(
        tester,
        () =>
            container.read(localSessionProvider).asData?.value.activeCouple ==
            null,
      );
      await expectLater(
        partner.functions.invoke('media-download', body: {'path': path}),
        throwsA(isA<FunctionException>()),
      );
      await api.logout();
      await until(
        tester,
        () => container.read(backendUserIdProvider).asData?.value == null,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await partner?.dispose();
      if (file != null && await file.exists()) await file.delete();
      await container.read(supabaseProvider).auth.signOut();
      container.dispose();
    }
  });
  testWidgets(
    'Registration: đăng ký vào app ngay, sai mật khẩu báo đúng nội dung',
    (tester) async {
      const email = String.fromEnvironment('TEST_REG_EMAIL');
      const password = String.fromEnvironment('TEST_REG_PASSWORD');
      expect(email.endsWith('@annrh-test.invalid'), isTrue);
      final c = ProviderContainer();
      try {
        await c.read(backendBootstrapProvider.future);
        await c.read(supabaseProvider).auth.signOut();
        await tester.pumpWidget(
          UncontrolledProviderScope(container: c, child: const CoupleApp()),
        );
        await until(
          tester,
          () => find.text('Chưa có tài khoản? Đăng ký').evaluate().isNotEmpty,
        );
        await tester.ensureVisible(find.text('Chưa có tài khoản? Đăng ký'));
        await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'Đăng ký thử');
        await tester.ensureVisible(find.byType(TextField).at(1));
        await tester.enterText(find.byType(TextField).at(1), email);
        await tester.ensureVisible(find.byType(TextField).at(2));
        await tester.enterText(find.byType(TextField).at(2), password);
        await tester.ensureVisible(
          find.byKey(const ValueKey('registration-birthday')),
        );
        await tester.tap(find.byKey(const ValueKey('registration-birthday')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chọn'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('registration-gender')),
        );
        await tester.tap(find.byKey(const ValueKey('registration-gender')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nữ').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Tạo tài khoản'),
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
        await until(
          tester,
          () => c.read(localSessionProvider).asData?.value.loggedIn == true,
        );
        expect(c.read(localSessionProvider).requireValue.me.gender, 'female');
        expect(
          c.read(localSessionProvider).requireValue.me.birthday,
          isNotNull,
        );
        await c.read(localSessionProvider.notifier).logout();
        await until(
          tester,
          () => find.text('Chưa có tài khoản? Đăng ký').evaluate().isNotEmpty,
        );
        await tester.enterText(find.byType(TextField).at(0), email);
        await tester.enterText(
          find.byType(TextField).at(1),
          'WrongPassword123!',
        );
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Đăng nhập'),
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
        await until(
          tester,
          () => find
              .text('mật khẩu hoặc tài khoản không đúng.')
              .evaluate()
              .isNotEmpty,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await c.read(supabaseProvider).auth.signOut();
        c.dispose();
      }
    },
  );
}

Future<void> until(WidgetTester tester, bool Function() ready) async {
  final deadline = DateTime.now().add(const Duration(seconds: 40));
  while (!ready() && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue, reason: 'Dữ liệu cloud chưa đồng bộ trong thời hạn.');
  await tester.pump();
}
