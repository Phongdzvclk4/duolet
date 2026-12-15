import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../application/local_session_controller.dart';
import '../data/local_store.dart';
import '../models/local_session.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/backend_providers.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String backendError(Object error) {
  if (error is TimeoutException) {
    return 'Chưa nhận được kết quả từ máy chủ. Kiểm tra mạng rồi thử lại; nội dung đã nhập vẫn được giữ.';
  }
  if (error is LocalFailure) return error.message;
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' ||
      'user_not_found' => 'mật khẩu hoặc tài khoản không đúng.',
      'email_not_confirmed' => 'Hãy xác nhận email trước khi đăng nhập.',
      'user_already_exists' ||
      'email_exists' => 'Tài khoản đã tồn tại. Hãy đăng nhập.',
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => 'Bạn thao tác quá nhanh. Hãy thử lại sau.',
      'weak_password' =>
        'Mật khẩu quá yếu. Hãy dùng mật khẩu dài và khó đoán hơn.',
      _ => 'Không thể xác thực. Kiểm tra kết nối và thử lại.',
    };
  }
  if (error is PostgrestException) {
    return error.code == 'P0001' || error.code == '40001'
        ? error.message
        : 'Không thể lưu dữ liệu. Hãy tải lại và thử lại.';
  }
  if (error is StorageException) {
    return 'Không thể tải ảnh/video. Kiểm tra kết nối, loại file và dung lượng.';
  }
  if (error is FunctionException) {
    return error.status == 403
        ? 'Bạn không còn quyền xem ảnh/video này.'
        : 'Không thể tải ảnh/video. Hãy thử lại.';
  }
  if (error is FirebaseException) {
    if ([
      'invalid-credential',
      'wrong-password',
      'user-not-found',
      'invalid-email',
    ].contains(error.code)) {
      return 'mật khẩu hoặc tài khoản không đúng.';
    }
    return error.message ?? 'Không thể kết nối Firebase. Hãy thử lại.';
  }
  return 'Không thể kết nối hoặc xử lý dữ liệu. Hãy thử lại.';
}

Future<bool> localAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(backendError(error))));
    }
    return false;
  }
}

String localDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
String localHour(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

class LocalScaffold extends ConsumerWidget {
  const LocalScaffold({super.key, required this.title, required this.builder});
  final String title;
  final Widget Function(
    BuildContext context,
    WidgetRef ref,
    LocalSession session,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(localSessionProvider);
    final session = data.asData?.value;
    final now = ref.watch(localNowProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: title == 'Gần nhau'
            ? null
            : IconButton(
                tooltip: 'Về trang chủ',
                icon: const Icon(Icons.arrow_back),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/'),
              ),
        actions: [
          if (session != null)
            IconButton(
              tooltip: 'Mở trang chủ',
              onPressed: () => context.go('/'),
              icon: CircleAvatar(
                child: Text(session.me.name.substring(0, 1).toUpperCase()),
              ),
            ),
        ],
        bottom: session == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        '${ref.watch(demoModeProvider)
                            ? 'Local'
                            : usesSupabase
                            ? 'Supabase'
                            : 'Firebase'} • ${localDate(demoTime(now, session.offsetDays))} (UTC+7)'
                        '${session.offsetDays == 0 ? '' : ' • +${session.offsetDays} ngày thử'}',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    if (session.busy)
                      const LinearProgressIndicator(minHeight: 2)
                    else
                      const SizedBox(height: 2),
                  ],
                ),
              ),
      ),
      body: data.when(
        loading: () => const StatusView(loading: true),
        error: (_, stack) => StatusView(
          title: 'Không thể đọc dữ liệu local',
          message: 'Dữ liệu không bị tự xóa. Kiểm tra bộ nhớ máy và thử lại.',
          onRetry: () => ref.invalidate(localSessionProvider),
        ),
        data: (s) =>
            AbsorbPointer(absorbing: s.busy, child: builder(context, ref, s)),
      ),
    );
  }
}
