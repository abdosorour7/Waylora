import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

/// One saved place in the user's visit list.
///
/// Stores a snapshot of the attraction so the list renders without calling
/// the places API. Firestore path: `users/{uid}/visit_list/{attractionId}`.
class VisitListItem {
  const VisitListItem({
    required this.attraction,
    required this.addedAt,
    this.visited = false,
    this.visitedAt,
  });

  factory VisitListItem.fromAttraction(
    AttractionModel attraction, {
    DateTime? addedAt,
  }) {
    return VisitListItem(
      attraction: attraction,
      addedAt: addedAt ?? DateTime.now(),
    );
  }

  factory VisitListItem.fromMap(String id, Map<String, dynamic> map) {
    return VisitListItem(
      attraction: AttractionModel(
        id: id,
        name: map['name'] as String? ?? '',
        category: map['category'] as String? ?? '',
        subtitleCategory: map['subtitleCategory'] as String? ?? '',
        description: map['description'] as String? ?? '',
        address: map['address'] as String? ?? '',
        imageUrl: map['imageUrl'] as String? ?? '',
        rating: (map['rating'] as num?)?.toDouble() ?? 0,
        reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
        distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0,
        isOpenNow: map['isOpenNow'] as bool? ?? true,
        isIndoor: map['isIndoor'] as bool? ?? false,
      ),
      addedAt: _toDateTime(map['addedAt']) ?? DateTime.now(),
      visited: map['visited'] as bool? ?? false,
      visitedAt: _toDateTime(map['visitedAt']),
    );
  }

  final AttractionModel attraction;
  final DateTime addedAt;
  final bool visited;
  final DateTime? visitedAt;

  String get id => attraction.id;

  Map<String, dynamic> toMap() {
    return {
      'name': attraction.name,
      'category': attraction.category,
      'subtitleCategory': attraction.subtitleCategory,
      'description': attraction.description,
      'address': attraction.address,
      'imageUrl': attraction.imageUrl,
      'rating': attraction.rating,
      'reviewCount': attraction.reviewCount,
      'latitude': attraction.latitude,
      'longitude': attraction.longitude,
      'distanceMeters': attraction.distanceMeters,
      'isOpenNow': attraction.isOpenNow,
      'isIndoor': attraction.isIndoor,
      'addedAt': Timestamp.fromDate(addedAt),
      'visited': visited,
      'visitedAt': visitedAt == null ? null : Timestamp.fromDate(visitedAt!),
    };
  }

  VisitListItem markVisited(bool value, {DateTime? at}) {
    return VisitListItem(
      attraction: attraction,
      addedAt: addedAt,
      visited: value,
      visitedAt: value ? (at ?? DateTime.now()) : null,
    );
  }

  static DateTime? _toDateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
