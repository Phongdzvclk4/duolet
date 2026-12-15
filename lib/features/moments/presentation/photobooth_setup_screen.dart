import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/presentation/local_scaffold.dart';
import '../data/photobooth.dart';
import 'photobooth_result_screen.dart';

class PhotoBoothSetupScreen extends ConsumerStatefulWidget {
  const PhotoBoothSetupScreen({super.key});

  @override
  ConsumerState<PhotoBoothSetupScreen> createState() =>
      _PhotoBoothSetupScreenState();
}

class _PhotoBoothSetupScreenState extends ConsumerState<PhotoBoothSetupScreen> {
  BoothLayout _layout = BoothLayout.strip1x4;
  BoothFrameCategory _category = BoothFrameCategory.all;
  String _frameId = boothFrames.first.id;
  bool _busy = false;

  List<BoothFrame> get _filteredFrames => _category == BoothFrameCategory.all
      ? boothFrames
      : boothFrames.where((f) => f.category == _category).toList();

  Future<void> _openCamera() async {
    if (_busy) return;
    await context.push('/photobooth/camera', extra: (_layout, _frameId));
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (!mounted) return;
      if (picked.isEmpty) {
        setState(() => _busy = false);
        return;
      }

      final sourcePaths = picked
          .take(_layout.photoCount)
          .map((e) => e.path)
          .toList();
      final composedPath = await compute(
        composeBoothWithConfig,
        BoothComposeRequest(
          paths: sourcePaths,
          layoutIndex: _layout.index,
          frameId: _frameId,
        ),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await context.push(
        '/photobooth/result',
        extra: PhotoBoothResultArgs(
          composedPath: composedPath,
          layout: _layout,
          frameId: _frameId,
          sourcePaths: sourcePaths,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể ghép ảnh từ thư viện. Hãy thử lại.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final frames = _filteredFrames;
    final selectedFrame = boothFrameById(_frameId);

    return LocalScaffold(
      title: 'Photo Booth',
      builder: (context, ref, session) => Column(
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                const Text(
                  'Chọn kiểu khung hình bạn muốn',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF716468)),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.28,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final layout in BoothLayout.values)
                      _LayoutCard(
                        layout: layout,
                        selected: _layout == layout,
                        onTap: () => setState(() => _layout = layout),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Chọn khung có sẵn',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _frameId = boothFrames.first.id),
                      child: const Text('Chọn sau'),
                    ),
                  ],
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: BoothFrameCategory.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = BoothFrameCategory.values[index];
                      final active = _category == cat;
                      return ChoiceChip(
                        selected: active,
                        selectedColor: const Color(0xFF1F1D1B),
                        labelStyle: TextStyle(
                          color: active ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        label: Text(cat.label),
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: frames.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: .64,
                  ),
                  itemBuilder: (context, index) {
                    final frame = frames[index];
                    return _FramePreviewCard(
                      frame: frame,
                      layout: _layout,
                      selected: frame.id == _frameId,
                      onTap: () => setState(() => _frameId = frame.id),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFEDE1DC)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Đã chọn: ${_layout.label} (${_layout.photoCount} ảnh) • ${selectedFrame.name}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _openCamera,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFB9751A),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: Text(
                            'Dùng Camera (${_layout.photoCount} ảnh)',
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _pickFromGallery,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Chọn từ Thư viện'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutCard extends StatelessWidget {
  const _LayoutCard({
    required this.layout,
    required this.selected,
    required this.onTap,
  });

  final BoothLayout layout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? const Color(0xFFB9751A)
        : const Color(0xFFE7DDD8);
    final fillColor = selected
        ? const Color(0xFFFFF5E8)
        : const Color(0xFFF6F4F3);

    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: selected ? 2 : 1),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _MiniLayoutDiagram(layout: layout, active: selected),
              const SizedBox(height: 8),
              Text(
                layout.label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? const Color(0xFFB9751A)
                      : const Color(0xFF33262A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniLayoutDiagram extends StatelessWidget {
  const _MiniLayoutDiagram({required this.layout, required this.active});

  final BoothLayout layout;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFFB9751A) : const Color(0xFF423E40);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < layout.rows; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < layout.columns; c++)
                  Container(
                    width: layout.columns == 1 ? 14 : 16,
                    height: layout.rows == 4 ? 10 : 12,
                    margin: const EdgeInsets.all(1.5),
                    color: active
                        ? const Color(0xFFFFF5E8)
                        : const Color(0xFFD0CECF),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _FramePreviewCard extends StatelessWidget {
  const _FramePreviewCard({
    required this.frame,
    required this.layout,
    required this.selected,
    required this.onTap,
  });

  final BoothFrame frame;
  final BoothLayout layout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Column(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Color(frame.backgroundHex),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? const Color(0xFFB9751A)
                    : Color(frame.accentHex),
                width: selected ? 2.5 : 1.5,
              ),
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: layout.photoCount,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: layout.columns,
                          crossAxisSpacing: 3,
                          mainAxisSpacing: 3,
                        ),
                        itemBuilder: (_, _) => Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .72),
                            border: Border.all(
                              color: Color(frame.accentHex),
                              width: .8,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'duolet',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Color(frame.textHex),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2FA877),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Miễn phí',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          frame.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
