import 'package:dio/dio.dart';

import '../../constants/places_api_constants.dart';
import '../models/attraction_model.dart';

class PlacesRemoteDataSource {
  final Dio _dio;

  PlacesRemoteDataSource(this._dio);

  Future<List<AttractionModel>> fetchNearbyAttractions({
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    double radiusMeters = 5000,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.placesEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'categories': PlacesApiConstants.defaultCategories,
        'filter': 'circle:$lng,$lat,${radiusMeters.round()}',
        'bias': 'proximity:$lng,$lat',
        'limit': 20,
        'lang': 'en',
        'apiKey': PlacesApiConstants.apiKey,
      },
    );

    return _parseGeoapifyFeatures(response.data);
  }

  Future<List<AttractionModel>> searchAttractions({
    required String query,
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.placesEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'categories': PlacesApiConstants.defaultCategories,
        'name': query.trim(),
        'filter': 'circle:$lng,$lat,15000',
        'bias': 'proximity:$lng,$lat',
        'limit': 20,
        'lang': 'en',
        'apiKey': PlacesApiConstants.apiKey,
      },
    );

    return _parseGeoapifyFeatures(response.data);
  }

  List<AttractionModel> _parseGeoapifyFeatures(dynamic data) {
    final features =
        (data as Map<String, dynamic>?)?['features'] as List<dynamic>? ?? [];
    final results = <AttractionModel>[];

    for (var i = 0; i < features.length; i++) {
      final feature = features[i] as Map<String, dynamic>;
      final props = feature['properties'] as Map<String, dynamic>? ?? {};

      final name = (props['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;

      final rawCategories = (props['categories'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();

      final category = _mapCategory(rawCategories);
      final subtitleCategory = _mapSubtitle(category);
      final isIndoor = _inferIsIndoor(rawCategories, category);

      final address =
          (props['formatted'] as String?)?.trim() ??
          (props['address_line2'] as String?)?.trim() ??
          'Cairo, Egypt';

      final placeId = (props['place_id'] as String?)?.trim() ?? 'geo_$i';
      final lat =
          (props['lat'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLat;
      final lon =
          (props['lon'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLng;
      final distance = (props['distance'] as num?)?.toDouble() ?? 0.0;

      // Use direct image URL if Geoapify provides one; otherwise empty string for placeholder
      final wikiAndMedia =
          props['wiki_and_media'] as Map<String, dynamic>? ?? {};
      final directImage = (wikiAndMedia['image'] as String?)?.trim();
      final imageUrl = (directImage != null && directImage.startsWith('http'))
          ? directImage
          : '';

      results.add(
        AttractionModel(
          id: placeId,
          name: name,
          category: category,
          subtitleCategory: subtitleCategory,
          description: 'Discover $name in $address.',
          address: address,
          imageUrl: imageUrl,
          rating: 4.5,
          reviewCount: 0,
          latitude: lat,
          longitude: lon,
          distanceMeters: distance,
          isOpenNow: true,
          isIndoor: isIndoor,
          isRecommended: i < 5,
        ),
      );
    }

    return results;
  }

  String _mapCategory(List<String> categories) {
    final joined = categories.join(',').toLowerCase();
    if (joined.contains('museum')) return 'Museums';
    if (joined.contains('park') ||
        joined.contains('natural') ||
        joined.contains('garden')) {
      return 'Nature';
    }
    if (joined.contains('catering') ||
        joined.contains('restaurant') ||
        joined.contains('cafe')) {
      return 'Food';
    }
    return 'History';
  }

  String _mapSubtitle(String category) {
    switch (category) {
      case 'Museums':
        return 'Museums & Culture';
      case 'Nature':
        return 'Nature & Parks';
      case 'Food':
        return 'Food & Cafes';
      default:
        return 'History & Landmarks';
    }
  }

  bool _inferIsIndoor(List<String> categories, String category) {
    final joined = categories.join(',').toLowerCase();
    if (joined.contains('museum') ||
        joined.contains('cafe') ||
        joined.contains('restaurant')) {
      return true;
    }
    return category == 'Museums' || category == 'Food';
  }
}
