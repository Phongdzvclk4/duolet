import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../local/models/local_session.dart';
import '../../local/presentation/local_scaffold.dart';
import 'local_photo.dart';

class MomentsScreen extends StatelessWidget {
  const MomentsScreen({super.key});
  @override
  Widget build(BuildContext context) => LocalScaffold(
    title: 'Khoảnh khắc',
    builder: (context, ref, s) {
      final photos = s.visibleEvents
          .where((e) => e.kind == 'image')
          .toList()
          .reversed
          .toList();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () => context.push('/camera'),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Chụp khoảnh khắc mới'),
            ),
          ),
          Expanded(
            child: photos.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Chưa có ảnh. Chụp và gửi một khoảnh khắc cho người ấy nhé!',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: photos.length,
                    itemBuilder: (context, index) {
                      final photo = photos[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LocalPhoto(filename: photo.content),
                              const SizedBox(height: 8),
                              Text(
                                '${demoUsers[photo.sender]} • ${localDate(demoTime(photo.sentAt, 0))} '
                                '${localHour(demoTime(photo.sentAt, 0))}',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}
