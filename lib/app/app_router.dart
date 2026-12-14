import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers/firebase_providers.dart';
import '../core/widgets/status_view.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/games/presentation/games_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/pairing/presentation/pairing_screen.dart';
import '../features/pairing/presentation/local_pairing_screen.dart';
import '../features/home/presentation/local_home_screen.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/moments/presentation/moments_screen.dart';
import '../features/moments/presentation/camera_screen.dart';
import '../features/local/application/local_session_controller.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final isDemo = ref.read(demoModeProvider);
  // Listen rather than watch: keep the same router during auth/profile changes.
  final refresh = _RouterRefresh();
  ref.listen(authStateProvider, (_, next) => refresh.refresh());
  ref.listen(activeCoupleIdProvider, (_, next) => refresh.refresh());
  if (isDemo) ref.listen(localSessionProvider, (_, next) => refresh.refresh());

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      if (isDemo) {
        final path = state.uri.path;
        if (path == '/login' || path == '/session') return '/';
        if (path == '/chat' || path == '/moments' || path == '/camera') {
          final local = ref.read(localSessionProvider).asData?.value;
          if (local == null) return '/';
          if (local.activeCouple == null) return '/pairing';
        }
        return null;
      }
      final auth = ref.read(authStateProvider);
      final path = state.uri.path;
      // Local mini-games remain usable even if the auth service is unavailable.
      if (path == '/games') return null;
      if (auth.isLoading || auth.hasError) {
        return path == '/session' ? null : '/session';
      }
      final loggedIn = auth.asData?.value != null;
      final public = path == '/login' || path == '/games';
      if (!loggedIn && !public) return '/login';
      if (loggedIn && (path == '/login' || path == '/session')) return '/';
      if (path == '/chat' || path == '/moments' || path == '/camera') {
        final couple = ref.read(activeCoupleIdProvider);
        if (couple.isLoading || couple.hasError) return '/';
        if (couple.asData?.value == null) return '/pairing';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, state) =>
            isDemo ? const LocalHomeScreen() : const HomeScreen(),
      ),
      GoRoute(path: '/login', builder: (_, state) => const LoginScreen()),
      GoRoute(path: '/games', builder: (_, state) => const GamesScreen()),
      GoRoute(
        path: '/pairing',
        builder: (_, state) =>
            isDemo ? const LocalPairingScreen() : const PairingScreen(),
      ),
      GoRoute(path: '/session', builder: (_, state) => const _SessionScreen()),
      GoRoute(
        path: '/chat',
        builder: (_, state) => isDemo
            ? const ChatScreen()
            : const _PendingScreen(
                title: 'Trò chuyện',
                message: 'Chat realtime sẽ được nối ở bước tiếp theo.',
              ),
      ),
      GoRoute(
        path: '/moments',
        builder: (_, state) => isDemo
            ? const MomentsScreen()
            : const _PendingScreen(
                title: 'Khoảnh khắc',
                message: 'Chụp và gửi ảnh sẽ được nối ở bước tiếp theo.',
              ),
      ),
      GoRoute(
        path: '/camera',
        builder: (_, state) => isDemo
            ? const CameraScreen()
            : const _PendingScreen(
                title: 'Camera',
                message: 'Luồng ảnh Firebase chưa được kết nối.',
              ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Không tìm thấy trang')),
      body: StatusView(
        title: 'Trang này không tồn tại',
        onRetry: () => context.go('/'),
      ),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class _SessionScreen extends ConsumerWidget {
  const _SessionScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    return Scaffold(
      body: auth.hasError
          ? StatusView(
              title: 'Không thể kiểm tra phiên đăng nhập',
              onRetry: () => ref.invalidate(authStateProvider),
            )
          : const StatusView(loading: true),
    );
  }
}

class _PendingScreen extends StatelessWidget {
  const _PendingScreen({required this.title, required this.message});
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: StatusView(title: 'Đang phát triển', message: message),
  );
}
