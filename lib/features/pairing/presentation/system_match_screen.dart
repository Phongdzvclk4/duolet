import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../../core/providers/firebase_providers.dart';

class SystemMatchScreen extends ConsumerStatefulWidget {
  const SystemMatchScreen({super.key});
  @override
  ConsumerState<SystemMatchScreen> createState() => _SystemMatchScreenState();
}

class _SystemMatchScreenState extends ConsumerState<SystemMatchScreen> {
  bool _waiting = false, _busy = false;
  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Hệ thống ghép 1-1',
    builder: (context, ref, s) {
      final paired = s.activeCouple != null;
      return ListView(
        padding: const EdgeInsets.all(26),
        children: [
          const Icon(Icons.auto_awesome, size: 72, color: Color(0xFFB9751A)),
          const SizedBox(height: 24),
          Text(
            paired ? 'Hai bạn đã kết nối' : 'Một người mới, một câu chuyện mới',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 18),
          Text(
            paired
                ? 'Bạn đang ghép với ${s.nameOf(s.activeCouple!.partnerOf(s.selectedId))}. Muốn tìm người mới phải hủy cặp hiện tại.'
                : 'Chỉ người tự nguyện tham gia hàng đợi mới được hệ thống ghép. Mỗi người chỉ có một kết nối đang hoạt động.',
          ),
          const SizedBox(height: 24),
          if (!ref.watch(demoModeProvider))
            const Text(
              'Hàng đợi có hiệu lực 5 phút. Giữ màn hình này hoặc quay lại sau để kiểm tra.',
            ),
          if (_waiting && !paired)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Đang chờ người phù hợp…',
                textAlign: TextAlign.center,
              ),
            ),
          if (paired)
            FilledButton(
              onPressed: () => context.push('/chat'),
              child: const Text('Bắt đầu trò chuyện'),
            )
          else
            FilledButton(
              onPressed: _busy || _waiting
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await localAction(
                        context,
                        () => ref
                            .read(localSessionProvider.notifier)
                            .systemMatch(),
                      );
                      if (mounted) {
                        setState(() {
                          _busy = false;
                          _waiting = ok;
                        });
                      }
                    },
              child: Text(_busy ? 'Đang tìm…' : 'Tham gia ghép người lạ'),
            ),
          if (_waiting && !paired)
            TextButton(
              onPressed: () async {
                final ok = await localAction(
                  context,
                  () => ref.read(localSessionProvider.notifier).cancelMatch(),
                );
                if (ok && mounted) setState(() => _waiting = false);
              },
              child: const Text('Rời hàng đợi'),
            ),
          if (ref.watch(demoModeProvider))
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Text(
                'Bản local ghép ngẫu nhiên với một hồ sơ mẫu độc thân trên máy này.',
              ),
            ),
          TextButton(
            onPressed: () => context.push('/pairing'),
            child: const Text('Quản lý kết nối'),
          ),
        ],
      );
    },
  );
}
