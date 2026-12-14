import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers/firebase_providers.dart';
import '../core/widgets/status_view.dart';
import 'app_router.dart';
import 'app_theme.dart';

class CoupleApp extends ConsumerWidget {
  const CoupleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(firebaseBootstrapProvider);
    if (!bootstrap.hasValue || bootstrap.hasError) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        home: Scaffold(
          body: bootstrap.when(
            loading: () => const StatusView(loading: true),
            error: (error, stack) => StatusView(
              title: 'Không thể khởi tạo ứng dụng',
              message: demoMode
                  ? 'Hãy thử lại.'
                  : 'Kiểm tra cấu hình Firebase và kết nối mạng. '
                        'Xem docs/FIREBASE.md để hoàn tất thiết lập.',
              onRetry: () => ref.invalidate(firebaseBootstrapProvider),
            ),
            data: (_) => const SizedBox.shrink(),
          ),
        ),
      );
    }
    return MaterialApp.router(
      title: 'Gần nhau',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
