import 'dart:math';
import '../../constants/places_api_constants.dart';

class AttractionModel {
  final String id;
  final String name;
  final String category;
  final String subtitleCategory;
  final String description;
  final String address;
  final String imageUrl;
  final double rating;
  final int reviewCount;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final bool isOpenNow;
  final bool isIndoor;
  final bool isRecommended;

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
  });

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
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
