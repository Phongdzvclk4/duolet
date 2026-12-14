import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../moments/presentation/local_photo.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  String? _draftUser;
  String? _draftCouple;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final success = await localAction(
      context,
      () => ref.read(localSessionProvider.notifier).sendText(_text.text),
    );
    if (success && mounted) _text.clear();
  }

  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Trò chuyện',
    builder: (context, ref, s) {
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
              'Bạn là ${demoUsers[s.selectedId]} • '
              'đổi hồ sơ ở góc trên để trả lời. Tin nhắn lưu trên máy.',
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
                                demoUsers[e.sender]!,
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              const SizedBox(height: 6),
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
                    onPressed: _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}
