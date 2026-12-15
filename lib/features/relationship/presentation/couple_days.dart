import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_keys.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../models/relationship_progress.dart';

final relationshipProgressProvider = Provider<RelationshipProgress?>((ref) {
  final session = ref.watch(localSessionProvider).asData?.value;
  final clock = ref.watch(localNowProvider);
  return session == null
      ? null
      : RelationshipProgress.fromSession(session, clock);
});

class CoupleDaysFooter extends ConsumerWidget {
  const CoupleDaysFooter({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(relationshipProgressProvider);
    if (p == null) return const SizedBox.shrink();
    return InkWell(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bên nhau ${p.days} ngày',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('Từ ngày ${localDate(p.start)}'),
                  const SizedBox(height: 16),
                  for (final m in p.milestones)
                    ListTile(
                      leading: Icon(
                        m.date.isAfter(p.today)
                            ? Icons.favorite_border
                            : Icons.celebration,
                        color: const Color(0xFFB9506B),
                      ),
                      title: Text(m.label),
                      subtitle: Text(localDate(m.date)),
                      trailing: m.date.isAfter(p.today)
                          ? null
                          : const Icon(Icons.check_circle_outline),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.favorite, size: 17, color: Color(0xFFB9506B)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Bên nhau ${p.days} ngày · Từ ${localDate(p.start)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0xFF9C435B)),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.expand_less, size: 16),
          ],
        ),
      ),
    );
  }
}

/// Keep notification presentation outside the changing chat/session subtree.
/// Server receipts deduplicate each milestone independently for both partners.
class RelationshipCelebrations extends ConsumerStatefulWidget {
  const RelationshipCelebrations({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<RelationshipCelebrations> createState() =>
      _RelationshipCelebrationsState();
}

class _RelationshipCelebrationsState
    extends ConsumerState<RelationshipCelebrations> {
  final _shown = <String>{};
  bool _showing = false;
  BuildContext? _dialogContext;
  String? _dialogScope;
  Future<void> _show(RelationshipProgress p) async {
    final context = appNavigatorKey.currentContext;
    final current = ref.read(relationshipProgressProvider);
    if (!mounted ||
        context == null ||
        current?.couple.id != p.couple.id ||
        current?.userId != p.userId) {
      _showing = false;
      return;
    }
    final notices = p.unread
        .where((m) => !_shown.contains(p.receipt(m.id)))
        .toList();
    if (notices.isEmpty) {
      _showing = false;
      return;
    }
    _shown.addAll(notices.map((m) => p.receipt(m.id)));
    _dialogScope = '${p.userId}|${p.couple.id}';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        _dialogContext = dialogContext;
        return AlertDialog(
          icon: const Icon(
            Icons.celebration,
            color: Color(0xFFB9506B),
            size: 44,
          ),
          title: const Text('Chúc mừng hai bạn!'),
          content: Text(
            'Hai bạn đã chạm mốc ${notices.map((m) => m.label).join(', ')} bên nhau.\nChúc hai bạn có thêm thật nhiều kỷ niệm đẹp!',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cùng giữ yêu thương'),
            ),
          ],
        );
      },
    );
    _dialogContext = null;
    _showing = false;
    if (!mounted || !context.mounted) return;
    final latest = ref.read(relationshipProgressProvider);
    if (latest?.couple.id == p.couple.id && latest?.userId == p.userId) {
      await localAction(
        context,
        () => ref
            .read(localSessionProvider.notifier)
            .acknowledgeAnniversaries(notices.map((m) => m.id).toList()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(relationshipProgressProvider);
    final scope = p == null ? null : '${p.userId}|${p.couple.id}';
    final dialog = _dialogContext;
    if (dialog != null && scope != _dialogScope) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (dialog.mounted && ModalRoute.of(dialog)?.isCurrent == true) {
          Navigator.of(dialog).pop();
        }
      });
    }
    if (p != null &&
        !_showing &&
        p.unread.any((m) => !_shown.contains(p.receipt(m.id)))) {
      _showing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(p));
    }
    return widget.child;
  }
}
