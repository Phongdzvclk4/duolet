import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers/firebase_providers.dart';
import '../core/providers/backend_providers.dart';
import '../core/widgets/status_view.dart';
import 'app_keys.dart';
import '../features/auth/presentation/annrh_login_screen.dart';
import '../features/home/presentation/annrh_shell.dart';
import '../features/local/application/local_session_controller.dart';
import '../features/pairing/presentation/local_pairing_screen.dart';
import '../features/pairing/presentation/system_match_screen.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/chat/presentation/conversations_screen.dart';
import '../features/games/presentation/battleship_screen.dart';
import '../features/games/presentation/caro_screen.dart';
import '../features/games/presentation/couple_sync_screen.dart';
import '../features/games/presentation/food_picker_screen.dart';
import '../features/games/presentation/games_hub_screen.dart';
import '../features/games/presentation/truth_or_dare_screen.dart';
import '../features/moments/data/photobooth.dart';
import '../features/moments/presentation/camera_screen.dart';
import '../features/moments/presentation/photo_library_screen.dart';
import '../features/moments/presentation/photo_space_screen.dart';
import '../features/moments/presentation/photobooth_result_screen.dart';
import '../features/moments/presentation/photobooth_setup_screen.dart';
import '../features/moments/presentation/post_detail_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.listen(backendUserIdProvider, (_, next) => refresh.refresh());
  ref.listen(localSessionProvider, (_, next) => refresh.refresh());
  final router = GoRouter(
    navigatorKey: appNavigatorKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final local = ref.read(localSessionProvider);
      if (!ref.read(demoModeProvider)) {
        final auth = ref.read(backendUserIdProvider);
        if (auth.isLoading || auth.hasError) {
          return path == '/session' ? null : '/session';
        }
        if (auth.asData?.value == null) {
          return path == '/login' ? null : '/login';
        }
      }
      if (!local.hasValue || local.hasError) {
        return path == '/session' ? null : '/session';
      }
      if (!local.requireValue.loggedIn) {
        return path == '/login' ? null : '/login';
      }
      if (path == '/login' || path == '/session') return '/';
      if (path == '/chat' && local.requireValue.activeCouple == null) {
        return '/conversations';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, s) => const AnnrhShell()),
      GoRoute(path: '/login', builder: (_, s) => const AnnrhLoginScreen()),
      GoRoute(path: '/session', builder: (_, s) => const _SessionScreen()),
      GoRoute(path: '/pairing', builder: (_, s) => const LocalPairingScreen()),
      GoRoute(path: '/match', builder: (_, s) => const SystemMatchScreen()),
      GoRoute(
        path: '/conversations',
        builder: (_, s) => const ConversationsScreen(),
      ),
      GoRoute(path: '/chat', builder: (_, s) => const ChatScreen()),
      GoRoute(path: '/camera', builder: (_, s) => const CameraScreen()),
      GoRoute(path: '/profile', builder: (_, s) => const ProfileScreen()),
      GoRoute(
        path: '/photobooth',
        builder: (_, s) => const PhotoBoothSetupScreen(),
      ),
      GoRoute(
        path: '/photobooth/camera',
        builder: (_, s) {
          final extra = s.extra;
          final (layout, frameId) = extra is (BoothLayout, String)
              ? extra
              : (BoothLayout.strip1x4, boothFrames.first.id);
          return CameraScreen(
            photobooth: true,
            boothLayout: layout,
            boothFrameId: frameId,
          );
        },
      ),
      GoRoute(
        path: '/photobooth/result',
        builder: (_, s) {
          final args = s.extra;
          if (args is PhotoBoothResultArgs) {
            return PhotoBoothResultScreen(args: args);
          }
          return const PhotoBoothSetupScreen();
        },
      ),
      GoRoute(path: '/moments', builder: (_, s) => const PhotoLibraryScreen()),
      GoRoute(
        path: '/calendar',
        builder: (_, s) => const MemoryCalendarScreen(),
      ),
      GoRoute(path: '/space', builder: (_, s) => const PhotoSpaceScreen()),
      GoRoute(path: '/games', builder: (_, s) => const GamesHubScreen()),
      GoRoute(
        path: '/games/battleship',
        builder: (_, s) => const BattleshipScreen(),
      ),
      GoRoute(path: '/games/caro', builder: (_, s) => const CaroScreen()),
      GoRoute(
        path: '/games/food',
        builder: (_, s) => const FoodPickerGameScreen(),
      ),
      GoRoute(
        path: '/games/truth-or-dare',
        builder: (_, s) => const TruthOrDareGameScreen(),
      ),
      GoRoute(
        path: '/games/couple-sync',
        builder: (_, s) => const CoupleSyncGameScreen(),
      ),
      GoRoute(
        path: '/post/:id',
        builder: (_, s) => PostDetailScreen(id: s.pathParameters['id']!),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: StatusView(
        title: 'Trang không tồn tại',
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
    final local = ref.watch(localSessionProvider);
    final auth = ref.watch(backendUserIdProvider);
    return Scaffold(
      body: local.hasError || auth.hasError
          ? StatusView(
              title: 'Không thể tải phiên làm việc',
              onRetry: () {
                ref.invalidate(localSessionProvider);
                ref.invalidate(backendUserIdProvider);
              },
            )
          : const StatusView(loading: true),
    );
  }
}
