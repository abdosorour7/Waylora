import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
    final arabic = Get.locale?.languageCode == 'ar';
    final value = distanceMeters < 1000
        ? '${distanceMeters.round()} ${arabic ? 'م' : 'm'}'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} ${arabic ? 'كم' : 'km'}';
    // Isolated, so an English place type next to it cannot pull the number
    // away from its Arabic unit.
    return arabic ? '\u2067$value\u2069' : value;
  }

  static String _normalizeForKeywordMatch(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
  }

  static bool isExplicitMuseumName(String name) {
    final normalized = _normalizeForKeywordMatch(name);
    return normalized.contains('museum') || normalized.contains('متحف');
  }

  /// Matches all Christian denominations & naming conventions in Egypt
  /// (Coptic Orthodox, Catholic, Protestant/Evangelical, Greek, Armenian,
  /// Maronite, Anglican, Syriac) in both English and Arabic.
  static bool isChurchName(String name, {String kinds = ''}) {
    final normalized = _normalizeForKeywordMatch(name);
    final normalizedKinds = kinds.toLowerCase();

    const churchKindTokens = [
      'church',
      'cathedral',
      'monastery',
      'chapel',
      'christian',
    ];
    if (churchKindTokens.any((k) => normalizedKinds.contains(k))) {
      return true;
    }

    const churchKeywords = [
      // English buildings & institutions
      'church',
      'cathedral',
      'monastery',
      'chapel',
      'convent',
      'basilica',
      'abbey',
      'priory',
      'parish',
      'diocese',
      'patriarchate',
      // Christian denominations in Egypt
      'coptic',
      'orthodox',
      'catholic',
      'protestant',
      'evangelical',
      'anglican',
      'episcopal',
      'armenian',
      'greek',
      'maronite',
      'melkite',
      'syriac',
      'chaldean',
      'franciscan',
      'jesuit',
      'salesian',
      'dominican',
      // Christian saint & Marian titles
      'virgin mary',
      'holy family',
      'archangel',
      'sacred heart',
      'good shepherd',
      'all saints',
      'holy trinity',
      'notre dame',
      'sainte',
      // Arabic Christian terms (all sects)
      'كنيسه',
      'كاتدرائيه',
      'القديس',
      'القديسه',
      'العذراء',
      'العدرا',
      'الملاك',
      'قبطي',
      'ارثوذكس',
      'كاثوليك',
      'انجيلي',
      'مارجرجس',
      'مارمينا',
      'مارمرقس',
      'ماري',
    ];
    if (churchKeywords.any((keyword) => normalized.contains(keyword))) {
      return true;
    }

    // Word-boundary checks so "st" / "saint" / "mar" don't match "street" or "market"
    if (RegExp(r'(^|[\s\.\-\(])saint([\s\.\-\)]|$)').hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'(^|[\s\-\(])st\.?([\s\-\)]|$)').hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'(^|[\s\-\(])(mar|mari|anba|deir)([\s\-\)]|$)')
        .hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'(^|\s)(ال)?دير(\s|$)').hasMatch(normalized)) {
      return true;
    }
    if (RegExp(r'(^|\s)(مار|الانبا)(\s|$)').hasMatch(normalized)) {
      return true;
    }

    return false;
  }

  static bool isMuslimSiteName(String name, {String kinds = ''}) {
    final normalized = _normalizeForKeywordMatch(name);
    final normalizedKinds = kinds.toLowerCase();

    const muslimKindTokens = [
      'mosque',
      'minaret',
      'islamic',
      'muslim',
    ];
    if (muslimKindTokens.any((k) => normalizedKinds.contains(k))) {
      return true;
    }

    const muslimKeywords = [
      'mosque',
      'masjid',
      'zawiya',
      'zawya',
      'khanqah',
      'madrasa',
      'shrine',
      'mausoleum',
      'al-azhar',
      'al azhar',
      'مسجد',
      'سيدنا',
      'الامام',
      'مقام',
      'ضريح',
      'السيده',
      'الازهر',
      'زاويه',
    ];
    if (muslimKeywords.any((keyword) => normalized.contains(keyword))) {
      return true;
    }
    return RegExp(r'(^|\s)(ال)?جامع(\s|$)').hasMatch(normalized);
  }

  static bool isSynagogueName(String name, {String kinds = ''}) {
    final normalized = _normalizeForKeywordMatch(name);
    final normalizedKinds = kinds.toLowerCase();
    return normalizedKinds.contains('synagogue') ||
        normalized.contains('synagogue') ||
        normalized.contains('معبد يهودي');
  }

  /// Re-evaluates religious/museum classification on incoming & cached items.
  AttractionModel withNormalizedCategory({String kinds = ''}) {
    if (isExplicitMuseumName(name)) return this;
    // Check Church BEFORE Muslim sites so "كنيسة السيدة العذراء" (Virgin Mary)
    // is never misclassified by the shared word "السيدة".
    if (isChurchName(name, kinds: kinds)) {
      return copyWith(
        category: 'Religious Sites',
        subtitleCategory: 'Church',
        isIndoor: true,
      );
    } else if (isMuslimSiteName(name, kinds: kinds)) {
      return copyWith(
        category: 'Religious Sites',
        subtitleCategory: 'Mosque',
        isIndoor: true,
      );
    } else if (isSynagogueName(name, kinds: kinds)) {
      return copyWith(
        category: 'Religious Sites',
        subtitleCategory: 'Synagogue',
        isIndoor: true,
      );
    }
    return this;
  }

  bool get isChurch =>
      subtitleCategory.trim().toLowerCase() == 'church' || isChurchName(name);

  bool get isMosque =>
      !isChurch &&
          (subtitleCategory.trim().toLowerCase() == 'mosque' ||
              isMuslimSiteName(name));

  /// Unified category-specific icon used across Home, Map, Discovery, and Details.
  IconData get categoryIcon {
    switch (category.trim().toLowerCase()) {
      case 'history':
        return Icons.account_balance_rounded;
      case 'museums':
        return Icons.museum_rounded;
      case 'religious sites':
        if (isChurch) {
          return Icons.church_rounded;
        } else if (isMosque) {
          return Icons.mosque_rounded;
        } else if (isSynagogueName(name)) {
          return Icons.synagogue_rounded;
        }
        return Icons.account_balance_rounded;
      case 'nature':
        return Icons.park_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'food':
        return Icons.restaurant_rounded;
      default:
        return Icons.explore_rounded;
    }
  }

  /// Category-specific accent color for map pins and fallback badges.
  Color get categoryColor => const Color(0xFF147D73);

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

    final imageUrl =
    photoName != null ? PlacesApiConstants.buildPhotoUrl(photoName) : '';

    final types = (json['types'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final primaryType = json['primaryType']?.toString() ?? '';

    final displayName = json['displayName'] as Map<String, dynamic>?;
    final editorial = json['editorialSummary'] as Map<String, dynamic>?;
    final placeName = displayName?['text']?.toString() ?? 'Unknown Place';

    final (:category, :subtitle) = _mapGoogleTypeToCategory(
      primaryType,
      types,
      name: placeName,
    );
    final isIndoor = _inferIsIndoor(primaryType, types, category);
    final rating = (json['rating'] as num?)?.toDouble() ?? 4.5;

    final openingHours = json['currentOpeningHours'] as Map<String, dynamic>?;
    final isOpenNow = openingHours?['openNow'] as bool? ?? true;

    return AttractionModel(
      id: json['id']?.toString() ?? '',
      name: placeName,
      category: category,
      subtitleCategory: subtitle,
      description:
      editorial?['text']?.toString() ?? 'Popular local destination in Cairo.',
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

  static ({String category, String subtitle})? _classifySingleType(
      String type,
      ) {
    switch (type) {
      case 'church':
        return (category: 'Religious Sites', subtitle: 'Church');
      case 'mosque':
        return (category: 'Religious Sites', subtitle: 'Mosque');
      case 'synagogue':
        return (category: 'Religious Sites', subtitle: 'Synagogue');
      case 'hindu_temple':
      case 'place_of_worship':
        return (category: 'Religious Sites', subtitle: 'Religious Site');
      case 'museum':
      case 'art_gallery':
        return (category: 'Museums', subtitle: 'Museums');
      case 'restaurant':
      case 'cafe':
      case 'bakery':
      case 'meal_takeaway':
        return (category: 'Food', subtitle: 'Food');
      case 'park':
      case 'national_park':
      case 'botanical_garden':
      case 'garden':
        return (category: 'Nature', subtitle: 'Nature');
      case 'shopping_mall':
      case 'market':
      case 'bazaar':
      case 'department_store':
        return (category: 'Shopping', subtitle: 'Shopping');
      case 'historical_landmark':
      case 'monument':
      case 'cultural_landmark':
        return (category: 'History', subtitle: 'History');
      default:
        return null;
    }
  }

  static ({String category, String subtitle}) _mapGoogleTypeToCategory(
      String primaryType,
      List<String> types, {
        String name = '',
      }) {
    final normalizedPrimary = primaryType.trim().toLowerCase();

    if (!isExplicitMuseumName(name)) {
      if (isChurchName(name)) {
        return (category: 'Religious Sites', subtitle: 'Church');
      } else if (isMuslimSiteName(name)) {
        return (category: 'Religious Sites', subtitle: 'Mosque');
      }
    }

    final primaryMatch = _classifySingleType(normalizedPrimary);
    if (primaryMatch != null) return primaryMatch;

    final all = {
      normalizedPrimary,
      ...types.map((t) => t.trim().toLowerCase()),
    };
    if (all.contains('church')) {
      return (category: 'Religious Sites', subtitle: 'Church');
    } else if (all.contains('mosque')) {
      return (category: 'Religious Sites', subtitle: 'Mosque');
    } else if (all.any(
          (t) => _classifySingleType(t)?.category == 'Religious Sites',
    )) {
      return (category: 'Religious Sites', subtitle: 'Religious Site');
    }

    if (all.any((t) => _classifySingleType(t)?.category == 'Museums')) {
      return (category: 'Museums', subtitle: 'Museums');
    }
    if (all.any((t) => _classifySingleType(t)?.category == 'Food')) {
      return (category: 'Food', subtitle: 'Food');
    }
    if (all.any((t) => _classifySingleType(t)?.category == 'Nature')) {
      return (category: 'Nature', subtitle: 'Nature');
    }
    if (all.any((t) => _classifySingleType(t)?.category == 'Shopping')) {
      return (category: 'Shopping', subtitle: 'Shopping');
    }
    return (category: 'History', subtitle: 'History');
  }

  static bool _inferIsIndoor(
      String primaryType,
      List<String> types,
      String mappedCategory,
      ) {
    if (mappedCategory == 'Religious Sites' || mappedCategory == 'Museums') {
      return true;
    }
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
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double deg) => deg * (pi / 180.0);
}