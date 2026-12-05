import 'dart:async';

import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';
import 'package:waylora/features/visit_list/data/repositories/visit_list_repository.dart';

/// The signed-in user the list belongs to.
class VisitListOwner {
  const VisitListOwner({required this.uid, required this.isGuest});

  final String uid;
  final bool isGuest;
}

enum VisitListStatus { loading, ready, error }

enum VisitListTab { toVisit, visited }

/// App-wide visit-list state (registered as a permanent dependency).
///
/// Writes are optimistic: the local list changes immediately and the
/// Firestore write runs in the background. If the write fails, the change is
/// rolled back and [onSyncError] is called with a user-facing message.
class VisitListController extends GetxController {
  // Private named parameters: callers pass `repository:`, `ownerChanges:`
  // and `onSyncError:`.
  VisitListController({
    required this._repository,
    required this._ownerChanges,
    required this._onSyncError,
  });

  final VisitListRepository _repository;
  final Stream<VisitListOwner?> _ownerChanges;
  final void Function(String message) _onSyncError;

  final RxMap<String, VisitListItem> _items = <String, VisitListItem>{}.obs;
  final Rx<VisitListStatus> status = VisitListStatus.loading.obs;
  final Rxn<VisitListOwner> owner = Rxn<VisitListOwner>();
  final Rx<VisitListTab> selectedTab = VisitListTab.toVisit.obs;

  StreamSubscription<VisitListOwner?>? _ownerSubscription;
  StreamSubscription<List<VisitListItem>>? _itemsSubscription;

  @override
  void onInit() {
    super.onInit();
    _ownerSubscription = _ownerChanges.listen(_listenTo);
  }

  @override
  void onClose() {
    _ownerSubscription?.cancel();
    _itemsSubscription?.cancel();
    super.onClose();
  }

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  bool get isGuest => owner.value?.isGuest ?? false;

  bool isSaved(String attractionId) => _items.containsKey(attractionId);

  int get totalCount => _items.length;

  int get visitedCount => _items.values.where((item) => item.visited).length;

  /// Not visited yet, newest first.
  List<VisitListItem> get toVisit =>
      _items.values.where((item) => !item.visited).toList()
        ..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  /// Visited, most recently visited first.
  List<VisitListItem> get visited =>
      _items.values.where((item) => item.visited).toList()..sort(
        (a, b) =>
            (b.visitedAt ?? b.addedAt).compareTo(a.visitedAt ?? a.addedAt),
      );

  List<VisitListItem> get itemsForSelectedTab =>
      selectedTab.value == VisitListTab.toVisit ? toVisit : visited;

  // ---------------------------------------------------------------------------
  // Write
  // ---------------------------------------------------------------------------

  void selectTab(VisitListTab tab) => selectedTab.value = tab;

  void retry() => _listenTo(owner.value);

  /// Adds the attraction if it isn't saved, removes it otherwise.
  /// Returns `true` if the attraction is saved after the call.
  bool toggleSaved(AttractionModel attraction) {
    if (isSaved(attraction.id)) {
      remove(attraction.id);
      return false;
    }
    return add(attraction);
  }

  /// Returns `false` when nobody is signed in.
  bool add(AttractionModel attraction) {
    return restore(VisitListItem.fromAttraction(attraction));
  }

  /// Puts back a previously removed [item] (used by "Undo").
  bool restore(VisitListItem item) {
    final uid = owner.value?.uid;
    if (uid == null) return false;

    _items[item.id] = item;
    _persist(
      () => _repository.save(uid, item),
      rollback: () => _items.remove(item.id),
    );
    return true;
  }

  /// Removes the item and returns it so the caller can offer "Undo".
  VisitListItem? remove(String attractionId) {
    final uid = owner.value?.uid;
    if (uid == null) return null;
    final removed = _items.remove(attractionId);
    if (removed == null) return null;

    _persist(
      () => _repository.remove(uid, attractionId),
      rollback: () => _items[attractionId] = removed,
    );
    return removed;
  }

  /// Flips the visited state. Returns the item as it was before, so the
  /// caller can offer Undo through [restore] (keeping the original date).
  VisitListItem? toggleVisited(String attractionId) {
    final uid = owner.value?.uid;
    final current = _items[attractionId];
    if (uid == null || current == null) return null;

    final updated = current.markVisited(!current.visited);
    _items[attractionId] = updated;
    _persist(
      () => _repository.save(uid, updated),
      rollback: () => _items[attractionId] = current,
    );
    return current;
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  void _listenTo(VisitListOwner? newOwner) {
    _itemsSubscription?.cancel();
    _items.clear();
    owner.value = newOwner;

    if (newOwner == null) {
      status.value = VisitListStatus.ready;
      return;
    }

    status.value = VisitListStatus.loading;
    _itemsSubscription = _repository.watch(newOwner.uid).listen((items) {
      _items.assignAll({for (final item in items) item.id: item});
      status.value = VisitListStatus.ready;
    }, onError: (Object _) => status.value = VisitListStatus.error);
  }

  void _persist(
    Future<void> Function() write, {
    required void Function() rollback,
  }) {
    unawaited(
      write().catchError((Object _) {
        rollback();
        _onSyncError("Couldn't update your list. Please try again.".tr);
      }),
    );
  }
}
