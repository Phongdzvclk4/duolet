import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/data/auth_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(activeCoupleIdProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gần nhau'),
        actions: [
          if (!demoMode)
            IconButton(
              tooltip: 'Đăng xuất',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                try {
                  await ref.read(authRepositoryProvider).signOut();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Không thể đăng xuất. Hãy thử lại.'),
                      ),
                    );
                  }
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (demoMode)
            const Chip(
              avatar: Icon(Icons.science_outlined, size: 18),
              label: Text('Bản local • chưa kết nối Firebase'),
            ),
          const SizedBox(height: 20),
          Text(
            'Một chút quan tâm,\nmỗi ngày.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            'Gửi một khoảnh khắc. Kể một câu chuyện. Cùng nhau chọn bữa tối.',
          ),
          const SizedBox(height: 24),
          couple.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, stack) => SizedBox(
              height: 200,
              child: StatusView(
                title: 'Không thể tải trạng thái ghép cặp',
                onRetry: () => ref.invalidate(activeCoupleIdProvider),
              ),
            ),
            data: (id) => Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.favorite_border, size: 36),
                    const SizedBox(height: 12),
                    Text(
                      id == null ? 'Chưa ghép cặp' : 'Hai bạn đã kết nối',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      id == null
                          ? 'Trong lúc chờ người ấy, ghé góc vui chơi nhé.'
                          : 'Cùng nhau tạo thêm những khoảnh khắc nhỏ.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push('/pairing'),
                      child: Text(
                        id == null ? 'Kết nối người ấy' : 'Quản lý kết nối',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _FeatureTile(
            icon: Icons.casino_outlined,
            title: 'Góc vui chơi',
            subtitle: 'Ăn gì hôm nay • Truth or Dare • Rút thẻ',
            onTap: () => context.push('/games'),
          ),
          _FeatureTile(
            icon: Icons.camera_alt_outlined,
            title: 'Khoảnh khắc',
            subtitle: 'Chụp và gửi ảnh riêng tư · đang phát triển',
            onTap: () => context.push('/moments'),
          ),
          _FeatureTile(
            icon: Icons.chat_bubble_outline,
            title: 'Trò chuyện',
            subtitle: 'Một góc nhỏ dành cho hai người · đang phát triển',
            onTap: () => context.push('/chat'),
          ),
          const SizedBox(height: 24),
          const Text(
            'Streak sẽ bắt đầu khi hai bạn cùng tương tác trong ngày. '
            'Bản local chưa tính streak hay mô phỏng người dùng thứ hai.',
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
