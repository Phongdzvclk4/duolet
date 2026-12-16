import '../../../core/services/platform_media.dart';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../core/providers/backend_providers.dart';
import '../../local/data/local_store.dart';

/// Download through authenticated Storage API each time, never publish a URL.
/// Temporary media is removed when the viewer closes. Export is user initiated.
Future<String> resolveMedia(WidgetRef ref, String filename) async {
  if (!filename.startsWith('supabase:')) {
    return ref.read(localStoreProvider).imagePath(filename);
  }
  final path = filename.substring(9);
  final response = await ref
      .read(supabaseProvider)
      .functions
      .invoke('media-download', body: {'path': path})
      .timeout(const Duration(seconds: 90));
  final bytes = response.data as Uint8List;
  return writeTempMediaSync(bytes, extension: path.split('.').last);
}

Future<void> shareMoment(
  BuildContext context,
  WidgetRef ref,
  String filename,
) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final file = await resolveMedia(ref, filename);
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          await readMediaBytes(file),
          mimeType: filename.endsWith('.mp4')
              ? 'video/mp4'
              : filename.endsWith('.mov')
              ? 'video/quicktime'
              : 'image/jpeg',
        ),
      ],
      fileNameOverrides: ['duolet.${mediaExtension(file)}'],
      title: 'Khoảnh khắc duolet',
      sharePositionOrigin: origin,
    ),
  );
  // Share targets can read after the sheet closes; keep the OS temporary copy.
}

class MomentVideo extends ConsumerStatefulWidget {
  const MomentVideo({super.key, required this.filename});
  final String filename;
  @override
  ConsumerState<MomentVideo> createState() => _MomentVideoState();
}

class _MomentVideoState extends ConsumerState<MomentVideo> {
  VideoPlayerController? _player;
  String? _file;
  Object? _error;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    setState(() => _error = null);
    try {
      final file = await resolveMedia(ref, widget.filename);
      if (!mounted || gen != _generation) {
        if (widget.filename.startsWith('supabase:')) {
          await removeTempMedia(file);
        }
        return;
      }
      _file = file;
      final player = mediaVideoController(file);
      _player = player;
      await player.initialize();
      if (mounted && gen == _generation) setState(() {});
    } catch (error) {
      if (mounted && gen == _generation) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _generation++;
    final player = _player, file = _file;
    if (player != null) {
      player.dispose().then((_) async {
        if (file != null && widget.filename.startsWith('supabase:')) {
          await removeTempMedia(file);
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: TextButton(onPressed: _load, child: const Text('Tải lại video')),
      );
    }
    final player = _player;
    if (player == null || !player.value.isInitialized) {
      return const SizedBox(
        height: 300,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      children: [
        AspectRatio(
          aspectRatio: player.value.aspectRatio,
          child: VideoPlayer(player),
        ),
        VideoProgressIndicator(player, allowScrubbing: true),
        IconButton(
          onPressed: () async {
            if (player.value.isPlaying) {
              await player.pause();
            } else {
              await player.play();
            }
            if (mounted) setState(() {});
          },
          icon: Icon(
            player.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
          ),
        ),
      ],
    );
  }
}
