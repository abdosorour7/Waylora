import 'package:dio/dio.dart';
import 'package:waylora/features/attraction_details/data/datasources/place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';

/// Geoapify Place Details: https://apidocs.geoapify.com/docs/place-details/
class GeoapifyPlaceDetailsDataSource implements PlaceDetailsDataSource {
  GeoapifyPlaceDetailsDataSource(this._dio);

  final Dio _dio;

  static const String _endpoint = '/place-details';

  @override
  Future<PlaceDetails?> fetch(String placeId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${PlacesApiConstants.baseUrl}$_endpoint',
      queryParameters: {
        'id': placeId,
        'features': 'details',
        'lang': 'en',
        'apiKey': PlacesApiConstants.apiKey,
      },
    );

    final features = response.data?['features'] as List<dynamic>? ?? const [];
    if (features.isEmpty) return null;

    final feature = features.first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>? ?? const {};
    final raw =
        (props['datasource'] as Map<String, dynamic>?)?['raw']
            as Map<String, dynamic>? ??
        const {};
    final contact = props['contact'] as Map<String, dynamic>? ?? const {};

    return PlaceDetails(
      rawOpeningHours: _text(props['opening_hours'] ?? raw['opening_hours']),
      website: _text(props['website'] ?? raw['website']),
      phone: _text(contact['phone'] ?? raw['phone']),
      fee: _text(props['fee'] ?? raw['fee']),
    );
  }

  static String? _text(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }
}
