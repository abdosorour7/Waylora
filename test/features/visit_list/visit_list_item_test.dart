import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';

const _attraction = AttractionModel(
  id: 'sample_museum',
  name: 'Sample Museum',
  category: 'Museums',
  subtitleCategory: 'Museums & History',
  description: 'A sample description.',
  address: '1 Sample Street, Cairo',
  imageUrl: 'https://example.com/image.jpg',
  rating: 4.7,
  reviewCount: 1200,
  latitude: 30.05,
  longitude: 31.23,
  distanceMeters: 850,
  isOpenNow: false,
  isIndoor: true,
);

void main() {
  group('VisitListItem', () {
    test('toMap/fromMap round-trips every field', () {
      final added = DateTime.utc(2026, 12, 5, 10);
      final visitedAt = DateTime.utc(2026, 12, 6, 15);
      final original = VisitListItem(
        attraction: _attraction,
        addedAt: added,
        visited: true,
        visitedAt: visitedAt,
      );

      final map = original.toMap();
      expect(map['addedAt'], isA<Timestamp>());

      final restored = VisitListItem.fromMap(original.id, map);
      final a = restored.attraction;

      expect(a.id, 'sample_museum');
      expect(a.name, 'Sample Museum');
      expect(a.category, 'Museums');
      expect(a.subtitleCategory, 'Museums & History');
      expect(a.description, 'A sample description.');
      expect(a.address, '1 Sample Street, Cairo');
      expect(a.imageUrl, 'https://example.com/image.jpg');
      expect(a.rating, 4.7);
      expect(a.reviewCount, 1200);
      expect(a.latitude, 30.05);
      expect(a.longitude, 31.23);
      expect(a.distanceMeters, 850);
      expect(a.isOpenNow, isFalse);
      expect(a.isIndoor, isTrue);
      expect(restored.addedAt.toUtc(), added);
      expect(restored.visited, isTrue);
      expect(restored.visitedAt!.toUtc(), visitedAt);
    });

    test('fromMap tolerates missing fields', () {
      final item = VisitListItem.fromMap('x', const {});

      expect(item.id, 'x');
      expect(item.attraction.name, isEmpty);
      expect(item.visited, isFalse);
      expect(item.visitedAt, isNull);
    });

    test('markVisited sets and clears visitedAt', () {
      final item = VisitListItem.fromAttraction(_attraction);
      final at = DateTime(2026, 12, 7);

      final visited = item.markVisited(true, at: at);
      expect(visited.visited, isTrue);
      expect(visited.visitedAt, at);

      final unvisited = visited.markVisited(false);
      expect(unvisited.visited, isFalse);
      expect(unvisited.visitedAt, isNull);
      expect(unvisited.addedAt, item.addedAt);
    });
  });
}
