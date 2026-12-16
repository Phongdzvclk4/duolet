import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../local/models/local_session.dart';
import 'local_photo.dart';
import 'media_player.dart';
import 'location_picker.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _reply = TextEditingController();
  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Khoảnh khắc',
    builder: (context, ref, s) {
      final p = s.visiblePosts.where((p) => p.id == widget.id).firstOrNull;
      if (p == null) {
        return const Center(
          child: Text('Ảnh không tồn tại hoặc bạn không còn quyền xem.'),
        );
      }
      final canReply =
          p.owner != s.selectedId &&
          s.activeCouple?.id == p.coupleId &&
          p.coupleId != null;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: p.mediaType == 'video'
                ? MomentVideo(key: ValueKey(p.id), filename: p.filename)
                : LocalPhoto(
                    filename: p.filename,
                    height: 420,
                    fit: BoxFit.contain,
                  ),
          ),
          const SizedBox(height: 16),
          if (!p.filename.startsWith('cloud:'))
            OutlinedButton.icon(
              onPressed: () => localAction(
                context,
                () => shareMoment(context, ref, p.filename),
              ),
              icon: const Icon(Icons.ios_share),
              label: const Text('Chia sẻ ảnh/video…'),
            ),
          Text(
            s.nameOf(p.owner),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(
            '${localDate(demoTime(p.created, 0))} • ${localHour(demoTime(p.created, 0))}',
            textAlign: TextAlign.center,
          ),
          if (p.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(p.caption, textAlign: TextAlign.center),
            ),
          if (p.location != null)
            Center(child: MomentLocationChip(location: p.location!)),
          const SizedBox(height: 16),
          if (p.reactions.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: p.reactions.entries
                  .map(
                    (e) => Chip(label: Text('${e.value} ${s.nameOf(e.key)}')),
                  )
                  .toList(),
            ),
          if (canReply) ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: ['❤️', '🥰', '😂', '😮', '🥺', '🔥']
                  .map(
                    (emoji) => IconButton(
                      tooltip: 'Thả $emoji',
                      onPressed: s.busy
                          ? null
                          : () => localAction(
                              context,
                              () => ref
                                  .read(localSessionProvider.notifier)
                                  .react(p.id, emoji),
                            ),
                      style: IconButton.styleFrom(
                        backgroundColor: p.reactions[s.selectedId] == emoji
                            ? const Color(0xFFF6C5CE)
                            : null,
                      ),
                      icon: Text(emoji, style: const TextStyle(fontSize: 27)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _reply,
              maxLength: 2000,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                hintText: 'Trả lời khoảnh khắc này…',
              ),
            ),
            FilledButton.icon(
              onPressed: s.busy
                  ? null
                  : () async {
                      final ok = await localAction(
                        context,
                        () => ref
                            .read(localSessionProvider.notifier)
                            .reply(p.id, _reply.text),
                      );
                      if (ok && context.mounted) {
                        _reply.clear();
                        context.push('/chat');
                      }
                    },
              icon: const Icon(Icons.send),
              label: const Text('Gửi trả lời vào chat'),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Cảm xúc và trả lời dành cho người đang ghép.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      );
    },
  );
}
