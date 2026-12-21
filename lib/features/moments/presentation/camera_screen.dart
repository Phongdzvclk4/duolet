import 'dart:async';

import '../../../core/services/platform_media.dart';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/photobooth.dart';
import 'photobooth_result_screen.dart';
import '../../local/models/local_session.dart';
import 'moment_draft_fields.dart';
import 'partner_moment_feed.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({
    super.key,
    this.embedded = false,
    this.active = true,
    this.photobooth = false,
    this.boothLayout = BoothLayout.strip1x4,
    this.boothFrameId = 'basic-cream',
    this.onClose,
  });
  final bool embedded, active, photobooth;
  final BoothLayout boothLayout;
  final String boothFrameId;
  final VoidCallback? onClose;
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
  final _caption = TextEditingController();
  PostLocation? _location;
  late String _actor;
  String? _couple;
  bool _flash = false;
  int _countdown = 0;

  @override
  void initState() {
    super.initState();
    final session = ref.read(localSessionProvider).requireValue;
    _actor = session.selectedId;
    _couple = session.activeCouple?.id;
    WidgetsBinding.instance.addObserver(this);
    _schedule(_open);
  }

  @override
  void didUpdateWidget(covariant CameraScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _schedule(widget.active ? _open : _close);
    }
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
    if (!mounted ||
        !widget.active ||
        !_foreground ||
        _photo != null ||
        _camera != null) {
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    final session = ref.read(localSessionProvider).requireValue;
    _actor = session.selectedId;
    _couple = session.activeCouple?.id;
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
        final files = <String>[];
        late String path;
        var handedOffToResult = false;
        final targetCount = widget.photobooth
            ? widget.boothLayout.photoCount
            : 1;
        try {
          for (var i = 0; i < targetCount; i++) {
            if (widget.photobooth) {
              for (var n = 3; n > 0; n--) {
                if (!mounted || !_foreground || !widget.active) return;
                setState(() => _countdown = n);
                await Future<void>.delayed(const Duration(seconds: 1));
              }
            }
            if (!mounted || !_foreground || !widget.active) return;
            files.add(await stagePickedMedia(await camera.takePicture()));
          }
          path = widget.photobooth
              ? await compute(
                  composeBoothWithConfig,
                  BoothComposeRequest(
                    paths: files,
                    layoutIndex: widget.boothLayout.index,
                    frameId: widget.boothFrameId,
                  ),
                )
              : files.single;
          if (!mounted) {
            await _deleteTemp(path);
            return;
          }
          if (widget.photobooth) {
            handedOffToResult = true;
            await _close();
            if (!mounted) return;
            context.pushReplacement(
              '/photobooth/result',
              extra: PhotoBoothResultArgs(
                composedPath: path,
                layout: widget.boothLayout,
                frameId: widget.boothFrameId,
                sourcePaths: files,
              ),
            );
            return;
          }
        } finally {
          if (widget.photobooth && !handedOffToResult) {
            for (final tempPath in files) {
              await _deleteTemp(tempPath);
            }
          }
          if (mounted) setState(() => _countdown = 0);
        }
        if (!mounted) {
          await _deleteTemp(path);
          return;
        }
        setState(() => _photo = path);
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
          .publish(
            photo,
            _actor,
            _couple,
            caption: _caption.text.trim(),
            location: _location,
          ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (success) {
      if (widget.embedded) {
        setState(() {
          _photo = null;
          _caption.clear();
          _location = null;
          _starting = true;
        });
        unawaited(_deleteTemp(photo));
        await context.push('/moments');
        _schedule(_open);
      } else {
        context.canPop() ? context.pop() : context.go('/moments');
      }
    }
  }

  Future<void> _deleteTemp(String path) async {
    try {
      await removeTempMedia(path);
    } catch (_) {
      /* Temp cache cleanup only. */
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _foreground = false;
    _schedule(_close);
    if (_photo != null) unawaited(_deleteTemp(_photo!));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded && !widget.active) {
      return const ColoredBox(color: Color(0xFF090909));
    }
    final camera = _camera;
    final preview = _photo != null
        ? mediaImage(
            _photo!,
            fit: BoxFit.cover,
            errorBuilder: (_, e, s) =>
                const Center(child: Text('Không thể đọc ảnh. Hãy chụp lại.')),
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
        : _starting || camera == null || !camera.value.isInitialized
        ? const Center(child: CircularProgressIndicator())
        : FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: 600,
              height: 600 / camera.value.aspectRatio,
              child: CameraPreview(camera),
            ),
          );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: ThemeData.dark(useMaterial3: true),
        child: PopScope(
          canPop: !_busy,
          child: Scaffold(
            backgroundColor: const Color(0xFF090909),
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => CustomScrollView(
                  key: const ValueKey('camera-scroll'),
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: box.maxHeight < 560 ? 560 : box.maxHeight,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    tooltip: 'Đóng camera',
                                    onPressed: _busy
                                        ? null
                                        : () {
                                            if (widget.onClose != null) {
                                              widget.onClose!();
                                            } else if (context.canPop()) {
                                              context.pop();
                                            } else {
                                              context.go('/');
                                            }
                                          },
                                    style: IconButton.styleFrom(
                                      backgroundColor: const Color(0xFF282828),
                                    ),
                                    icon: const Icon(Icons.close),
                                  ),
                                  Text(
                                    widget.photobooth ? 'PhotoBooth' : 'duolet',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Bật tắt flash',
                                    onPressed: _busy || _starting
                                        ? null
                                        : () async {
                                            try {
                                              await _camera?.setFlashMode(
                                                _flash
                                                    ? FlashMode.off
                                                    : FlashMode.torch,
                                              );
                                              if (mounted) {
                                                setState(
                                                  () => _flash = !_flash,
                                                );
                                              }
                                            } catch (_) {
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Camera này không hỗ trợ flash.',
                                                        ),
                                                      ),
                                                    );
                                              }
                                            }
                                          },
                                    icon: Icon(
                                      _flash ? Icons.flash_on : Icons.flash_off,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: AspectRatio(
                                    aspectRatio:
                                        widget.photobooth && _photo != null
                                        ? .7
                                        : 1,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(42),
                                      child: ColoredBox(
                                        color: const Color(0xFF1A1919),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            preview,
                                            if (_countdown > 0)
                                              Center(
                                                child: Text(
                                                  '$_countdown',
                                                  style: const TextStyle(
                                                    fontSize: 80,
                                                    fontWeight: FontWeight.bold,
                                                    shadows: [
                                                      Shadow(blurRadius: 10),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_busy && _countdown == 0)
                              const LinearProgressIndicator(),
                            if (_photo == null) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  IconButton(
                                    tooltip: 'Lịch sử ảnh',
                                    onPressed: _busy
                                        ? null
                                        : () => context.push('/moments'),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                    ),
                                  ),
                                  Semantics(
                                    label: 'Chụp ảnh',
                                    button: true,
                                    child: IconButton(
                                      tooltip: 'Chụp ảnh',
                                      onPressed:
                                          _busy || _starting || _error != null
                                          ? null
                                          : _takePhoto,
                                      icon: Container(
                                        width: 74,
                                        height: 74,
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: const DecoratedBox(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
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
                                    icon: const Icon(
                                      Icons.cameraswitch_outlined,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => context.push('/moments'),
                                icon: const Icon(Icons.history),
                                label: const Text('Lịch sử'),
                              ),
                              if (widget.photobooth)
                                Text(
                                  '${widget.boothLayout.photoCount} ảnh liên tiếp · 3 giây mỗi ảnh',
                                  style: const TextStyle(color: Colors.white60),
                                ),
                            ] else ...[
                              MomentDraftFields(
                                photoPath: _photo,
                                caption: _caption,
                                location: _location,
                                busy: _busy,
                                onLocation: (value) =>
                                    setState(() => _location = value),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () {
                                              final path = _photo!;
                                              setState(() {
                                                _photo = null;
                                                _caption.clear();
                                                _location = null;
                                                _starting = true;
                                              });
                                              unawaited(_deleteTemp(path));
                                              _schedule(_open);
                                            },
                                      child: const Text('Chụp lại'),
                                    ),
                                    FilledButton(
                                      onPressed: _busy ? null : _send,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFFF7D594,
                                        ),
                                        foregroundColor: Colors.black,
                                      ),
                                      child: Text(
                                        _busy ? 'Đang đăng…' : 'Đăng ảnh',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(height: widget.embedded ? 100 : 20),
                          ],
                        ),
                      ),
                    ),
                    if (!widget.photobooth && _photo == null)
                      const PartnerMomentFeedSliver(dark: true),
                    const SliverToBoxAdapter(child: SizedBox(height: 120)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
