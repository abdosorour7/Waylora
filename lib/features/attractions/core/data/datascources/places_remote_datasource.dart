import 'package:dio/dio.dart';
import '../../constants/places_api_constants.dart';
import '../models/attraction_model.dart';

class PlacesRemoteDataSource {
  final Dio _dio;

  PlacesRemoteDataSource(this._dio);

  Options get _headers => Options(
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': PlacesApiConstants.apiKey,
      'X-Goog-FieldMask': PlacesApiConstants.fieldMask,
    },
  );
  Future<List<AttractionModel>> fetchNearbyAttractions({
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    double radiusMeters = 5000,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.post(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.searchNearbyEndpoint}',
      options: _headers,
      cancelToken: cancelToken,
      data: {
        'includedTypes': [
          'tourist_attraction',
          'museum',
          'historical_landmark',
          'park',
        ],
        'maxResultCount': 15,
        'locationRestriction': {
          'circle': {
            'center': {'latitude': lat, 'longitude': lng},
            'radius': radiusMeters,
          },
        },
      },
    );

    final places = response.data['places'] as List<dynamic>? ?? [];
    return places
        .map(
          (json) => AttractionModel.fromGooglePlaceJson(
            json as Map<String, dynamic>,
            userLat: lat,
            userLng: lng,
          ),
        )
        .toList();
  }

  Future<List<AttractionModel>> searchAttractions({
    required String query,
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.post(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.searchTextEndpoint}',
      options: _headers,
      cancelToken: cancelToken,
      data: {
        'textQuery': '$query in Cairo, Egypt',
        'maxResultCount': 15,
        'locationBias': {
          'circle': {
            'center': {'latitude': lat, 'longitude': lng},
            'radius': 15000.0,
          },
        },
      },
    );

    final places = response.data['places'] as List<dynamic>? ?? [];
    return places
        .map(
          (json) => AttractionModel.fromGooglePlaceJson(
            json as Map<String, dynamic>,
            userLat: lat,
            userLng: lng,
          ),
        )
        .toList();
  }
}
