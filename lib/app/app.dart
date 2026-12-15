import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers/firebase_providers.dart';
import '../core/providers/backend_providers.dart';
import '../core/widgets/status_view.dart';
import '../features/local/application/local_session_controller.dart';
import '../features/relationship/presentation/couple_days.dart';
import 'app_router.dart';
import 'app_theme.dart';
import 'app_keys.dart';

class CoupleApp extends ConsumerWidget {
  const CoupleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessionSyncErrorProvider, (_, error) {
      if (error == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: const Text(
              'Chưa cập nhật được dữ liệu. Kiểm tra mạng rồi thử lại.',
            ),
            action: SnackBarAction(
              label: 'Tải lại',
              onPressed: () =>
                  ref.read(localSessionProvider.notifier).retrySync(),
            ),
          ),
        );
      });
    });
    final bootstrap = ref.watch(backendBootstrapProvider);
    if (!bootstrap.hasValue || bootstrap.hasError) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: bootstrap.when(
            loading: () => const StatusView(loading: true),
            error: (error, stack) => StatusView(
              title: 'Không thể khởi tạo ứng dụng',
              message: demoMode
                  ? 'Hãy thử lại.'
                  : 'Kiểm tra cấu hình backend và kết nối mạng. '
                        'Xem docs/SUPABASE.md để hoàn tất thiết lập.',
              onRetry: () => ref.invalidate(backendBootstrapProvider),
            ),
            data: (_) => const SizedBox.shrink(),
          ),
        ),
      );
    }
    return MaterialApp.router(
      scaffoldMessengerKey: appMessengerKey,
      title: 'duolet',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(appRouterProvider),
      builder: (context, child) =>
          RelationshipCelebrations(child: child ?? const SizedBox.shrink()),
    );
  }
}
