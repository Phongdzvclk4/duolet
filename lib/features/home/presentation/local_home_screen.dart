import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../streak/models/local_streak.dart';

class LocalHomeScreen extends StatelessWidget {
  const LocalHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Gần nhau',
    builder: (context, ref, s) {
      final couple = s.activeCouple;
      final streak = LocalStreak.calculate(s, ref.watch(localNowProvider));
      final partner = couple == null
          ? null
          : demoUsers[couple.partnerOf(s.selectedId)];
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Chip(
            avatar: Icon(Icons.science_outlined, size: 18),
            label: Text('Bản local • chưa kết nối Firebase'),
          ),
          const SizedBox(height: 16),
          Text(
            'Một chút quan tâm,\nmỗi ngày.',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'Chào ${demoUsers[s.selectedId]}! Đổi hồ sơ ở góc trên để thử vai người còn lại.',
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.favorite_border, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    partner == null ? 'Chưa ghép cặp' : 'Bạn và $partner',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    partner == null
                        ? 'Tạo mã mời, đổi hồ sơ rồi nhập mã để kết nối.'
                        : 'Chỉ hai hồ sơ trong cặp xem được cuộc trò chuyện và ảnh của cặp hiện tại.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.push('/pairing'),
                    child: Text(
                      partner == null ? 'Kết nối người ấy' : 'Quản lý kết nối',
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (couple != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🔥 ${streak.count} ngày bên nhau',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hôm nay: ${streak.todayMembers.length}/2 người đã gửi tin nhắn hoặc ảnh.',
                    ),
                    for (final id in couple.members)
                      Text(
                        '${demoUsers[id]}: '
                        '${streak.todayMembers.contains(id) ? 'đã tương tác ✓' : 'đang chờ'}',
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Cả hai cùng tương tác mới tăng streak. Mở app hoặc đổi hồ sơ không được tính.',
                    ),
                  ],
                ),
              ),
            ),
          _Tile(
            Icons.chat_bubble_outline,
            'Trò chuyện',
            'Gửi tin nhắn và đổi vai để trả lời',
            '/chat',
          ),
          _Tile(
            Icons.camera_alt_outlined,
            'Khoảnh khắc',
            'Chụp ảnh thật, xem trước và gửi cho người ấy',
            '/moments',
          ),
          _Tile(
            Icons.casino_outlined,
            'Góc vui chơi',
            'Ăn gì hôm nay • Truth or Dare • Rút thẻ',
            '/games',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bộ thử ngày local',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Nhảy tới cùng giờ ngày kế tiếp cho cả ba hồ sơ. '
                    'Bỏ qua một ngày không đủ tương tác để thấy streak về 0. Chỉ đi tới, không lùi ngày.',
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Sang ngày tiếp theo?'),
                          content: const Text(
                            'Đồng hồ thử nghiệm của cả ba hồ sơ sẽ tiến thêm một ngày. '
                            'Không thay đổi giờ điện thoại. Mã mời 24 giờ có thể hết hạn.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Hủy'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Sang ngày'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) {
                        await localAction(
                          context,
                          () => ref
                              .read(localSessionProvider.notifier)
                              .advanceDay(),
                        );
                      }
                    },
                    icon: const Icon(Icons.today),
                    label: const Text('Thử ngày tiếp theo'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Dữ liệu chỉ nằm trên thiết bị này. Đây là mô phỏng nhiều hồ sơ, '
            'không phải đồng bộ giữa hai điện thoại hay xác thực tài khoản.',
          ),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.title, this.subtitle, this.route);
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    ),
  );
}
