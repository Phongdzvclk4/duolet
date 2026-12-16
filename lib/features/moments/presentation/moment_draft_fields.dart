import 'package:material_ui/material_ui.dart';

import '../../local/models/local_session.dart';
import 'location_picker.dart';

class MomentDraftFields extends StatelessWidget {
  const MomentDraftFields({
    super.key,
    required this.caption,
    required this.location,
    required this.onLocation,
    this.busy = false,
  });
  final TextEditingController caption;
  final PostLocation? location;
  final ValueChanged<PostLocation?> onLocation;
  final bool busy;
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
                      builder: (_) => _CaptionDialog(initial: caption.text),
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
  const _CaptionDialog({required this.initial});
  final String initial;
  @override
  State<_CaptionDialog> createState() => _CaptionDialogState();
}

class _CaptionDialogState extends State<_CaptionDialog> {
  late final _input = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Caption của bạn'),
    content: TextField(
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
