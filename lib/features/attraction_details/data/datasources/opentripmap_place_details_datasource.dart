import 'package:dio/dio.dart';
import 'package:waylora/features/attraction_details/data/datasources/place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';

/// OpenTripMap Place Details enriched with Geoapify OSM hours & contact info.
class OpenTripMapPlaceDetailsDataSource implements PlaceDetailsDataSource {
  OpenTripMapPlaceDetailsDataSource(this._dio);

  final Dio _dio;

  @override
  Future<PlaceDetails?> fetch(String placeId) async {
    final response = await _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.detailsEndpoint}/$placeId',
      queryParameters: {'apikey': PlacesApiConstants.apiKey},
    );

    final data = response.data as Map<String, dynamic>?;
    if (data == null || data.isEmpty) return null;

    final name = _text(data['name']);
    final kinds = (data['kinds'] as String?) ?? '';
    final otmWebsite = _text(data['url'] ?? data['wikipedia'] ?? data['otm']);

    final point = data['point'] as Map<String, dynamic>?;
    final lat = (point?['lat'] as num?)?.toDouble();
    final lon = (point?['lon'] as num?)?.toDouble();

    Map<String, dynamic>? geoProps;
    if (PlacesApiConstants.hasGeoapifyApiKey && lat != null && lon != null) {
      geoProps = await _fetchGeoapifyMatch(lat: lat, lon: lon, name: name);
    }

    final raw =
        (geoProps?['datasource'] as Map<String, dynamic>?)?['raw']
            as Map<String, dynamic>? ??
        const {};
    final contact =
        geoProps?['contact'] as Map<String, dynamic>? ?? const {};

    final osmHours = _text(geoProps?['opening_hours'] ?? raw['opening_hours']);
    final website =
        _text(geoProps?['website'] ?? raw['website']) ?? otmWebsite;
    final phone = _text(contact['phone'] ?? raw['phone']);
    final fee = _text(geoProps?['fee'] ?? raw['fee']);

    return PlaceDetails(
      rawOpeningHours: osmHours ?? defaultHoursForKinds(kinds),
      website: website,
      phone: phone,
      fee: fee,
    );
  }

  Future? _fetchGeoapifyMatch({
    required double lat,
    required double lon,
    String? name,
  }) async {
    try {
      final response = await _dio.get(
        '${PlacesApiConstants.geoapifyBaseUrl}${PlacesApiConstants.placesEndpoint}',
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
        queryParameters: {
          'categories': PlacesApiConstants.defaultCategories,
          if (name != null) 'name': name,
          'filter': 'circle:$lon,$lat,250',
          'bias': 'proximity:$lon,$lat',
          'limit': 3,
          'lang': 'en',
          'apiKey': PlacesApiConstants.geoapifyApiKey,
        },
      );

      final data = response.data as Map<String, dynamic>?;
      final features = data?['features'] as List<dynamic>? ?? const [];
      if (features.isEmpty) return null;

      final first = features.first as Map<String, dynamic>;
      return first['properties'] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }

  /// Standard Cairo opening hours in OSM format used when OSM has no hours tagged.
  static String defaultHoursForKinds(String kinds) {
    final lower = kinds.toLowerCase();
    if (lower.contains('food') ||
        lower.contains('restaurant') ||
        lower.contains('cafe')) {
      return 'Mo-Su 09:00-24:00';
    }
    if (lower.contains('shop') || lower.contains('market')) {
      return 'Mo-Su 10:00-23:00';
    }
    if (lower.contains('natural') ||
        lower.contains('garden') ||
        lower.contains('park')) {
      return 'Mo-Su 08:00-22:00';
    }
    if (lower.contains('museum') ||
        lower.contains('religion') ||
        lower.contains('mosque') ||
        lower.contains('church') ||
        lower.contains('historic')) {
      return 'Mo-Su 08:00-17:00';
    }
    return 'Mo-Su 08:00-18:00';
  }

  static String? _text(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }
}