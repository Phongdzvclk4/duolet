import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});
  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  Future<void> _queue = Future.value();
  bool _foreground = true;
  bool _starting = true;
  bool _busy = false;
  bool _front = false;
  String? _error;
  String? _photo;
  late final String _actor;
  late final String _couple;

  @override
  void initState() {
    super.initState();
    final session = ref.read(localSessionProvider).requireValue;
    _actor = session.selectedId;
    _couple = session.activeCouple!.id;
    WidgetsBinding.instance.addObserver(this);
    _schedule(_open);
  }

  // Serialize camera init/dispose across permission prompts and app lifecycle.
  void _schedule(Future<void> Function() action) {
    _queue = _queue.then((_) => action()).catchError((
      Object error,
      StackTrace stack,
    ) {
      if (mounted) {
        setState(() {
          _starting = false;
          _error =
              error is CameraException && error.code.startsWith('CameraAccess')
              ? 'Chưa có quyền camera. Cho phép camera trong Cài đặt ứng dụng rồi thử lại.'
              : 'Không thể mở camera. Kiểm tra camera thiết bị hoặc thử lại.';
        });
      }
    });
  }

  Future<void> _open() async {
    if (!mounted || !_foreground || _photo != null || _camera != null) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    final cameras = await availableCameras();
    if (!mounted || !_foreground) return;
    if (cameras.isEmpty) {
      throw CameraException('NoCamera', 'No camera available');
    }
    final wanted = _front
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final description = cameras.firstWhere(
      (c) => c.lensDirection == wanted,
      orElse: () => cameras.first,
    );
    final camera = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    _camera = camera;
    try {
      await camera.initialize();
      if (!mounted || !_foreground) {
        await _close();
        return;
      }
      setState(() => _starting = false);
    } catch (_) {
      await _close();
      rethrow;
    }
  }

  Future<void> _close() async {
    final camera = _camera;
    _camera = null;
    if (camera != null) await camera.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _schedule(_foreground ? _open : _close);
  }

  Future<void> _takePhoto() async {
    final camera = _camera;
    if (_busy || camera == null || !camera.value.isInitialized) return;
    setState(() => _busy = true);
    // Capture shares the same queue as lifecycle operations.
    _schedule(() async {
      try {
        if (_camera != camera || !_foreground) return;
        final file = await camera.takePicture();
        if (!mounted) {
          await _deleteTemp(file.path);
          return;
        }
        setState(() => _photo = file.path);
        await _close();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể chụp ảnh. Hãy thử lại.')),
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  Future<void> _send() async {
    final photo = _photo;
    if (_busy || photo == null) return;
    setState(() => _busy = true);
    final success = await localAction(
      context,
      () => ref
          .read(localSessionProvider.notifier)
          .sendImage(photo, _actor, _couple),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (success) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã gửi khoảnh khắc.')));
      context.canPop() ? context.pop() : context.go('/moments');
    }
  }

  Future<void> _deleteTemp(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      /* Temp cache cleanup only. */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _foreground = false;
    _schedule(_close);
    if (_photo != null) unawaited(_deleteTemp(_photo!));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text('Khoảnh khắc của ${demoUsers[_actor]}')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: _photo != null
                      ? Image.file(
                          File(_photo!),
                          fit: BoxFit.contain,
                          errorBuilder: (_, error, stack) => const Text(
                            'Không thể đọc ảnh vừa chụp. Hãy chụp lại.',
                          ),
                        )
                      : _error != null
                      ? StatusView(
                          title: 'Camera chưa sẵn sàng',
                          message: _error,
                          onRetry: () => _schedule(() async {
                            await _close();
                            await _open();
                          }),
                        )
                      : _starting ||
                            camera == null ||
                            !camera.value.isInitialized
                      ? const CircularProgressIndicator()
                      : AspectRatio(
                          aspectRatio: camera.value.aspectRatio,
                          child: CameraPreview(camera),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Ảnh chỉ được gửi khi bạn bấm Gửi ảnh.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    if (_photo != null)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () {
                                    final previous = _photo!;
                                    setState(() {
                                      _photo = null;
                                      _starting = true;
                                    });
                                    unawaited(_deleteTemp(previous));
                                    _schedule(_open);
                                  },
                            child: const Text('Chụp lại'),
                          ),
                          FilledButton.icon(
                            onPressed: _busy ? null : _send,
                            icon: const Icon(Icons.send),
                            label: const Text('Gửi ảnh'),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            tooltip: 'Đổi camera',
                            onPressed: _busy || _starting
                                ? null
                                : () {
                                    _front = !_front;
                                    _schedule(() async {
                                      await _close();
                                      await _open();
                                    });
                                  },
                            icon: const Icon(Icons.cameraswitch),
                          ),
                          FilledButton.icon(
                            onPressed: _busy || _starting || _error != null
                                ? null
                                : _takePhoto,
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Chụp ảnh'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
