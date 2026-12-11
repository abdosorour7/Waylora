import 'package:dio/dio.dart';

import '../../constants/places_api_constants.dart';

class WeatherInfo {
  final int temperatureCelsius;
  final int weatherCode;
  final bool isDay;

  const WeatherInfo({
    required this.temperatureCelsius,
    required this.weatherCode,
    required this.isDay,
  });

  bool get isRainy => weatherCode >= 51;
  bool get isHot => temperatureCelsius >= 30;
  bool get suggestIndoor => isHot || isRainy;
}

class WeatherRemoteDataSource {
  final Dio _dio;

  WeatherRemoteDataSource(this._dio);

  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  Future<WeatherInfo?> fetchCurrentWeather({
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
  }) async {
    try {
      final response = await _dio.get(
        _baseUrl,
        options: Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
        queryParameters: {
          'latitude': lat,
          'longitude': lng,
          'current': 'temperature_2m,weather_code,is_day',
          'timezone': 'auto',
        },
      );

      final data = response.data as Map<String, dynamic>?;
      final current = data?['current'] as Map<String, dynamic>?;
      if (current == null) return null;

      final temp = (current['temperature_2m'] as num?)?.round();
      if (temp == null) return null;

      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      final isDay = (current['is_day'] as num?)?.toInt() != 0;

      return WeatherInfo(
        temperatureCelsius: temp,
        weatherCode: code,
        isDay: isDay,
      );
    } catch (_) {
      return null;
    }
  }
}