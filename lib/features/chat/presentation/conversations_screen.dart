import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';

class ConversationsScreen extends StatelessWidget {
  const ConversationsScreen({super.key});
  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Trò chuyện',
    builder: (context, ref, s) {
      final couple = s.activeCouple;
      if (couple == null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chat_bubble_outline, size: 60),
                const SizedBox(height: 20),
                const Text(
                  'Chỉ trò chuyện với người bạn đang ghép hoặc được hệ thống ghép.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.push('/pairing'),
                  child: const Text('Ghép bằng mã mời'),
                ),
                TextButton(
                  onPressed: () => context.push('/match'),
                  child: const Text('Để hệ thống ghép người lạ'),
                ),
              ],
            ),
          ),
        );
      }
      final name = s.nameOf(couple.partnerOf(s.selectedId));
      final last = s.visibleEvents.lastOrNull;
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Kết nối hiện tại',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFFF1DFC7),
              child: Text(name.substring(0, 1)),
            ),
            title: Text(
              name,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              last == null
                  ? 'Chưa có tin nhắn. Gửi lời chào nhé!'
                  : last.kind == 'image'
                  ? 'Đã gửi một khoảnh khắc'
                  : last.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/chat'),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              couple.systemMatched
                  ? 'Được hệ thống ghép 1-1'
                  : 'Người bạn đã chấp nhận ghép cặp',
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        ],
      );
    },
  );
}
