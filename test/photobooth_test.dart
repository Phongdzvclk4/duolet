import 'dart:io';

import 'package:couple_app/app/app.dart';
import 'package:couple_app/app/app_router.dart';
import 'package:couple_app/core/services/photo_export_service.dart';
import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/moments/data/photobooth.dart';
import 'package:couple_app/features/moments/presentation/photobooth_result_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:material_ui/material_ui.dart';

import 'support/memory_local_store.dart';

class _FakePhotoExportService extends PhotoExportService {
  String? savedPath;
  String? sharedPath;

  @override
  Future<String> saveToDevice(String path) async {
    savedPath = path;
    return 'Pictures/annrh/test.jpg';
  }

  @override
  Future<void> shareImage(String path, {String text = ''}) async {
    sharedPath = path;
  }
}

Future<void> pumpUi(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('PhotoBooth creates one four-frame JPEG strip', () async {
    final dir = await Directory.systemTemp.createTemp('annrh_booth_');
    addTearDown(() => dir.delete(recursive: true));
    final paths = <String>[];
    for (var i = 0; i < 4; i++) {
      final file = File('${dir.path}/$i.jpg');
      await file.writeAsBytes(
        image.encodeJpg(
          image.Image(width: 80, height: 80)
            ..clear(image.ColorRgb8(40 * i, 100, 120)),
        ),
      );
      paths.add(file.path);
    }
    final output = image.decodeJpg(
      await File(composeBooth(paths)).readAsBytes(),
    )!;
    expect(output.width, 720);
    expect(output.height, 2200);
    expect(output.getPixel(100, 100).r, lessThan(output.getPixel(100, 1700).r));
  });

  test(
    'PhotoBooth supports 2x2, 2x3, 2x4 layouts with decorated frames',
    () async {
      final dir = await Directory.systemTemp.createTemp('annrh_booth_grid_');
      addTearDown(() => dir.delete(recursive: true));
      final paths = <String>[];
      for (var i = 0; i < 6; i++) {
        final file = File('${dir.path}/$i.jpg');
        await file.writeAsBytes(
          image.encodeJpg(
            image.Image(width: 60, height: 60)
              ..clear(image.ColorRgb8(20 + i * 25, 90, 140)),
          ),
        );
        paths.add(file.path);
      }
      final grid2x3 = image.decodeJpg(
        await File(
          composeBoothWithConfig(
            BoothComposeRequest(
              paths: paths,
              layoutIndex: BoothLayout.grid2x3.index,
              frameId: 'love-cherry',
            ),
          ),
        ).readAsBytes(),
      )!;
      expect(grid2x3.width, 1000);
      expect(grid2x3.height, 1560);
    },
  );

  testWidgets(
    'PhotoBooth setup lets user choose layout and frame, and result exports',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('annrh_booth_ui_'),
      ))!;
      addTearDown(() => dir.deleteSync(recursive: true));
      final samplePath = '${dir.path}/sample.jpg';
      await tester.runAsync(
        () => File(
          samplePath,
        ).writeAsBytes(image.encodeJpg(image.Image(width: 100, height: 100))),
      );

      final fakeExport = _FakePhotoExportService();
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(MemoryLocalStore()),
          photoExportServiceProvider.overrideWithValue(fakeExport),
        ],
      );
      addTearDown(container.dispose);

      await container.read(localSessionProvider.future);
      await container
          .read(localSessionProvider.notifier)
          .login('an@annrh.local', 'Annrh123!');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await pumpUi(tester);

      await tester.tap(find.text('PhotoBooth'));
      await pumpUi(tester);
      expect(find.text('Chọn kiểu khung hình bạn muốn'), findsOneWidget);
      expect(find.text('2×2'), findsOneWidget);
      expect(find.text('2×3'), findsOneWidget);
      expect(find.text('2×4'), findsOneWidget);

      await tester.tap(find.text('2×3'));
      await pumpUi(tester);
      await tester.drag(find.byType(ListView).last, const Offset(-400, 0));
      await pumpUi(tester);
      await tester.ensureVisible(find.text('Love'));
      await tester.tap(find.text('Love'));
      await pumpUi(tester);
      await tester.ensureVisible(find.text('Love Cherry'));
      await tester.tap(find.text('Love Cherry'));
      await pumpUi(tester);
      expect(find.text('Dùng Camera (6 ảnh)'), findsOneWidget);
      expect(find.text('Chọn từ Thư viện'), findsOneWidget);

      container
          .read(appRouterProvider)
          .push(
            '/photobooth/result',
            extra: PhotoBoothResultArgs(
              composedPath: samplePath,
              layout: BoothLayout.grid2x3,
              frameId: 'love-cherry',
              sourcePaths: [samplePath],
            ),
          );
      await tester.pump();
      await pumpUi(tester);

      await tester.tap(find.text('Tải về máy'));
      await pumpUi(tester);
      expect(fakeExport.savedPath, samplePath);

      await tester.tap(find.text('Chia sẻ'));
      await pumpUi(tester);
      expect(fakeExport.sharedPath, samplePath);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'PhotoBooth supports 2x2, 2x3, 2x4 layouts with decorated frames',
    () async {
      final dir = await Directory.systemTemp.createTemp('annrh_booth_grid_');
      addTearDown(() => dir.delete(recursive: true));
      final paths = <String>[];
      for (var i = 0; i < 6; i++) {
        final file = File('${dir.path}/$i.jpg');
        await file.writeAsBytes(
          image.encodeJpg(
            image.Image(width: 60, height: 60)
              ..clear(image.ColorRgb8(20 + i * 25, 90, 140)),
          ),
        );
        paths.add(file.path);
      }
      final grid2x3 = image.decodeJpg(
        await File(
          composeBoothWithConfig(
            BoothComposeRequest(
              paths: paths,
              layoutIndex: BoothLayout.grid2x3.index,
              frameId: 'love-cherry',
            ),
          ),
        ).readAsBytes(),
      )!;
      expect(grid2x3.width, 1000);
      expect(grid2x3.height, 1560);
    },
  );

  testWidgets(
    'PhotoBooth setup lets user choose layout and frame, and result exports',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('annrh_booth_ui_'),
      ))!;
      addTearDown(() => dir.deleteSync(recursive: true));
      final samplePath = '${dir.path}/sample.jpg';
      await tester.runAsync(
        () => File(
          samplePath,
        ).writeAsBytes(image.encodeJpg(image.Image(width: 100, height: 100))),
      );

      final fakeExport = _FakePhotoExportService();
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(MemoryLocalStore()),
          photoExportServiceProvider.overrideWithValue(fakeExport),
        ],
      );
      addTearDown(container.dispose);

      await container.read(localSessionProvider.future);
      await container
          .read(localSessionProvider.notifier)
          .login('an@annrh.local', 'Annrh123!');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CoupleApp(),
        ),
      );
      await tester.pump();
      await pumpUi(tester);

      await tester.tap(find.text('PhotoBooth'));
      await tester.pump();
      await pumpUi(tester);
      expect(find.text('Chọn kiểu khung hình bạn muốn'), findsOneWidget);
      expect(find.text('2×2'), findsOneWidget);
      expect(find.text('2×3'), findsOneWidget);
      expect(find.text('2×4'), findsOneWidget);

      await tester.tap(find.text('2×3'));
      await tester.pump();
      await pumpUi(tester);
      await tester.drag(find.byType(ListView).last, const Offset(-400, 0));
      await pumpUi(tester);
      await tester.ensureVisible(find.text('Love'));
      await tester.tap(find.text('Love'));
      await tester.pump();
      await pumpUi(tester);
      await tester.ensureVisible(find.text('Love Cherry'));
      await tester.tap(find.text('Love Cherry'));
      await tester.pump();
      await pumpUi(tester);
      expect(find.text('Dùng Camera (6 ảnh)'), findsOneWidget);
      expect(find.text('Chọn từ Thư viện'), findsOneWidget);

      container
          .read(appRouterProvider)
          .push(
            '/photobooth/result',
            extra: PhotoBoothResultArgs(
              composedPath: samplePath,
              layout: BoothLayout.grid2x3,
              frameId: 'love-cherry',
              sourcePaths: [samplePath],
            ),
          );
      await tester.pump();
      await pumpUi(tester);

      await tester.tap(find.text('Tải về máy'));
      await tester.pump();
      await pumpUi(tester);
      expect(fakeExport.savedPath, samplePath);

      await tester.tap(find.text('Chia sẻ'));
      await tester.pump();
      await pumpUi(tester);
      expect(fakeExport.sharedPath, samplePath);
      expect(tester.takeException(), isNull);
    },
  );
}
