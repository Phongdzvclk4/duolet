import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

String mediaExtension(String path) => path.toLowerCase().split('.').last;
Future<Uint8List> readMediaBytes(String path) => File(path).readAsBytes();
Uint8List readMediaBytesSync(String path) => File(path).readAsBytesSync();
Future<int> mediaLength(String path) => File(path).length();
Future<String> stagePickedMedia(XFile file) async => file.path;
String writeTempMediaSync(
  Uint8List bytes, {
  String extension = 'jpg',
  String? source,
}) {
  final parent = source == null
      ? Directory.systemTemp.path
      : File(source).parent.path;
  final file = File(
    '$parent/duolet_${DateTime.now().microsecondsSinceEpoch}.$extension',
  );
  file.writeAsBytesSync(bytes, flush: true);
  return file.path;
}

Future<void> removeTempMedia(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}

Widget mediaImage(
  String path, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  int? cacheWidth,
  ImageErrorWidgetBuilder? errorBuilder,
}) => Image.file(
  File(path),
  width: width,
  height: height,
  fit: fit,
  cacheWidth: cacheWidth,
  errorBuilder: errorBuilder,
);
VideoPlayerController mediaVideoController(String path) =>
    VideoPlayerController.file(File(path));
Future<String> downloadWebMedia(String path) =>
    throw UnsupportedError('Chỉ dùng trên web.');
Future<void> shareWebMedia(String path, String text) =>
    throw UnsupportedError('Chỉ dùng trên web.');
