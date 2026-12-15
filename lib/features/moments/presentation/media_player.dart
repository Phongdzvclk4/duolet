import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';

import '../../../core/providers/backend_providers.dart';
import '../../local/data/local_store.dart';

/// Download through authenticated Storage API each time, never publish a URL.
/// Temporary media is removed when the viewer closes. Export is user initiated.
Future<File> resolveMedia(WidgetRef ref, String filename) async {
  if (!filename.startsWith('supabase:')) {
    return File(await ref.read(localStoreProvider).imagePath(filename));
  }
  final path = filename.substring(9);
  final response = await ref
      .read(supabaseProvider)
      .functions
      .invoke('media-download', body: {'path': path})
      .timeout(const Duration(seconds: 90));
  final bytes = response.data as Uint8List;
  final dir = await getTemporaryDirectory();
  final file = File(
    '${dir.path}/annrh-${const Uuid().v4()}.${path.split('.').last}',
  );
  await file.writeAsBytes(bytes, flush: true);
  return file;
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
      files: [XFile(file.path)],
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
  File? _file;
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
          await file.delete();
        }
        return;
      }
      _file = file;
      final player = VideoPlayerController.file(file);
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
        if (file != null &&
            widget.filename.startsWith('supabase:') &&
            await file.exists()) {
          await file.delete();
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
