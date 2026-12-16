import 'dart:js_interop';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

final _bytes = <String, Uint8List>{};
final _extensions = <String, String>{};
String mediaExtension(String path) =>
    _extensions[path] ??
    (path.startsWith('blob:') ? 'jpg' : path.toLowerCase().split('.').last);
Future<Uint8List> readMediaBytes(String path) async =>
    _bytes[path] ?? await XFile(path).readAsBytes();
Uint8List readMediaBytesSync(String path) =>
    _bytes[path] ?? (throw StateError('Ảnh chưa sẵn sàng. Hãy chọn lại.'));
Future<int> mediaLength(String path) async =>
    (await readMediaBytes(path)).length;
Future<String> stagePickedMedia(XFile file) async {
  final ext = file.name.toLowerCase().split('.').last;
  return writeTempMediaSync(
    await file.readAsBytes(),
    extension: ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov'].contains(ext)
        ? ext
        : file.mimeType?.startsWith('video/') == true
        ? 'mp4'
        : 'jpg',
  );
}

String _mime(String ext) => switch (ext) {
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  'png' => 'image/png',
  'webp' => 'image/webp',
  _ => 'image/jpeg',
};
String writeTempMediaSync(
  Uint8List bytes, {
  String extension = 'jpg',
  String? source,
}) {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: _mime(extension)),
  );
  final url = web.URL.createObjectURL(blob);
  _bytes[url] = bytes;
  _extensions[url] = extension;
  return url;
}

Future<void> removeTempMedia(String path) async {
  _bytes.remove(path);
  _extensions.remove(path);
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}

Widget mediaImage(
  String path, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  int? cacheWidth,
  ImageErrorWidgetBuilder? errorBuilder,
}) => Image.network(
  path,
  width: width,
  height: height,
  fit: fit,
  cacheWidth: cacheWidth,
  errorBuilder: errorBuilder,
);
VideoPlayerController mediaVideoController(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));
Future<String> downloadWebMedia(String path) async {
  final anchor = web.HTMLAnchorElement()
    ..href = path
    ..download =
        'duolet_${DateTime.now().millisecondsSinceEpoch}.${mediaExtension(path)}';
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  return 'Tệp tải xuống của trình duyệt';
}

Future<void> shareWebMedia(String path, String text) async {
  await SharePlus.instance.share(
    ShareParams(
      text: text,
      files: [
        XFile.fromData(
          await readMediaBytes(path),
          mimeType: _mime(mediaExtension(path)),
        ),
      ],
      fileNameOverrides: ['duolet.${mediaExtension(path)}'],
    ),
  );
}
