import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/platform_media.dart';

import '../../local/application/local_session_controller.dart';
import '../../local/presentation/local_scaffold.dart';
import '../../local/models/local_session.dart';
import '../../streak/models/local_streak.dart';
import 'local_photo.dart';
import '../../../core/providers/backend_providers.dart';
import '../../../core/providers/firebase_providers.dart';

Future<void> importPhoto(BuildContext context, WidgetRef ref) async {
  final session = ref.read(localSessionProvider).requireValue;
  await localAction(context, () async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1800,
      maxHeight: 1800,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (photo != null) {
      await ref
          .read(localSessionProvider.notifier)
          .publish(
            await stagePickedMedia(photo),
            session.selectedId,
            session.activeCouple?.id,
          );
    }
  });
}

Future<void> importVideo(BuildContext context, WidgetRef ref) async {
  final session = ref.read(localSessionProvider).requireValue;
  await localAction(context, () async {
    final video = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (video != null) {
      await ref
          .read(localSessionProvider.notifier)
          .publish(
            await stagePickedMedia(video),
            session.selectedId,
            session.activeCouple?.id,
          );
    }
  });
}

class PhotoLibraryScreen extends ConsumerWidget {
  const PhotoLibraryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => LocalScaffold(
    title: 'Lịch sử ảnh',
    builder: (context, ref, s) {
      final photos = s.visiblePosts.reversed.toList();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/camera'),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Đăng ảnh'),
                  ),
                ),
                const SizedBox(width: 8),
                if (!ref.watch(demoModeProvider) && usesSupabase)
                  IconButton(
                    tooltip: 'Đăng video (tối đa 50 MB)',
                    onPressed: () => importVideo(context, ref),
                    icon: const Icon(Icons.video_library_outlined),
                  ),
                IconButton(
                  tooltip: 'Tải ảnh từ thư viện',
                  onPressed: () => importPhoto(context, ref),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                ),
                IconButton(
                  tooltip: 'Xem lịch',
                  onPressed: () => context.push('/calendar'),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ],
            ),
          ),
          Expanded(
            child: photos.isEmpty
                ? const Center(
                    child: Text('Chưa có khoảnh khắc. Đăng ảnh đầu tiên nhé!'),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 5,
                          mainAxisSpacing: 5,
                        ),
                    itemCount: photos.length,
                    itemBuilder: (context, i) => GestureDetector(
                      onTap: () => context.push('/post/${photos[i].id}'),
                      child: LocalPhoto(filename: photos[i].filename),
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

class MemoryCalendarScreen extends ConsumerStatefulWidget {
  const MemoryCalendarScreen({super.key});
  @override
  ConsumerState<MemoryCalendarScreen> createState() =>
      _MemoryCalendarScreenState();
}

class _MemoryCalendarScreenState extends ConsumerState<MemoryCalendarScreen> {
  DateTime? _month;
  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Kỷ niệm',
    builder: (context, ref, s) {
      final now = demoTime(ref.watch(localNowProvider), s.offsetDays);
      final month = _month ?? DateTime(now.year, now.month);
      final days = DateTime(month.year, month.month + 1, 0).day;
      final start = (DateTime(month.year, month.month, 1).weekday - 1) % 7;
      final streak = LocalStreak.calculate(s, ref.watch(localNowProvider));
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Tháng trước',
                onPressed: () => setState(
                  () => _month = DateTime(month.year, month.month - 1),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  'tháng ${month.month} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tháng sau',
                onPressed: () => setState(
                  () => _month = DateTime(month.year, month.month + 1),
                ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              'T2',
              'T3',
              'T4',
              'T5',
              'T6',
              'T7',
              'CN',
            ].map((d) => Expanded(child: Center(child: Text(d)))).toList(),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: start + days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
            ),
            itemBuilder: (context, i) {
              if (i < start) return const SizedBox.shrink();
              final day = i - start + 1;
              final photos = s.visiblePosts.where((p) {
                final d = demoTime(p.created, 0);
                return d.year == month.year &&
                    d.month == month.month &&
                    d.day == day;
              }).toList();
              final today =
                  now.year == month.year &&
                  now.month == month.month &&
                  now.day == day;
              return GestureDetector(
                onTap: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (c) => SizedBox(
                    height: MediaQuery.sizeOf(c).height * .65,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            '$day/${month.month}/${month.year} • ${photos.length} ảnh',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Expanded(
                          child: photos.isEmpty
                              ? const Center(
                                  child: Text('Ngày này chưa đăng ảnh.'),
                                )
                              : GridView.count(
                                  crossAxisCount: 2,
                                  children: photos
                                      .map(
                                        (p) => GestureDetector(
                                          onTap: () {
                                            Navigator.pop(c);
                                            context.push('/post/${p.id}');
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: LocalPhoto(
                                              filename: p.filename,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white54,
                    borderRadius: BorderRadius.circular(12),
                    border: today
                        ? Border.all(color: const Color(0xFFC58A30), width: 2)
                        : null,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photos.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LocalPhoto(filename: photos.last.filename),
                        ),
                      Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          color: photos.isEmpty
                              ? Colors.transparent
                              : Colors.black54,
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 11,
                              color: photos.isEmpty
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                      if (photos.length > 1)
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Text(
                            '+${photos.length - 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              backgroundColor: Colors.black54,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 28),
          Text(
            '💛 ${s.visiblePosts.length} khoảnh khắc    🔥 ${streak.count} ngày',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 12),
          const Text(
            'Chạm một ngày để xem tất cả ảnh đã đăng. Tháng trống vẫn có thể xem.',
            textAlign: TextAlign.center,
          ),
        ],
      );
    },
  );
}
