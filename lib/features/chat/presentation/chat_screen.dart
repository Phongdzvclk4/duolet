import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../moments/presentation/local_photo.dart';
import '../../relationship/presentation/couple_days.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.embedded = false, this.onBack});

  final bool embedded;
  final VoidCallback? onBack;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  String? _draftUser;
  String? _draftCouple;
  bool _sending = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    final success = await localAction(
      context,
      () => ref.read(localSessionProvider.notifier).sendText(_text.text),
    );
    if (success && mounted) _text.clear();
    if (mounted) setState(() => _sending = false);
  }

  Widget _buildConversation(
    BuildContext context,
    WidgetRef ref,
    LocalSession s,
  ) {
    if (s.activeCouple == null) {
      return const Center(
        child: Text('Kết nối đã kết thúc. Hãy ghép cặp để trò chuyện.'),
      );
    }
    if (_draftUser != s.selectedId || _draftCouple != s.activeCouple?.id) {
      _text.clear();
      _draftUser = s.selectedId;
      _draftCouple = s.activeCouple?.id;
    }
    final events = s.visibleEvents.reversed.toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Riêng tư với ${s.nameOf(s.activeCouple!.partnerOf(s.selectedId))}',
          ),
        ),
        Expanded(
          child: events.isEmpty
              ? const Center(
                  child: Text('Chưa có tin nhắn. Gửi lời chào đầu tiên nhé!'),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final e = events[index];
                    final mine = e.sender == s.selectedId;
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(maxWidth: 300),
                        decoration: BoxDecoration(
                          color: mine
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.nameOf(e.sender),
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 6),
                            if (e.replyToPost != null)
                              InkWell(
                                onTap: () =>
                                    context.push('/post/${e.replyToPost}'),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: .05),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    '↪ Đã trả lời một khoảnh khắc',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ),
                            if (e.kind == 'image')
                              LocalPhoto(filename: e.content)
                            else
                              SelectableText(e.content),
                            const SizedBox(height: 6),
                            Text(
                              '${localDate(demoTime(e.sentAt, 0))} ${localHour(demoTime(e.sentAt, 0))}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const CoupleDaysFooter(),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Chụp ảnh gửi',
                  onPressed: () => context.push('/camera'),
                  icon: const Icon(Icons.camera_alt_outlined),
                ),
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Nhắn điều gì đó…',
                      counterText: '',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                IconButton(
                  tooltip: 'Gửi tin nhắn',
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.embedded) {
      return LocalScaffold(title: 'Trò chuyện', builder: _buildConversation);
    }
    final session = ref.watch(localSessionProvider).asData?.value;
    if (session == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final partnerName = session.activeCouple == null
        ? 'Trò chuyện'
        : session.nameOf(session.activeCouple!.partnerOf(session.selectedId));
    return ColoredBox(
      color: const Color(0xFFFFF8F5),
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Về trang chủ',
                    onPressed: widget.onBack ?? () => context.go('/'),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  CircleAvatar(
                    backgroundColor: const Color(0xFFF4E8D1),
                    child: Text(
                      partnerName.substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: Color(0xFFBB7729)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      partnerName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quản lý ghép đôi',
                    onPressed: () => context.push('/pairing'),
                    icon: const Icon(Icons.favorite_border),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AbsorbPointer(
              absorbing: session.busy,
              child: _buildConversation(context, ref, session),
            ),
          ),
        ],
      ),
    );
  }
}
