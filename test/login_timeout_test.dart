import 'dart:async';

import 'package:couple_app/features/auth/presentation/annrh_login_screen.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SlowSession extends LocalSessionController {
  final requests = <Completer<void>>[];

  @override
  Future<LocalSession> build() async => LocalSession();

  @override
  Future<void> register(
    String name,
    String email,
    String password, {
    required String birthday,
    required String gender,
  }) {
    final request = Completer<void>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  testWidgets('Hung signup unlocks, explains uncertainty and allows retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = _SlowSession();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localSessionProvider.overrideWith(() => session)],
        child: const MaterialApp(home: AnnrhLoginScreen()),
      ),
    );
    await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Bạn');
    await tester.enterText(find.byType(TextField).at(1), 'ban@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'Password123!');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Tạo tài khoản'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
    await tester.pump();
    expect(session.requests, isEmpty);
    expect(
      find.text('Hãy chọn ngày, tháng, năm sinh và giới tính.'),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('registration-birthday')),
    );
    await tester.tap(find.byKey(const ValueKey('registration-birthday')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('registration-gender')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nữ').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Tạo tài khoản'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
    await tester.pump();
    expect(find.text('Đang xử lý…'), findsOneWidget);
    expect(session.requests, hasLength(1));
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(find.textContaining('Máy chủ phản hồi quá lâu'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
    await tester.pump();
    expect(session.requests, hasLength(2));
    // A late response from the first request must not unlock the second one.
    session.requests.first.complete();
    await tester.pump();
    expect(find.text('Đang xử lý…'), findsOneWidget);
    session.requests.last.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không thể kết nối'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
