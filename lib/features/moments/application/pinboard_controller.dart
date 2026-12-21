import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../local/application/local_session_controller.dart';
import '../data/pinboard_repository.dart';
import '../models/pinboard_item.dart';

typedef PinboardScope = ({String scopeId, bool paired, String actorId});

final pinboardScopeProvider = Provider<PinboardScope?>((ref) {
  final session = ref.watch(localSessionProvider).asData?.value;
  if (session == null || !session.loggedIn) return null;
  final couple = session.activeCouple;
  if (couple != null) {
    return (scopeId: couple.id, paired: true, actorId: session.selectedId);
  }
  return (
    scopeId: session.selectedId,
    paired: false,
    actorId: session.selectedId,
  );
});

final pinboardItemsProvider = StreamProvider<List<PinboardItem>>((ref) {
  final scope = ref.watch(pinboardScopeProvider);
  if (scope == null) return Stream.value(const []);
  return ref
      .read(pinboardRepositoryProvider)
      .watchItems(scope.scopeId, paired: scope.paired);
});

final pinboardControllerProvider =
    NotifierProvider<PinboardController, AsyncValue<void>>(
      PinboardController.new,
    );

class PinboardController extends Notifier<AsyncValue<void>> {
  bool _busy = false;

  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> _guard(Future<void> Function(PinboardScope scope) action) async {
    if (_busy) return false;
    final scope = ref.read(pinboardScopeProvider);
    if (scope == null) return false;
    _busy = true;
    state = const AsyncLoading();
    try {
      await action(scope);
      state = const AsyncData(null);
      return true;
    } catch (error, stack) {
      state = AsyncError(error, stack);
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<bool> addPinnedPhoto({
    bool isSticker = false,
    required String localImagePath,
    required double x,
    required double y,
  }) => _guard(
    (scope) => ref
        .read(pinboardRepositoryProvider)
        .addItem(
          scopeId: scope.scopeId,
          paired: scope.paired,
          ownerId: scope.actorId,
          localImagePath: localImagePath,
          isSticker: isSticker,
          x: x,
          y: y,
        ),
  );

  Future<int?> updateTransform({
    required String itemId,
    required double x,
    required double y,
    required double scale,
    required double rotation,
  }) async {
    int? revision;
    await _guard((scope) async {
      revision = await ref
          .read(pinboardRepositoryProvider)
          .updateTransform(
            scopeId: scope.scopeId,
            paired: scope.paired,
            itemId: itemId,
            actorId: scope.actorId,
            x: x,
            y: y,
            scale: scale,
            rotation: rotation,
          );
    });
    return revision;
  }

  Future<bool> deleteItem(String itemId) => _guard(
    (scope) => ref
        .read(pinboardRepositoryProvider)
        .deleteItem(
          scopeId: scope.scopeId,
          paired: scope.paired,
          ownerId: scope.actorId,
          itemId: itemId,
        ),
  );
}
