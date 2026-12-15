import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';

class GamesHubScreen extends StatelessWidget {
  const GamesHubScreen({super.key});

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Trò chơi',
    builder: (context, ref, session) {
      final partner = session.activeCouple == null
          ? null
          : session.nameOf(session.activeCouple!.partnerOf(session.selectedId));
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF7D4E8), Color(0xFFFFEDCB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Góc chơi cùng nhau',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  partner == null
                      ? 'Chọn trò chơi để chơi chung trên 1 máy hoặc ghép đôi để đấu Online 2 người.'
                      : 'Sẵn sàng cho buổi hẹn của ${session.me.name} & $partner (hỗ trợ Online & 1 máy).',
                  style: const TextStyle(color: Color(0xFF5D4C51)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Đấu Online 2 người & Chơi nhanh',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),
          _GameTile(
            icon: Icons.directions_boat_outlined,
            accent: const Color(0xFF2B679B),
            tag: 'Offline 2 người / Online / Bot',
            title: 'Phá tàu (Battleship)',
            description: 'Giữ kéo và xoay 5 con tàu để giấu. Chơi hai người trên một máy, che bàn khi chuyển lượt, bắn từng ô để đánh chìm hạm đội đối phương.',
            onTap: () => context.push('/games/battleship'),
          ),
          const SizedBox(height: 12),
          _GameTile(
            icon: Icons.grid_on_rounded,
            accent: const Color(0xFF2E8555),
            tag: 'Online 2 người / 1 máy',
            title: 'Caro 5 ô (Gomoku)',
            description: 'Đánh X/O theo lượt realtime trên bàn 13×13, đánh dấu nước vừa đi và đường thắng 5 quân.',
            onTap: () => context.push('/games/caro'),
          ),
          const SizedBox(height: 18),
          const Text(
            'Trò nhẹ & Hẹn hò',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),
          _GameTile(
            icon: Icons.restaurant_menu_rounded,
            accent: const Color(0xFFB9751A),
            tag: 'Quay / Rút thẻ • Đồng bộ 2 người',
            title: 'Chọn món đi date',
            description: 'Gợi ý món ăn theo gói Sinh viên hoặc Cao cấp, có thể tự thêm món yêu thích của hai bạn.',
            onTap: () => context.push('/games/food'),
          ),
          const SizedBox(height: 12),
          _GameTile(
            icon: Icons.local_bar_rounded,
            accent: const Color(0xFFBA4D67),
            tag: 'Tìm hiểu / Drink King',
            title: 'Thật hay Thách',
            description: 'Hai chế độ: Tìm hiểu nhau nhẹ nhàng hoặc Drink King nhậu vui cùng hình phạt nhẹ.',
            onTap: () => context.push('/games/truth-or-dare'),
          ),
          const SizedBox(height: 12),
          _GameTile(
            icon: Icons.favorite_rounded,
            accent: const Color(0xFF7B57B8),
            tag: 'Chơi 2 người trên 1 máy',
            title: 'Hiểu ý nhau',
            description: 'Hai người lần lượt chọn bí mật rồi lật kết quả cùng lúc xem độ đồng điệu của cả hai.',
            onTap: () => context.push('/games/couple-sync'),
          ),
        ],
      );
    },
  );
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.icon,
    required this.accent,
    required this.tag,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String tag;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: const BorderSide(color: Color(0xFFEDE1DC)),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: accent, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      color: Color(0xFF716468),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}
