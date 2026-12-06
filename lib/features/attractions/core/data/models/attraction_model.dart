import 'dart:math';
import 'package:hive/hive.dart';
import 'package:latlong2/latlong.dart';
import '../../constants/places_api_constants.dart';

part 'attraction_model.g.dart';

@HiveType(typeId: 0)
class AttractionModel {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String category;

  @HiveField(3)
  final String subtitleCategory;

  @HiveField(4)
  final String description;

  @HiveField(5)
  final String address;

  @HiveField(6)
  final String imageUrl;

  @HiveField(7)
  final double rating;

  @HiveField(8)
  final int reviewCount;

  @HiveField(9)
  final double latitude;

  @HiveField(10)
  final double longitude;

  @HiveField(11)
  final double distanceMeters;

  @HiveField(12)
  final bool isOpenNow;

  @HiveField(13)
  final bool isIndoor;

  @HiveField(14)
  final bool isRecommended;

  @HiveField(15)
  final double geofenceRadiusMeters;

  @HiveField(16)
  final bool isInVisitList;

  @HiveField(17)
  final bool isVisited;

  const AttractionModel({
    required this.id,
    required this.name,
    required this.category,
    required this.subtitleCategory,
    required this.description,
    required this.address,
    required this.imageUrl,
    required this.rating,
    required this.reviewCount,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.isOpenNow,
    required this.isIndoor,
    this.isRecommended = false,
    this.geofenceRadiusMeters = 150.0,
    this.isInVisitList = false,
    this.isVisited = false,
  });

  LatLng get coordinates => LatLng(latitude, longitude);

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  AttractionModel copyWith({
    String? id,
    String? name,
    String? category,
    String? subtitleCategory,
    String? description,
    String? address,
    String? imageUrl,
    double? rating,
    int? reviewCount,
    double? latitude,
    double? longitude,
    double? distanceMeters,
    bool? isOpenNow,
    bool? isIndoor,
    bool? isRecommended,
    double? geofenceRadiusMeters,
    bool? isInVisitList,
    bool? isVisited,
  }) {
    return AttractionModel(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      subtitleCategory: subtitleCategory ?? this.subtitleCategory,
      description: description ?? this.description,
      address: address ?? this.address,
      imageUrl: imageUrl ?? this.imageUrl,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      isOpenNow: isOpenNow ?? this.isOpenNow,
      isIndoor: isIndoor ?? this.isIndoor,
      isRecommended: isRecommended ?? this.isRecommended,
      geofenceRadiusMeters: geofenceRadiusMeters ?? this.geofenceRadiusMeters,
      isInVisitList: isInVisitList ?? this.isInVisitList,
      isVisited: isVisited ?? this.isVisited,
    );
  }

  factory AttractionModel.fromGooglePlaceJson(
      Map<String, dynamic> json, {
        double userLat = PlacesApiConstants.defaultLat,
        double userLng = PlacesApiConstants.defaultLng,
      }) {
    final location = json['location'] as Map<String, dynamic>? ?? {};
    final lat = (location['latitude'] as num?)?.toDouble() ?? userLat;
    final lng = (location['longitude'] as num?)?.toDouble() ?? userLng;

    final photos = json['photos'] as List<dynamic>? ?? [];
    final photoName = photos.isNotEmpty
        ? (photos.first as Map<String, dynamic>)['name'] as String?
        : null;

    final imageUrl = photoName != null
        ? PlacesApiConstants.buildPhotoUrl(photoName)
        : '';

    final types = (json['types'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final primaryType = json['primaryType']?.toString() ?? '';

    final mappedCategory = _mapGoogleTypeToCategory(primaryType, types);
    final isIndoor = _inferIsIndoor(primaryType, types);
    final rating = (json['rating'] as num?)?.toDouble() ?? 4.5;

    final openingHours = json['currentOpeningHours'] as Map<String, dynamic>?;
    final isOpenNow = openingHours?['openNow'] as bool? ?? true;

    final displayName = json['displayName'] as Map<String, dynamic>?;
    final editorial = json['editorialSummary'] as Map<String, dynamic>?;

    return AttractionModel(
      id: json['id']?.toString() ?? '',
      name: displayName?['text']?.toString() ?? 'Unknown Place',
      category: mappedCategory,
      subtitleCategory: mappedCategory,
      description:
      editorial?['text']?.toString() ??
          'Popular local destination in Cairo.',
      address: json['formattedAddress']?.toString() ?? 'Cairo, Egypt',
      imageUrl: imageUrl,
      rating: rating,
      reviewCount: (json['userRatingCount'] as num?)?.toInt() ?? 0,
      latitude: lat,
      longitude: lng,
      distanceMeters: _calculateDistanceMeters(userLat, userLng, lat, lng),
      isOpenNow: isOpenNow,
      isIndoor: isIndoor,
      isRecommended: rating >= 4.6,
    );
  }

  static String _mapGoogleTypeToCategory(
      String primaryType,
      List<String> types,
      ) {
    final all = {primaryType, ...types};
    if (all.contains('museum') || all.contains('art_gallery')) return 'Museums';
    if (all.contains('historical_landmark') || all.contains('monument')) {
      return 'History';
    }
    if (all.contains('restaurant') || all.contains('cafe')) return 'Food';
    if (all.contains('park') || all.contains('national_park')) return 'Nature';
    if (all.contains('mosque') ||
        all.contains('church') ||
        all.contains('place_of_worship')) {
      return 'Religious Sites';
    }
    if (all.contains('shopping_mall') || all.contains('market')) {
      return 'Shopping';
    }
    return 'History';
  }

  static bool _inferIsIndoor(String primaryType, List<String> types) {
    final all = {primaryType, ...types};
    const indoorTypes = {
      'museum',
      'art_gallery',
      'shopping_mall',
      'restaurant',
      'cafe',
      'mosque',
      'church',
    };
    return all.any(indoorTypes.contains);
  }

  static double _calculateDistanceMeters(
      double lat1,
      double lng1,
      double lat2,
      double lng2,
      ) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
            cos(_toRadians(lat1)) *
                cos(_toRadians(lat2)) *
                sin(dLng / 2) *
                sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double deg) => deg * (pi / 180.0);
}