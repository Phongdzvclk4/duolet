import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kết nối người ấy')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(Icons.link, size: 64, color: Color(0xFFBA4D67)),
        const SizedBox(height: 24),
        Text(
          'Một kết nối, hai người',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        const Text(
          'Tính năng ghép và hủy cặp đang phát triển. '
          'Bản này chưa tạo mã mời hoặc kết nối tài khoản.',
        ),
        const SizedBox(height: 16),
        const Text(
          'Mỗi người chỉ có một cặp đang hoạt động. '
          'Muốn ghép người mới, bạn cần hủy kết nối hiện tại trước.',
        ),
        const SizedBox(height: 24),
        FilledButton.tonal(
          onPressed: () => context.push('/games'),
          child: const Text('Chơi mini-game trong lúc chờ'),
        ),
      ],
    ),
  );
}
