import 'package:material_ui/material_ui.dart';

import '../../local/models/local_session.dart';
import '../data/caption_suggestions.dart';
import 'location_picker.dart';

class MomentDraftFields extends StatelessWidget {
  const MomentDraftFields({
    super.key,
    required this.caption,
    required this.location,
    required this.onLocation,
    this.busy = false,
    this.photoPath,
  });
  final TextEditingController caption;
  final PostLocation? location;
  final ValueChanged<PostLocation?> onLocation;
  final bool busy;
  final String? photoPath;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        ValueListenableBuilder(
          valueListenable: caption,
          builder: (context, value, _) => OutlinedButton.icon(
            icon: const Icon(Icons.edit_outlined),
            label: Text(
              value.text.isEmpty ? 'Thêm caption' : value.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: busy
                ? null
                : () async {
                    final result = await showDialog<String>(
                      context: context,
                      builder: (_) => _CaptionDialog(
                        initial: caption.text,
                        photoPath: photoPath,
                      ),
                    );
                    if (result != null && context.mounted) {
                      caption.text = result;
                    }
                  },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.location_on_outlined),
                label: Text(
                  location?.label ?? 'Thêm vị trí',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: busy
                    ? null
                    : () async {
                        final result = await pickMomentLocation(
                          context,
                          location,
                        );
                        if (result != null && context.mounted) {
                          onLocation(result);
                        }
                      },
              ),
            ),
            if (location != null)
              IconButton(
                tooltip: 'Bỏ vị trí',
                onPressed: busy ? null : () => onLocation(null),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ],
    ),
  );
}

class _CaptionDialog extends StatefulWidget {
  const _CaptionDialog({required this.initial, this.photoPath});
  final String initial;
  final String? photoPath;
  @override
  State<_CaptionDialog> createState() => _CaptionDialogState();
}

class _CaptionDialogState extends State<_CaptionDialog> {
  late final _input = TextEditingController(text: widget.initial);
  Future<List<String>>? _suggestions;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Caption của bạn'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('moment-caption'),
          controller: _input,
          autofocus: true,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Kể một chút về khoảnh khắc này…',
          ),
        ),
        if (widget.photoPath != null && supportsCaptionSuggestions)
          TextButton.icon(
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('Gợi ý theo ảnh'),
            onPressed: _suggestions == null
                ? () => setState(
                    () =>
                        _suggestions = suggestPhotoCaptions(widget.photoPath!),
                  )
                : null,
          ),
        if (_suggestions != null)
          FutureBuilder<List<String>>(
            future: _suggestions,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(
                    () =>
                        _suggestions = suggestPhotoCaptions(widget.photoPath!),
                  ),
                  child: const Text('Thử lại gợi ý'),
                );
              }
              final suggestions = snapshot.data ?? [];
              if (suggestions.isEmpty) {
                return const Text('Chưa có gợi ý phù hợp với ảnh này.');
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final suggestion in suggestions)
                    TextButton(
                      onPressed: () => _input.text = suggestion,
                      child: Text(suggestion, textAlign: TextAlign.start),
                    ),
                ],
              );
            },
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _input.text.trim()),
        child: const Text('Lưu'),
      ),
    ],
  );
}
