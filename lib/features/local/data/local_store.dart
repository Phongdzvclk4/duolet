import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/local_session.dart';

abstract class LocalStore {
  Future<LocalSession> load();
  Future<void> save(LocalSession session);
  Future<String> saveImage(String sourcePath, String id);
  Future<String> imagePath(String filename);
  Future<void> removeImage(String filename);
}

final localStoreProvider = Provider<LocalStore>((ref) => FileLocalStore());

/// One process / one writer. Atomic snapshot replace; malformed data is surfaced,
/// never silently reset. This is a local simulator, not a Firebase transaction.
class FileLocalStore implements LocalStore {
  FileLocalStore({this._directory});
  Directory? _directory;
  Future<Directory> _root() async {
    final directory = _directory ??= Directory(
      '${(await getApplicationSupportDirectory()).path}/couple_demo_v1',
    );
    await directory.create(recursive: true);
    return directory;
  }

  @override
  Future<LocalSession> load() async {
    final file = File('${(await _root()).path}/session.json');
    if (!await file.exists()) return LocalSession();
    return LocalSession.fromJson(
      jsonDecode(await file.readAsString()) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> save(LocalSession session) async {
    final path = '${(await _root()).path}/session.json';
    final pending = File('$path.next');
    await pending.writeAsString(jsonEncode(session.toJson()), flush: true);
    await pending.rename(path);
  }

  @override
  Future<String> imagePath(String filename) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.jpg$').hasMatch(filename)) {
      throw const FormatException('Tên ảnh local không hợp lệ.');
    }
    return '${(await _root()).path}/$filename';
  }

  @override
  Future<String> saveImage(String sourcePath, String id) async {
    final source = File(sourcePath);
    final length = await source.length();
    if (length == 0 || length > 15 * 1024 * 1024) {
      throw const LocalFailure('Ảnh trống hoặc lớn hơn 15 MB. Hãy chụp lại.');
    }
    final filename = '$id.jpg';
    await source.copy(await imagePath(filename));
    return filename;
  }

  @override
  Future<void> removeImage(String filename) async {
    final file = File(await imagePath(filename));
    if (await file.exists()) await file.delete();
  }
}

class LocalFailure implements Exception {
  const LocalFailure(this.message);
  final String message;
  @override
  String toString() => message;
}
