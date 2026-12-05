import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';
import 'package:waylora/features/visit_list/data/repositories/visit_list_repository.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';

/// In-memory repository. Set [failWrites] to simulate a Firestore error.
class _FakeRepository implements VisitListRepository {
  final Map<String, Map<String, VisitListItem>> _store = {};
  final _streams = <String, StreamController<List<VisitListItem>>>{};
  bool failWrites = false;

  Map<String, VisitListItem> _userStore(String uid) =>
      _store.putIfAbsent(uid, () => {});

  void _emit(String uid) => _streams[uid]?.add(_userStore(uid).values.toList());

  @override
  Stream<List<VisitListItem>> watch(String uid) {
    final stream = _streams.putIfAbsent(
      uid,
      StreamController<List<VisitListItem>>.broadcast,
    );
    scheduleMicrotask(() => _emit(uid));
    return stream.stream;
  }

  @override
  Future<void> save(String uid, VisitListItem item) async {
    if (failWrites) throw Exception('write failed');
    _userStore(uid)[item.id] = item;
    _emit(uid);
  }

  @override
  Future<void> remove(String uid, String attractionId) async {
    if (failWrites) throw Exception('write failed');
    _userStore(uid).remove(attractionId);
    _emit(uid);
  }
}

AttractionModel _attraction(String id) => AttractionModel(
  id: id,
  name: 'Place $id',
  category: 'History',
  subtitleCategory: 'History',
  description: '',
  address: 'Cairo',
  imageUrl: '',
  rating: 4.5,
  reviewCount: 0,
  latitude: 30,
  longitude: 31,
  distanceMeters: 100,
  isOpenNow: true,
  isIndoor: false,
);

void main() {
  late _FakeRepository repository;
  late StreamController<VisitListOwner?> owners;
  late List<String> errors;
  late VisitListController controller;

  setUp(() async {
    repository = _FakeRepository();
    owners = StreamController<VisitListOwner?>();
    errors = [];
    // Get.put runs the GetX lifecycle (onInit), like the app binding does.
    controller = Get.put(
      VisitListController(
        repository: repository,
        ownerChanges: owners.stream,
        onSyncError: errors.add,
      ),
    );

    owners.add(const VisitListOwner(uid: 'user-1', isGuest: false));
    await pumpEventQueue();
  });

  tearDown(() async {
    await Get.delete<VisitListController>(force: true);
    await owners.close();
  });

  test('becomes ready with an empty list after sign-in', () {
    expect(controller.status.value, VisitListStatus.ready);
    expect(controller.totalCount, 0);
    expect(controller.isGuest, isFalse);
  });

  test('toggleSaved adds then removes an attraction', () async {
    expect(controller.toggleSaved(_attraction('a')), isTrue);
    expect(controller.isSaved('a'), isTrue);
    await pumpEventQueue();
    expect(controller.isSaved('a'), isTrue, reason: 'persisted');

    expect(controller.toggleSaved(_attraction('a')), isFalse);
    expect(controller.isSaved('a'), isFalse);
  });

  test('remove returns the item so restore can undo it', () async {
    controller.add(_attraction('a'));
    await pumpEventQueue();

    final removed = controller.remove('a');
    expect(removed, isNotNull);
    expect(controller.isSaved('a'), isFalse);

    controller.restore(removed!);
    await pumpEventQueue();
    expect(controller.isSaved('a'), isTrue);
  });

  test('toggleVisited moves items between tabs and counts them', () async {
    controller
      ..add(_attraction('a'))
      ..add(_attraction('b'));
    await pumpEventQueue();

    controller.toggleVisited('a');
    await pumpEventQueue();

    expect(controller.visitedCount, 1);
    expect(controller.toVisit.map((i) => i.id), ['b']);
    expect(controller.visited.map((i) => i.id), ['a']);
    expect(controller.visited.single.visitedAt, isNotNull);

    controller.selectTab(VisitListTab.visited);
    expect(controller.itemsForSelectedTab.map((i) => i.id), ['a']);
  });

  test('a failed write rolls back and reports an error', () async {
    repository.failWrites = true;

    controller.add(_attraction('a'));
    expect(controller.isSaved('a'), isTrue, reason: 'optimistic');
    await pumpEventQueue();

    expect(controller.isSaved('a'), isFalse);
    expect(errors, hasLength(1));
  });

  test('cannot save when signed out', () async {
    owners.add(null);
    await pumpEventQueue();

    expect(controller.add(_attraction('a')), isFalse);
    expect(controller.isSaved('a'), isFalse);
  });

  test("switching user shows that user's list", () async {
    controller.add(_attraction('a'));
    await pumpEventQueue();

    owners.add(const VisitListOwner(uid: 'guest-2', isGuest: true));
    await pumpEventQueue();

    expect(controller.isGuest, isTrue);
    expect(controller.totalCount, 0);
  });

  test('sort orders each tab by the selected option', () async {
    AttractionModel place(String id, String name, double km, double rating) =>
        AttractionModel(
          id: id,
          name: name,
          category: 'History',
          subtitleCategory: 'History',
          description: '',
          address: 'Cairo',
          imageUrl: '',
          rating: rating,
          reviewCount: 0,
          latitude: 30,
          longitude: 31,
          distanceMeters: km * 1000,
          isOpenNow: true,
          isIndoor: false,
        );

    // Added in this order, so "recent" is the reverse.
    controller.add(place('b', 'citadel', 2.4, 4.6));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    controller.add(place('a', 'Al-Azhar Park', 3.1, 4.9));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    controller.add(place('c', 'Babylon Fortress', 0.8, 4.2));
    await pumpEventQueue();

    List<String> ids() => controller.toVisit.map((item) => item.id).toList();

    expect(ids(), ['c', 'a', 'b'], reason: 'newest first by default');

    controller.setSort(VisitListSort.name);
    expect(ids(), ['a', 'c', 'b'], reason: 'case-insensitive A-Z');

    controller.setSort(VisitListSort.nearest);
    expect(ids(), ['c', 'b', 'a']);

    controller.setSort(VisitListSort.topRated);
    expect(ids(), ['a', 'b', 'c']);
  });
}
