import 'package:dio/dio.dart';
import 'package:waylora/features/attraction_details/data/datasources/opentripmap_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

import '../../constants/places_api_constants.dart';
import '../models/attraction_model.dart';

class PlacesRemoteDataSource {
  final Dio _dio;
  final Map<String, Map<String, dynamic>> _detailsCache = {};

  PlacesRemoteDataSource(this._dio);

  Future<List<AttractionModel>> fetchNearbyAttractions({
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    double radiusMeters = 5000,
    CancelToken? cancelToken,
  }) async {
    final otmFuture = _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.radiusEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'radius': radiusMeters.round(),
        'lon': lng,
        'lat': lat,
        'kinds': PlacesApiConstants.defaultKinds,
        'rate': 2,
        'limit': 15,
        'format': 'json',
        'apikey': PlacesApiConstants.apiKey,
      },
    );

    final geoHoursFuture = _fetchGeoapifyOpeningHours(
      lat: lat,
      lng: lng,
      radiusMeters: radiusMeters,
      cancelToken: cancelToken,
    );

    final response = await otmFuture;
    final geoHoursByName = await geoHoursFuture;

    final rawList = _extractList(response.data);
    return _hydrateAttractions(
      rawList,
      geoHoursByName: geoHoursByName,
      cancelToken: cancelToken,
    );
  }

  Future<List<AttractionModel>> searchAttractions({
    required String query,
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    CancelToken? cancelToken,
  }) async {
    final cleanQuery = query.trim();

    final otmFuture = _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.autosuggestEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'name': cleanQuery,
        'radius': 15000,
        'lon': lng,
        'lat': lat,
        'kinds': PlacesApiConstants.defaultKinds,
        'limit': 15,
        'format': 'json',
        'apikey': PlacesApiConstants.apiKey,
      },
    );

    final geoHoursFuture = _fetchGeoapifyOpeningHours(
      lat: lat,
      lng: lng,
      radiusMeters: 15000,
      query: cleanQuery,
      cancelToken: cancelToken,
    );

    final response = await otmFuture;
    final geoHoursByName = await geoHoursFuture;

    final rawList = _extractList(response.data);
    return _hydrateAttractions(
      rawList,
      geoHoursByName: geoHoursByName,
      cancelToken: cancelToken,
    );
  }

  Future _fetchGeoapifyOpeningHours({
    required double lat,
    required double lng,
    required double radiusMeters,
    String? query,
    CancelToken? cancelToken,
  }) async {
    if (!PlacesApiConstants.hasGeoapifyApiKey) return const {};

    try {
      final response = await _dio.get(
        '${PlacesApiConstants.geoapifyBaseUrl}${PlacesApiConstants.placesEndpoint}',
        cancelToken: cancelToken,
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
        queryParameters: {
          'categories': PlacesApiConstants.defaultCategories,
          if (query != null && query.isNotEmpty) 'name': query,
          'filter': 'circle:$lng,$lat,${radiusMeters.round()}',
          'bias': 'proximity:$lng,$lat',
          'limit': 30,
          'lang': 'en',
          'apiKey': PlacesApiConstants.geoapifyApiKey,
        },
      );

      final data = response.data as Map<String, dynamic>?;
      final features = data?['features'] as List<dynamic>? ?? const [];
      final hoursMap = <String, String>{};

      for (final item in features) {
        final feature = item as Map<String, dynamic>;
        final props = feature['properties'] as Map<String, dynamic>? ?? const {};
        final name = (props['name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;

        final raw =
            (props['datasource'] as Map<String, dynamic>?)?['raw']
                as Map<String, dynamic>? ??
            const {};
        final openingHours =
            (props['opening_hours'] ?? raw['opening_hours'])?.toString().trim();

        if (openingHours != null && openingHours.isNotEmpty) {
          hoursMap[_normalizeName(name)] = openingHours;
        }
      }

      return hoursMap;
    } catch (_) {
      return const {};
    }
  }

  List _extractList(dynamic data) {
    if (data is List) {
      return data.whereType().toList();
    }
    return const [];
  }

  Future<List<AttractionModel>> _hydrateAttractions(
    List items, {
    required Map<String, String> geoHoursByName,
    CancelToken? cancelToken,
  }) async {
    final validItems = items.where((item) {
      final name = (item['name'] as String?)?.trim() ?? '';
      final xid = (item['xid'] as String?)?.trim() ?? '';
      return name.isNotEmpty && xid.isNotEmpty;
    }).toList();

    final results = <AttractionModel>[];
    const batchSize = 4;

    for (var i = 0; i < validItems.length; i += batchSize) {
      if (cancelToken?.isCancelled ?? false) break;

      final batch = validItems.skip(i).take(batchSize).toList();
      final hydrated = await Future.wait(
        batch.map(
          (item) => _buildAttraction(
            item,
            geoHoursByName: geoHoursByName,
            cancelToken: cancelToken,
          ),
        ),
      );
      results.addAll(hydrated.whereType<AttractionModel>());
    }

    return results;
  }

  Future<AttractionModel?> _buildAttraction(
    Map<String, dynamic> item, {
    required Map<String, String> geoHoursByName,
    CancelToken? cancelToken,
  }) async {
    final xid = (item['xid'] as String).trim();
    final name = (item['name'] as String).trim();
    final kinds = (item['kinds'] as String?) ?? '';
    final distance = (item['dist'] as num?)?.toDouble() ?? 0.0;
    final rate = (item['rate'] as num?)?.toInt() ?? 1;

    final point = item['point'] as Map<String, dynamic>? ?? const {};
    final lat =
        (point['lat'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLat;
    final lon =
        (point['lon'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLng;

    final details = await _fetchDetails(xid, cancelToken: cancelToken);

    final category = _mapCategory(kinds);
    final subtitleCategory = _mapSubtitle(category);
    final isIndoor = _inferIsIndoor(kinds, category);

    final preview = details?['preview'] as Map<String, dynamic>?;
    final rawImage = (preview?['source'] as String?)?.trim();
    final imageUrl =
        (rawImage != null && rawImage.startsWith('http')) ? rawImage : '';

    final address = _formatAddress(details?['address']);

    final wiki = details?['wikipedia_extracts'] as Map<String, dynamic>?;
    final wikiText = (wiki?['text'] as String?)?.trim();
    final description = (wikiText != null && wikiText.isNotEmpty)
        ? wikiText
        : 'Discover $name in $address.';

    final rawHours =
        geoHoursByName[_normalizeName(name)] ??
        OpenTripMapPlaceDetailsDataSource.defaultHoursForKinds(kinds);
    final isOpenNow =
        OpeningHoursParser.tryParse(rawHours)?.isOpenAt(DateTime.now()) ??
        false;

    return AttractionModel(
      id: xid,
      name: name,
      category: category,
      subtitleCategory: subtitleCategory,
      description: description,
      address: address,
      imageUrl: imageUrl,
      rating: _mapRateToRating(rate),
      reviewCount: 0,
      latitude: lat,
      longitude: lon,
      distanceMeters: distance,
      isOpenNow: isOpenNow,
      isIndoor: isIndoor,
      isRecommended: rate >= 3,
    );
  }

  Future? _fetchDetails(
    String xid, {
    CancelToken? cancelToken,
  }) async {
    if (_detailsCache.containsKey(xid)) {
      return _detailsCache[xid];
    }

    try {
      final response = await _dio.get(
        '${PlacesApiConstants.baseUrl}${PlacesApiConstants.detailsEndpoint}/$xid',
        cancelToken: cancelToken,
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
        queryParameters: {'apikey': PlacesApiConstants.apiKey},
      );

      final data = response.data as Map<String, dynamic>?;
      if (data != null) {
        _detailsCache[xid] = data;
      }
      return data;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  String _normalizeName(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^the '), '');

  String _formatAddress(dynamic rawAddress) {
    if (rawAddress is! Map<String, dynamic>) return 'Cairo, Egypt';

    final parts = <String>[
      if (rawAddress['road'] != null) rawAddress['road'].toString().trim(),
      if (rawAddress['suburb'] != null) rawAddress['suburb'].toString().trim(),
      if (rawAddress['city'] != null) rawAddress['city'].toString().trim(),
      if (rawAddress['country'] != null)
        rawAddress['country'].toString().trim(),
    ].where((p) => p.isNotEmpty).toList();

    return parts.isNotEmpty ? parts.join(', ') : 'Cairo, Egypt';
  }

  double _mapRateToRating(int rate) {
    if (rate >= 7) return 4.9;
    if (rate >= 3) return 4.7;
    if (rate >= 2) return 4.5;
    return 4.3;
  }

  String _mapCategory(String kinds) {
    final lower = kinds.toLowerCase();
    if (lower.contains('museum')) return 'Museums';
    if (lower.contains('religion') ||
        lower.contains('mosque') ||
        lower.contains('church')) {
      return 'Religious Sites';
    }
    if (lower.contains('natural') ||
        lower.contains('garden') ||
        lower.contains('park')) {
      return 'Nature';
    }
    if (lower.contains('food') ||
        lower.contains('restaurant') ||
        lower.contains('cafe')) {
      return 'Food';
    }
    if (lower.contains('shop') || lower.contains('market')) {
      return 'Shopping';
    }
    return 'History';
  }

  String _mapSubtitle(String category) {
    switch (category) {
      case 'Museums':
        return 'Museums & Culture';
      case 'Religious Sites':
        return 'Religious Sites';
      case 'Nature':
        return 'Nature & Parks';
      case 'Food':
        return 'Food & Cafes';
      case 'Shopping':
        return 'Shopping & Bazaars';
      default:
        return 'History & Landmarks';
    }
  }

  bool _inferIsIndoor(String kinds, String category) {
    final lower = kinds.toLowerCase();
    if (lower.contains('museum') ||
        lower.contains('cafe') ||
        lower.contains('restaurant') ||
        lower.contains('church') ||
        lower.contains('mosque')) {
      return true;
    }
    return category == 'Museums' || category == 'Food';
  }
}