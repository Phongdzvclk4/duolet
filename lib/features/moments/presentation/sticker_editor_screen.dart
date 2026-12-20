import 'dart:async';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/platform_media.dart';
import '../../local/presentation/local_scaffold.dart';
import '../data/sticker_service.dart';

class StickerEditorScreen extends StatefulWidget {
  const StickerEditorScreen({super.key});
  @override
  State<StickerEditorScreen> createState() => _StickerEditorScreenState();
}

class _StickerEditorScreenState extends State<StickerEditorScreen> {
  bool _busy = false, _handedOff = false;
  String? _sticker, _error;
  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? input;
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        requestFullMetadata: false,
      );
      if (photo == null) return;
      input = await stagePickedMedia(photo);
      final next = await StickerService().removeBackground(input);
      if (!mounted) {
        await removeTempMedia(next);
        return;
      }
      final previous = _sticker;
      setState(() => _sticker = next);
      if (previous != null) await removeTempMedia(previous);
    } catch (e) {
      if (mounted) setState(() => _error = backendError(e));
    } finally {
      // Gallery originals belong to the picker/user; delete only our sticker files.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    if (!_handedOff && _sticker != null) unawaited(removeTempMedia(_sticker!));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Tạo sticker · Tách người')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Chọn ảnh có người rõ nét. Xử lý offline trên điện thoại; ảnh chỉ tải lên khi bạn dán vào Canvas.',
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: CustomPaint(
                    painter: const _Checkerboard(),
                    child: SizedBox.expand(
                      child: _busy
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 12),
                                  Text('Đang tách nền…'),
                                ],
                              ),
                            )
                          : _sticker == null
                          ? const Center(
                              child: Icon(Icons.person_outline, size: 100),
                            )
                          : Padding(
                              padding: const EdgeInsets.all(20),
                              child: mediaImage(_sticker!, fit: BoxFit.contain),
                            ),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _sticker == null ? 'Chọn ảnh để tách nền' : 'Chọn ảnh khác',
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy || _sticker == null
                      ? null
                      : () {
                          _handedOff = true;
                          Navigator.pop(context, _sticker);
                        },
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('Dùng sticker này'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Checkerboard extends CustomPainter {
  const _Checkerboard();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF0F0F0),
    );
    final paint = Paint()..color = const Color(0xFFD5D5D5);
    for (var y = 0; y < size.height / 18; y++) {
      for (var x = 0; x < size.width / 18; x++) {
        if ((x + y).isEven) {
          canvas.drawRect(Rect.fromLTWH(x * 18.0, y * 18.0, 18, 18), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
