import '../../../core/services/platform_media.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/models/local_session.dart';
import 'moment_draft_fields.dart';

import '../../../core/services/photo_export_service.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../data/photobooth.dart';

class PhotoBoothResultArgs {
  const PhotoBoothResultArgs({
    required this.composedPath,
    required this.layout,
    required this.frameId,
    this.sourcePaths = const [],
  });

  final String composedPath;
  final BoothLayout layout;
  final String frameId;
  final List<String> sourcePaths;
}

class PhotoBoothResultScreen extends ConsumerStatefulWidget {
  const PhotoBoothResultScreen({super.key, required this.args});

  final PhotoBoothResultArgs args;

  @override
  ConsumerState<PhotoBoothResultScreen> createState() =>
      _PhotoBoothResultScreenState();
}

class _PhotoBoothResultScreenState
    extends ConsumerState<PhotoBoothResultScreen> {
  late String _photoPath;
  late String _frameId;
  bool _busy = false;
  bool _published = false;
  final _caption = TextEditingController();
  PostLocation? _location;
  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _photoPath = widget.args.composedPath;
    _frameId = widget.args.frameId;
  }

  Future<void> _switchFrame(String newFrameId) async {
    if (_busy || widget.args.sourcePaths.isEmpty || newFrameId == _frameId) {
      return;
    }
    setState(() => _busy = true);
    try {
      final nextPath = await compute(
        composeBoothWithConfig,
        BoothComposeRequest(
          paths: widget.args.sourcePaths,
          layoutIndex: widget.args.layout.index,
          frameId: newFrameId,
        ),
      );
      if (!mounted) return;
      setState(() {
        _frameId = newFrameId;
        _photoPath = nextPath;
        _published = false;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể đổi frame lúc này.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    if (_busy || _published) return;
    setState(() => _busy = true);
    final session = ref.read(localSessionProvider).requireValue;
    final success = await localAction(
      context,
      () => ref
          .read(localSessionProvider.notifier)
          .publish(
            _photoPath,
            session.selectedId,
            session.activeCouple?.id,
            caption: _caption.text.trim(),
            location: _location,
          ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (success) _published = true;
    });
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đăng PhotoBooth lên duolet!')),
      );
    }
  }

  Future<void> _saveToDevice() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final savedLocation = await ref
          .read(photoExportServiceProvider)
          .saveToDevice(_photoPath);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu ảnh vào máy ($savedLocation).')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể lưu ảnh về máy. Hãy thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(photoExportServiceProvider)
          .shareImage(_photoPath, text: 'PhotoBooth từ duolet');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể mở chia sẻ trên thiết bị này.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final frame = boothFrameById(_frameId);
    return LocalScaffold(
      title: 'Ảnh PhotoBooth',
      builder: (context, ref, session) => Column(
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 460),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: mediaImage(
                        _photoPath,
                        fit: BoxFit.contain,
                        errorBuilder: (_, e, s) => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Không thể hiển thị ảnh PhotoBooth.'),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Khung ${widget.args.layout.label} • ${frame.name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (widget.args.sourcePaths.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Đổi nhanh frame khác',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: boothFrames.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final item = boothFrames[index];
                        return ChoiceChip(
                          selected: item.id == _frameId,
                          label: Text(item.name),
                          onSelected: _busy
                              ? null
                              : (_) => _switchFrame(item.id),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _saveToDevice,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Tải về máy'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _share,
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Chia sẻ'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MomentDraftFields(
                  photoPath: _photoPath,
                  caption: _caption,
                  location: _location,
                  busy: _busy || _published,
                  onLocation: (value) => setState(() => _location = value),
                ),
                FilledButton.icon(
                  onPressed: _busy || _published ? null : _publish,
                  icon: Icon(
                    _published ? Icons.check_circle_outline : Icons.send,
                  ),
                  label: Text(_published ? 'Đã đăng lên duolet' : 'Đăng ảnh'),
                ),
                if (_published) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go('/moments'),
                    child: const Text('Xem trong lịch sử ảnh'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
