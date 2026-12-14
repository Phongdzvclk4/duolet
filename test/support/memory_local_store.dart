import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/local/models/local_session.dart';

class MemoryLocalStore implements LocalStore {
  LocalSession saved = LocalSession();
  bool failSave = false;
  final images = <String>{};
  @override
  Future<LocalSession> load() async => saved;
  @override
  Future<void> save(LocalSession session) async {
    if (failSave) throw Exception('disk full');
    saved = LocalSession.fromJson(session.toJson());
  }

  @override
  Future<String> imagePath(String filename) async => filename;
  @override
  Future<String> saveImage(String sourcePath, String id) async {
    images.add('$id.jpg');
    return '$id.jpg';
  }

  @override
  Future<void> removeImage(String filename) async => images.remove(filename);
}
