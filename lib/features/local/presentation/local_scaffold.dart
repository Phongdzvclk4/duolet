import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../application/local_session_controller.dart';
import '../data/local_store.dart';
import '../models/local_session.dart';

Future<bool> localAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is LocalFailure
                ? error.message
                : 'Không thể lưu dữ liệu trên máy. Hãy thử lại.',
          ),
        ),
      );
    }
    return false;
  }
}

String localDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
String localHour(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

class LocalScaffold extends ConsumerWidget {
  const LocalScaffold({super.key, required this.title, required this.builder});
  final String title;
  final Widget Function(
    BuildContext context,
    WidgetRef ref,
    LocalSession session,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(localSessionProvider);
    final session = data.asData?.value;
    final now = ref.watch(localNowProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: title == 'Gần nhau'
            ? null
            : IconButton(
                tooltip: 'Về trang chủ',
                icon: const Icon(Icons.arrow_back),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/'),
              ),
        actions: [
          if (session != null)
            PopupMenuButton<String>(
              tooltip: 'Đổi hồ sơ local',
              enabled: !session.busy,
              onSelected: (id) => localAction(
                context,
                () => ref.read(localSessionProvider.notifier).switchUser(id),
              ),
              itemBuilder: (_) => demoUsers.entries
                  .map(
                    (e) => PopupMenuItem(
                      value: e.key,
                      child: Text('Dùng hồ sơ ${e.value}'),
                    ),
                  )
                  .toList(),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(demoUsers[session.selectedId]!),
                    const Icon(Icons.swap_horiz),
                  ],
                ),
              ),
            ),
        ],
        bottom: session == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'Local • ${localDate(demoTime(now, session.offsetDays))} (UTC+7)'
                        '${session.offsetDays == 0 ? '' : ' • +${session.offsetDays} ngày thử'}',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    if (session.busy)
                      const LinearProgressIndicator(minHeight: 2)
                    else
                      const SizedBox(height: 2),
                  ],
                ),
              ),
      ),
      body: data.when(
        loading: () => const StatusView(loading: true),
        error: (_, stack) => StatusView(
          title: 'Không thể đọc dữ liệu local',
          message: 'Dữ liệu không bị tự xóa. Kiểm tra bộ nhớ máy và thử lại.',
          onRetry: () => ref.invalidate(localSessionProvider),
        ),
        data: (s) =>
            AbsorbPointer(absorbing: s.busy, child: builder(context, ref, s)),
      ),
    );
  }
}
