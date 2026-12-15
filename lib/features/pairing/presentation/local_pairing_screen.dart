import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';

class LocalPairingScreen extends ConsumerStatefulWidget {
  const LocalPairingScreen({super.key});
  @override
  ConsumerState<LocalPairingScreen> createState() => _LocalPairingScreenState();
}

class _LocalPairingScreenState extends ConsumerState<LocalPairingScreen> {
  final _code = TextEditingController();
  String? _createdCode;
  bool _busy = false;
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Kết nối người ấy',
    builder: (context, ref, s) {
      final couple = s.activeCouple;
      final now = ref.watch(localNowProvider).add(Duration(days: s.offsetDays));
      final invites = s.invites.where(
        (i) => i.owner == s.selectedId && i.expires.isAfter(now),
      );
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.link, size: 64, color: Color(0xFFBA4D67)),
          const SizedBox(height: 24),
          Text(
            couple == null
                ? 'Một kết nối, hai người'
                : 'Đã kết nối với ${s.nameOf(couple.partnerOf(s.selectedId))}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          const Text(
            'Mỗi hồ sơ chỉ có một cặp đang hoạt động. Muốn ghép người mới, hãy hủy cặp hiện tại.',
          ),
          const SizedBox(height: 24),
          if (couple == null) ...[
            const Text(
              'Tạo mã rồi gửi cho người ấy. Người nhận đăng nhập và nhập mã để chấp nhận. Nếu thử trên cùng máy, hãy đăng xuất và đăng nhập tài khoản còn lại.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      await localAction(context, () async {
                        final code = await ref
                            .read(localSessionProvider.notifier)
                            .createInvite();
                        if (mounted) setState(() => _createdCode = code);
                      });
                      if (mounted) setState(() => _busy = false);
                    },
              child: const Text('Tạo mã mời mới'),
            ),
            if (_createdCode != null || invites.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Mã mời của bạn • có hiệu lực 24 giờ'),
              SelectableText(
                _createdCode ?? invites.first.code,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ],
            const SizedBox(height: 24),
            TextField(
              key: ValueKey(s.selectedId),
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Mã mời từ người ấy',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () async {
                final success = await localAction(
                  context,
                  () =>
                      ref.read(localSessionProvider.notifier).join(_code.text),
                );
                if (success) _code.clear();
              },
              child: const Text('Chấp nhận và ghép cặp'),
            ),
          ] else ...[
            const Text(
              'Tin nhắn và ảnh mới sẽ thuộc cặp này. Khi hủy, cả hai hồ sơ '
              'được trả về độc thân. Lịch sử cũ được giữ local nhưng không hiện trong cặp mới; streak bắt đầu lại.',
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Hủy kết nối?'),
                    content: const Text(
                      'Cả hai trở về độc thân và không còn truy cập cặp cũ trong giao diện.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Giữ kết nối'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Hủy cặp'),
                      ),
                    ],
                  ),
                );
                if (confirm == true && context.mounted) {
                  await localAction(
                    context,
                    () => ref.read(localSessionProvider.notifier).unpair(),
                  );
                }
              },
              icon: const Icon(Icons.link_off),
              label: const Text('Hủy kết nối'),
            ),
          ],
        ],
      );
    },
  );
}
