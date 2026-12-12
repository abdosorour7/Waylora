import 'dart:async';

import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/proximity_notification_service.dart';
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

/// How each tab is ordered. [recent] means newest saved on "To visit" and
/// most recently visited on "Visited".
enum VisitListSort { recent, name, nearest, topRated }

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
  final Rx<VisitListSort> sort = VisitListSort.recent.obs;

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

  /// Not visited yet, in the selected [sort] order.
  List<VisitListItem> get toVisit => _sorted(
    _items.values.where((item) => !item.visited),
    recentFirst: (a, b) => b.addedAt.compareTo(a.addedAt),
  );

  /// Visited, in the selected [sort] order.
  List<VisitListItem> get visited => _sorted(
    _items.values.where((item) => item.visited),
    recentFirst: (a, b) =>
        (b.visitedAt ?? b.addedAt).compareTo(a.visitedAt ?? a.addedAt),
  );

  List<VisitListItem> get itemsForSelectedTab =>
      selectedTab.value == VisitListTab.toVisit ? toVisit : visited;

  // ---------------------------------------------------------------------------
  // Write
  // ---------------------------------------------------------------------------

  void selectTab(VisitListTab tab) => selectedTab.value = tab;

  void setSort(VisitListSort value) => sort.value = value;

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
    _syncSpatialCache();
    _persist(
          () => _repository.save(uid, item),
      rollback: () {
        _items.remove(item.id);
        _syncSpatialCache();
      },
    );
    return true;
  }

  /// Removes the item and returns it so the caller can offer "Undo".
  VisitListItem? remove(String attractionId) {
    final uid = owner.value?.uid;
    if (uid == null) return null;
    final removed = _items.remove(attractionId);
    if (removed == null) return null;

    _syncSpatialCache();
    if (Get.isRegistered<ProximityNotificationService>()) {
      Get.find<ProximityNotificationService>().resetSessionFor(attractionId);
    }

    _persist(
          () => _repository.remove(uid, attractionId),
      rollback: () {
        _items[attractionId] = removed;
        _syncSpatialCache();
      },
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
    _syncSpatialCache();
    if (!updated.visited && Get.isRegistered<ProximityNotificationService>()) {
      Get.find<ProximityNotificationService>().resetSessionFor(attractionId);
    }

    _persist(
          () => _repository.save(uid, updated),
      rollback: () {
        _items[attractionId] = current;
        _syncSpatialCache();
      },
    );
    return current;
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  void _syncSpatialCache() {
    if (!Get.isRegistered<SpatialRepository>()) return;
    unawaited(
      Get.find<SpatialRepository>().syncVisitListItems(
        _items.values.toList(growable: false),
      ),
    );
  }

  List<VisitListItem> _sorted(
      Iterable<VisitListItem> items, {
        required Comparator<VisitListItem> recentFirst,
      }) {
    final Comparator<VisitListItem> compare = switch (sort.value) {
      VisitListSort.recent => recentFirst,
      VisitListSort.name => (a, b) => a.attraction.name.toLowerCase().compareTo(
        b.attraction.name.toLowerCase(),
      ),
      VisitListSort.nearest => (a, b) => a.attraction.distanceMeters.compareTo(
        b.attraction.distanceMeters,
      ),
      VisitListSort.topRated => (a, b) {
        final byRating = b.attraction.rating.compareTo(a.attraction.rating);
        return byRating != 0
            ? byRating
            : b.attraction.reviewCount.compareTo(a.attraction.reviewCount);
      },
    };
    return items.toList()..sort(compare);
  }

  void _listenTo(VisitListOwner? newOwner) {
    _itemsSubscription?.cancel();
    _items.clear();
    owner.value = newOwner;

    if (newOwner == null) {
      _syncSpatialCache();
      status.value = VisitListStatus.ready;
      return;
    }

    status.value = VisitListStatus.loading;
    _itemsSubscription = _repository.watch(newOwner.uid).listen((items) {
      _items.assignAll({for (final item in items) item.id: item});
      _syncSpatialCache();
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