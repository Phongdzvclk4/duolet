import '../../../core/services/platform_media.dart';

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_view.dart';
import '../../local/application/local_session_controller.dart';
import '../application/pinboard_controller.dart';
import '../models/pinboard_item.dart';
import 'local_photo.dart';
import '../data/sticker_service.dart';
import 'sticker_editor_screen.dart';

class PhotoSpaceScreen extends ConsumerStatefulWidget {
  const PhotoSpaceScreen({super.key});

  @override
  ConsumerState<PhotoSpaceScreen> createState() => _PhotoSpaceScreenState();
}

class _PhotoSpaceScreenState extends ConsumerState<PhotoSpaceScreen> {
  static const _canvasSize = pinboardExtent;
  static const _cardWidth = 172.0;
  static const _cardHeight = 204.0;

  static const _themes = [
    (bg: Color(0xFF0E0E10), dot: Color(0xFF28282D), dark: true),
    (bg: Color(0xFFF5ECE3), dot: Color(0xFFD6C5B6), dark: false),
    (bg: Color(0xFF1D1319), dot: Color(0xFF442C39), dark: true),
  ];

  late final TransformationController _transform;
  final GlobalKey _trashKey = GlobalKey();

  int _themeIndex = 0;
  String? _pendingImagePath;
  bool _pendingIsSticker = false;
  PinboardScope? _stickerScope;
  String? _selectedId;
  String? _draggingId;
  bool _overTrash = false;
  bool _zoomed = false;
  final _optimistic = <String, (PinboardItem, int?)>{};

  Offset? _liveOffset;
  double? _liveScale;
  double? _liveRotation;

  double _gestureStartScale = 1.0;
  double _gestureStartRotation = 0.0;
  Offset _dragStartItemOffset = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transform = TransformationController(
      Matrix4.translationValues(-820, -760, 0),
    )..addListener(_updateZoom);
  }

  void _updateZoom() {
    final zoomed =
        _transform.value.getMaxScaleOnAxis() >= (_zoomed ? 1.35 : 1.55);
    if (zoomed != _zoomed && mounted) setState(() => _zoomed = zoomed);
  }

  Future<void> _saveTransform(PinboardItem next) async {
    if (ref.read(pinboardControllerProvider).isLoading) return;
    setState(() => _optimistic[next.id] = (next, null));
    final revision = await ref
        .read(pinboardControllerProvider.notifier)
        .updateTransform(
          itemId: next.id,
          x: next.x,
          y: next.y,
          scale: next.scale,
          rotation: next.rotation,
        );
    if (!mounted || !identical(_optimistic[next.id]?.$1, next)) return;
    final current = ref
        .read(pinboardItemsProvider)
        .asData
        ?.value
        .where((item) => item.id == next.id)
        .firstOrNull;
    setState(() {
      if (revision == null ||
          (current != null && current.revision >= revision)) {
        _optimistic.remove(next.id);
      } else {
        _optimistic[next.id] = (next, revision);
      }
    });
  }

  Widget _pinImage(String ref, {BoxFit fit = BoxFit.cover}) {
    if (ref.startsWith('cloud:') || ref.startsWith('supabase:')) {
      return LocalPhoto(
        filename: ref,
        height: double.infinity,
        fit: fit,
        radius: 0,
      );
    }
    return mediaImage(
      ref,
      width: double.infinity,
      height: double.infinity,
      fit: fit,
      errorBuilder: (_, _, _) =>
          const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }

  Widget _canvasPhoto(PinboardItem item, String imageRef) {
    final thumbnail = item.thumbnailRef;
    if (thumbnail == null ||
        thumbnail == imageRef ||
        (!imageRef.startsWith('supabase:') && !imageRef.startsWith('cloud:'))) {
      return _pinImage(imageRef);
    }
    return Consumer(
      builder: (context, ref, child) {
        final hd = ref.watch(cloudPhotoProvider(imageRef));
        return hd.hasValue ? _pinImage(imageRef) : child!;
      },
      child: _pinImage(thumbnail),
    );
  }

  void _openPhoto(PinboardItem item) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: _pinImage(item.imageRef, fit: BoxFit.contain),
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Đóng ảnh',
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (_pendingIsSticker && _pendingImagePath != null) {
      removeTempMedia(_pendingImagePath!);
    }
    _transform.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (!mounted || photo == null) return;
      final pickedPath = await stagePickedMedia(photo);
      if (!mounted) return;
      if (_pendingIsSticker && _pendingImagePath != null) {
        await removeTempMedia(_pendingImagePath!);
      }
      if (!mounted) return;
      setState(() {
        _pendingImagePath = pickedPath;
        _pendingIsSticker = false;
        _stickerScope = null;
        _selectedId = null;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể mở thư viện ảnh.')),
        );
      }
    }
  }

  Future<void> _pinAt(Offset canvasPosition) async {
    final pending = _pendingImagePath;
    if (pending == null) return;
    final sticker = _pendingIsSticker;
    if (sticker && _stickerScope != ref.read(pinboardScopeProvider)) {
      setState(() {
        _pendingImagePath = null;
        _pendingIsSticker = false;
        _stickerScope = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không gian ảnh đã thay đổi. Hãy tạo lại sticker.'),
        ),
      );
      await removeTempMedia(pending);
      return;
    }
    final clampedX = canvasPosition.dx.clamp(120.0, _canvasSize - 120.0);
    final clampedY = canvasPosition.dy.clamp(120.0, _canvasSize - 120.0);
    setState(() => _pendingImagePath = null);
    final ok = await ref
        .read(pinboardControllerProvider.notifier)
        .addPinnedPhoto(
          localImagePath: pending,
          x: clampedX,
          y: clampedY,
          isSticker: sticker,
        );
    if (!ok && mounted) {
      setState(() => _pendingImagePath = pending);
    } else if (sticker) {
      await removeTempMedia(pending);
    }
  }

  Future<void> _createSticker() async {
    final scope = ref.read(pinboardScopeProvider);
    if (scope == null) return;
    if (!supportsOfflineStickers) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tạo sticker offline cần bản cài Android/iOS. Web vẫn xem và di chuyển sticker được.',
          ),
        ),
      );
      return;
    }
    final path = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const StickerEditorScreen()),
    );
    if (path == null) return;
    if (!mounted) {
      await removeTempMedia(path);
      return;
    }
    if (_pendingIsSticker && _pendingImagePath != null) {
      await removeTempMedia(_pendingImagePath!);
    }
    if (!mounted) {
      await removeTempMedia(path);
      return;
    }
    setState(() {
      _pendingImagePath = path;
      _pendingIsSticker = true;
      _stickerScope = scope;
      _selectedId = null;
    });
  }

  bool _isPointOverTrash(Offset globalPosition) {
    final renderBox =
        _trashKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return false;
    final topLeft = renderBox.localToGlobal(Offset.zero);
    final rect = (topLeft & renderBox.size).inflate(18);
    return rect.contains(globalPosition);
  }

  void _showGuide() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF1E1E22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Hướng dẫn thao tác',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                const _GuideRow(
                  icon: Icons.map_outlined,
                  iconColor: Color(0xFF6BB7FF),
                  title: 'Di chuyển bản đồ',
                  body: 'Dùng 1 ngón tay vuốt để xê dịch. Dùng 2 ngón tay chụm lại để phóng to hoặc thu nhỏ góc nhìn.',
                ),
                const SizedBox(height: 14),
                const _GuideRow(
                  icon: Icons.push_pin_rounded,
                  iconColor: Color(0xFFFF6B7A),
                  title: 'Thêm & Ghim ảnh',
                  body: 'Bấm nút Thêm Ảnh ở giữa dưới để chọn hình. Sau đó Tap 2 lần vào vị trí bất kỳ trên bản đồ để ghim xuống.',
                ),
                const SizedBox(height: 14),
                const _GuideRow(
                  icon: Icons.touch_app_rounded,
                  iconColor: Color(0xFFFFCA5C),
                  title: 'Chọn ảnh',
                  body: 'Nhấn 1 lần vào ảnh để chọn (viền màu). Nhấn lại để bỏ chọn, hoặc nhấn vào nền trống để bỏ chọn.',
                ),
                const SizedBox(height: 14),
                const _GuideRow(
                  icon: Icons.pan_tool_rounded,
                  iconColor: Color(0xFFFFB84D),
                  title: 'Di chuyển ảnh',
                  body: 'Giữ chặt ảnh khoảng nửa giây để nhấc lên, sau đó kéo thả đến vị trí mới. Kéo vào thùng rác ở góc phải dưới để xoá.',
                ),
                const SizedBox(height: 14),
                const _GuideRow(
                  icon: Icons.autorenew_rounded,
                  iconColor: Color(0xFF7BE0AD),
                  title: 'Xoay & Phóng to',
                  body: 'Nhấn chọn ảnh trước. Sau đó dùng 2 ngón tay để xoay hoặc chụm để phóng to/thu nhỏ ảnh đó.',
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF3E8BFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Đã hiểu',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pinboardScopeProvider, (previous, next) {
      if (previous != next) setState(_optimistic.clear);
    });
    ref.listen(pinboardItemsProvider, (_, next) {
      final items = next.asData?.value;
      if (items == null || _optimistic.isEmpty) return;
      final revisions = {for (final item in items) item.id: item.revision};
      setState(
        () => _optimistic.removeWhere(
          (id, pending) =>
              pending.$2 != null &&
              (revisions[id] == null || revisions[id]! >= pending.$2!),
        ),
      );
    });
    ref.listen<AsyncValue<void>>(pinboardControllerProvider, (_, next) {
      if (next.hasError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể đồng bộ ảnh: ${next.error}')),
        );
      }
    });

    final session = ref.watch(localSessionProvider).asData?.value;
    final itemsAsync = ref.watch(pinboardItemsProvider);
    final mutating = ref.watch(pinboardControllerProvider).isLoading;
    final palette = _themes[_themeIndex];
    final partnerName = session?.activeCouple == null
        ? 'Bạn bè'
        : '${session!.me.name} & ${session.nameOf(session.activeCouple!.partnerOf(session.selectedId))}';

    return Scaffold(
      backgroundColor: palette.bg,
      body: Stack(
        children: [
          itemsAsync.when(
            loading: () => const StatusView(loading: true),
            error: (err, _) => StatusView(
              title: 'Không thể tải Không gian ảnh',
              message: '$err',
              onRetry: () => ref.invalidate(pinboardItemsProvider),
            ),
            data: (items) {
              final lockCanvas = _selectedId != null || _draggingId != null;
              return InteractiveViewer(
                transformationController: _transform,
                constrained: false,
                panEnabled: !lockCanvas,
                scaleEnabled: !lockCanvas,
                minScale: 0.25,
                maxScale: 3.5,
                boundaryMargin: const EdgeInsets.all(600),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (_selectedId != null) {
                      setState(() => _selectedId = null);
                    }
                  },
                  onDoubleTapDown: (details) => _pinAt(details.localPosition),
                  onDoubleTap: () {},
                  child: SizedBox(
                    width: _canvasSize,
                    height: _canvasSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _DotGridPainter(palette.dot),
                          ),
                        ),
                        if (items.isEmpty && _pendingImagePath == null)
                          Positioned(
                            left: _canvasSize / 2 - 170,
                            top: _canvasSize / 2 - 60,
                            width: 340,
                            child: Column(
                              children: [
                                Icon(
                                  Icons.push_pin_outlined,
                                  size: 46,
                                  color: palette.dark
                                      ? Colors.white54
                                      : Colors.black45,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Chưa có ảnh ghim nào.\nBấm "Thêm Ảnh" ở giữa dưới rồi tap 2 lần để ghim.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.dark
                                        ? Colors.white70
                                        : Colors.black54,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        for (final item in items.where(
                          (item) => !item.isSticker,
                        ))
                          _buildPinCard(item),
                        for (final item in items.where(
                          (item) => item.isSticker,
                        ))
                          _buildPinCard(item),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(
                children: [
                  _CirclePillButton(
                    icon: Icons.keyboard_arrow_down_rounded,
                    tooltip: 'Về trang chủ',
                    dark: palette.dark,
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (palette.dark
                                  ? const Color(0xFF1F1F23)
                                  : Colors.white)
                              .withValues(alpha: .9),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: palette.dark ? Colors.white12 : Colors.black12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.group_outlined,
                          size: 16,
                          color: palette.dark ? Colors.white70 : Colors.black87,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          partnerName,
                          style: TextStyle(
                            color: palette.dark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _CirclePillButton(
                    icon: Icons.center_focus_strong,
                    tooltip: 'Về giữa bản đồ',
                    dark: palette.dark,
                    onTap: () => _transform.value = Matrix4.translationValues(
                      -820,
                      -760,
                      0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_pendingImagePath != null)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64,
              left: 20,
              right: 20,
              child: Center(
                child: Material(
                  color: const Color(0xFF3E8BFF),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.push_pin_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _pendingIsSticker
                                ? 'Chạm ảnh để dán đè hoặc chạm đúp vào chỗ trống'
                                : 'Chạm đúp vào vị trí muốn ghim ảnh',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            if (_pendingIsSticker &&
                                _pendingImagePath != null) {
                              removeTempMedia(_pendingImagePath!);
                            }
                            setState(() {
                              _pendingImagePath = null;
                              _pendingIsSticker = false;
                              _stickerScope = null;
                            });
                          },
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_draggingId != null)
            Positioned(
              bottom: MediaQuery.paddingOf(context).bottom + 94,
              right: 22,
              child: AnimatedScale(
                scale: _overTrash ? 1.18 : 1.0,
                duration: const Duration(milliseconds: 140),
                child: Container(
                  key: _trashKey,
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _overTrash
                        ? const Color(0xFFE53935)
                        : const Color(0xFF2B2B30),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 14),
                    ],
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ),
          Positioned(
            left: 18,
            right: 18,
            bottom: MediaQuery.paddingOf(context).bottom + 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _CirclePillButton(
                  icon: Icons.palette_outlined,
                  tooltip: 'Đổi màu nền',
                  dark: palette.dark,
                  onTap: () => setState(
                    () => _themeIndex = (_themeIndex + 1) % _themes.length,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: mutating ? null : _pickImage,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.dark
                            ? const Color(0xFF3E3E44)
                            : Colors.white,
                        foregroundColor: palette.dark
                            ? Colors.white
                            : Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text(
                        'Thêm Ảnh',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: mutating ? null : _createSticker,
                      icon: Icon(
                        Icons.auto_fix_high,
                        color: palette.dark ? Colors.white : Colors.black,
                      ),
                      label: Text(
                        'Tạo sticker',
                        style: TextStyle(
                          color: palette.dark ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
                _CirclePillButton(
                  icon: Icons.help_outline_rounded,
                  tooltip: 'Hướng dẫn thao tác',
                  dark: palette.dark,
                  onTap: _showGuide,
                ),
              ],
            ),
          ),
          if (mutating)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(child: LinearProgressIndicator(minHeight: 2)),
            ),
        ],
      ),
    );
  }

  Widget _buildPinCard(PinboardItem saved) {
    final item = _optimistic[saved.id]?.$1 ?? saved;
    final isSelected = _selectedId == item.id;
    final isDragging = _draggingId == item.id;
    final canEdit = !ref.read(pinboardControllerProvider).isLoading;

    final offset = isDragging && _liveOffset != null
        ? _liveOffset!
        : Offset(item.x, item.y);
    final scale = (isSelected && _liveScale != null ? _liveScale! : item.scale)
        .clamp(0.4, 3.0);
    final rotation = isSelected && _liveRotation != null
        ? _liveRotation!
        : item.rotation;
    final imageRef = (_zoomed || scale >= 1.55)
        ? item.imageRef
        : item.thumbnailRef ?? item.imageRef;
    final color = item.dominantColor == null
        ? const Color(0xFFFFF8EC)
        : Color(0xFF000000 | item.dominantColor!);

    return Positioned(
      key: ValueKey(item.id),
      left: offset.dx - _cardWidth / 2,
      top: offset.dy - _cardHeight / 2,
      child: GestureDetector(
        onDoubleTap: _pendingImagePath == null ? () => _openPhoto(item) : null,
        onTap: () {
          if (_pendingIsSticker && _pendingImagePath != null) {
            _pinAt(offset);
            return;
          }
          setState(() {
            _selectedId = isSelected ? null : item.id;
            _liveScale = null;
            _liveRotation = null;
          });
        },
        onScaleStart: isSelected && canEdit
            ? (_) {
                _gestureStartScale = item.scale;
                _gestureStartRotation = item.rotation;
              }
            : null,
        onScaleUpdate: isSelected && canEdit
            ? (details) {
                if (details.pointerCount < 2) return;
                setState(() {
                  _liveScale = (_gestureStartScale * details.scale).clamp(
                    0.4,
                    3.0,
                  );
                  _liveRotation = _gestureStartRotation + details.rotation;
                });
              }
            : null,
        onScaleEnd: isSelected && canEdit
            ? (_) async {
                final nextScale = _liveScale;
                final nextRotation = _liveRotation;
                if (nextScale == null && nextRotation == null) return;
                setState(() {
                  _liveScale = null;
                  _liveRotation = null;
                });
                await _saveTransform(
                  item.copyWith(scale: nextScale, rotation: nextRotation),
                );
              }
            : null,
        onLongPressStart: !canEdit
            ? null
            : (_) {
                _dragStartItemOffset = Offset(item.x, item.y);
                setState(() {
                  _draggingId = item.id;
                  _selectedId = item.id;
                  _liveOffset = _dragStartItemOffset;
                  _overTrash = false;
                });
              },
        onLongPressMoveUpdate: (details) {
          if (_draggingId != item.id) return;
          final canvasScale = max(0.25, _transform.value.getMaxScaleOnAxis());
          final nextOffset =
              _dragStartItemOffset + details.offsetFromOrigin / canvasScale;
          final hitTrash = _isPointOverTrash(details.globalPosition);
          setState(() {
            _liveOffset = Offset(
              nextOffset.dx.clamp(90.0, _canvasSize - 90.0),
              nextOffset.dy.clamp(90.0, _canvasSize - 90.0),
            );
            _overTrash = hitTrash;
          });
        },
        onLongPressEnd: (_) async {
          if (_draggingId != item.id) return;
          final droppedInTrash = _overTrash;
          final droppedOffset = _liveOffset ?? Offset(item.x, item.y);
          setState(() {
            _draggingId = null;
            _liveOffset = null;
            _overTrash = false;
            if (droppedInTrash) _selectedId = null;
          });
          if (droppedInTrash) {
            await ref
                .read(pinboardControllerProvider.notifier)
                .deleteItem(item.id);
          } else {
            await _saveTransform(
              item.copyWith(x: droppedOffset.dx, y: droppedOffset.dy),
            );
          }
        },
        child: Transform.rotate(
          angle: rotation,
          child: Transform.scale(
            scale: isDragging ? scale * 1.05 : scale,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: _cardWidth,
              height: _cardHeight,
              padding: EdgeInsets.all(item.isSticker ? 0 : 7),
              decoration: BoxDecoration(
                color: item.isSticker
                    ? Colors.transparent
                    : Color.lerp(color, const Color(0xFFFFF8EC), .82),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF3E8BFF)
                      : item.isSticker
                      ? Colors.transparent
                      : color.withValues(alpha: .65),
                  width: isSelected ? 3 : 1,
                ),
                boxShadow: item.isSticker
                    ? []
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDragging ? .5 : .3,
                          ),
                          blurRadius: isDragging ? 22 : 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: item.isSticker
                  ? (item.imageRef.startsWith('cloud:') ||
                            item.imageRef.startsWith('supabase:')
                        ? LocalPhoto(
                            filename: item.imageRef,
                            height: double.infinity,
                            fit: BoxFit.contain,
                            radius: 0,
                          )
                        : mediaImage(
                            item.imageRef,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.contain,
                          ))
                  : Column(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: _canvasPhoto(item, imageRef),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          isSelected ? '2 ngón xoay/zoom' : 'duolet pin',
                          style: TextStyle(
                            color: isSelected
                                ? const Color(0xFF2869CC)
                                : const Color(0xFF6B5843),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideRow extends StatelessWidget {
  const _GuideRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              body,
              style: const TextStyle(
                color: Color(0xFFA6A6B0),
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _CirclePillButton extends StatelessWidget {
  const _CirclePillButton({
    required this.icon,
    required this.tooltip,
    required this.dark,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: (dark ? const Color(0xFF232328) : Colors.white).withValues(
      alpha: .9,
    ),
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, color: dark ? Colors.white : Colors.black87),
    ),
  );
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter(this.dotColor);

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    for (var x = 24.0; x < size.width; x += 40) {
      for (var y = 24.0; y < size.height; y += 40) {
        canvas.drawCircle(Offset(x, y), 1.3, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor;
}
