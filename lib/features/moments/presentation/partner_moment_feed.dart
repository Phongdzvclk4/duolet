import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import 'local_photo.dart';
import 'location_picker.dart';

/// Build cards lazily; only posts belonging to the current partner/pair appear.
class PartnerMomentFeedSliver extends ConsumerWidget {
  const PartnerMomentFeedSliver({super.key, this.dark = false});
  final bool dark;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(localSessionProvider).asData?.value;
    final couple = s?.activeCouple;
    final posts =
        couple == null
              ? <LocalPost>[]
              : s!.visiblePosts
                    .where(
                      (p) =>
                          p.coupleId == couple.id &&
                          p.owner == couple.partnerOf(s.selectedId) &&
                          p.mediaType == 'image',
                    )
                    .toList()
          ..sort((a, b) => b.created.compareTo(a.created));
    return SliverList.builder(
      itemCount: posts.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Khoảnh khắc của người ấy',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: dark ? Colors.white : null,
                  ),
                ),
                if (posts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      couple == null
                          ? 'Ghép đôi để xem ảnh và gửi lời nhắn cho nhau.'
                          : 'Người ấy chưa đăng ảnh. Khoảnh khắc mới sẽ xuất hiện ở đây.',
                      style: TextStyle(color: dark ? Colors.white70 : null),
                    ),
                  ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          child: PartnerMomentCard(
            key: ValueKey('partner-post-${posts[index - 1].id}'),
            post: posts[index - 1],
          ),
        );
      },
    );
  }
}

class PartnerMomentCard extends ConsumerWidget {
  const PartnerMomentCard({super.key, required this.post});
  final LocalPost post;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(localSessionProvider).requireValue;
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Material(
        color: const Color(0xFF211F20),
        borderRadius: BorderRadius.circular(30),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onTap: () => context.push('/post/${post.id}'),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LocalPhoto(filename: post.filename),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.nameOf(post.owner),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${localDate(demoTime(post.created, 0))} · ${localHour(demoTime(post.created, 0))}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              if (post.caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(post.caption, textAlign: TextAlign.center),
                ),
              if (post.location != null)
                Center(child: MomentLocationChip(location: post.location!)),
              MomentReplyBar(key: ValueKey('reply-bar-${post.id}'), post: post),
            ],
          ),
        ),
      ),
    );
  }
}

class MomentReplyBar extends ConsumerStatefulWidget {
  const MomentReplyBar({super.key, required this.post});
  final LocalPost post;
  @override
  ConsumerState<MomentReplyBar> createState() => _MomentReplyBarState();
}

class _MomentReplyBarState extends ConsumerState<MomentReplyBar> {
  final _reply = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _act(
    Future<void> Function() action, {
    bool reply = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await localAction(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && reply) {
      _reply.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi trả lời vào cuộc trò chuyện.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(localSessionProvider).requireValue;
    final p = widget.post;
    if (p.owner == s.selectedId ||
        p.coupleId == null ||
        p.coupleId != s.activeCouple?.id) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 2,
          children: [
            for (final emoji in ['❤️', '🥰', '😂', '😮', '🥺', '🔥'])
              IconButton(
                tooltip: 'Thả $emoji',
                onPressed: _busy || s.busy
                    ? null
                    : () => _act(
                        () => ref
                            .read(localSessionProvider.notifier)
                            .react(p.id, emoji),
                      ),
                style: IconButton.styleFrom(
                  backgroundColor: p.reactions[s.selectedId] == emoji
                      ? const Color(0xFF964A61)
                      : null,
                ),
                icon: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
          ],
        ),
        TextField(
          key: ValueKey('reply-input-${p.id}'),
          controller: _reply,
          maxLength: 2000,
          minLines: 1,
          maxLines: 3,
          enabled: !_busy && !s.busy,
          decoration: InputDecoration(
            hintText: 'Trả lời ảnh này…',
            counterText: '',
            suffixIcon: IconButton(
              tooltip: 'Gửi trả lời',
              onPressed: _busy || s.busy
                  ? null
                  : () {
                      if (_reply.text.trim().isEmpty) return;
                      _act(
                        () => ref
                            .read(localSessionProvider.notifier)
                            .reply(p.id, _reply.text.trim()),
                        reply: true,
                      );
                    },
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ),
        ),
      ],
    );
  }
}
