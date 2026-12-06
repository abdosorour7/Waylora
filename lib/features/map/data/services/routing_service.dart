import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';

enum TravelMode { foot, driving }

class RouteResult {
  final List<LatLng> points;
  final double distanceMeters;
  final int durationSeconds;
  final bool isOfflineFallback;
  final bool fromCache;

  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.isOfflineFallback = false,
    this.fromCache = false,
  });

  String get formattedDistance => distanceMeters < 1000
      ? '${distanceMeters.round()} m'
      : '${(distanceMeters / 1000).toStringAsFixed(1)} km';

  String get formattedDuration {
    final minutes = (durationSeconds / 60).ceil();
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
  }
}

class RoutingService {
  RoutingService({
    required SpatialRepository spatialRepository,
    Dio? dio,
  })  : _spatialRepository = spatialRepository,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 8),
              ),
            );

  final SpatialRepository _spatialRepository;
  final Dio _dio;

  /// Fetches street-snapped polyline (or Hive cached polyline) and computes
  /// accurate travel duration for the selected [TravelMode].
  Future<RouteResult> getRoute({
    required LatLng origin,
    required AttractionModel destination,
    TravelMode mode = TravelMode.foot,
  }) async {
    final profile = mode == TravelMode.foot ? 'foot' : 'driving';
    final cacheKey =
        '${origin.latitude.toStringAsFixed(4)},${origin.longitude.toStringAsFixed(4)}_${profile}_${destination.id}';

    final cachedPoints = await _spatialRepository.getCachedRoute(cacheKey);
    if (cachedPoints != null && cachedPoints.length >= 2) {
      final dist = _polylineDistanceMeters(cachedPoints);
      return RouteResult(
        points: cachedPoints,
        distanceMeters: dist,
        durationSeconds: _estimateDurationSeconds(dist, mode),
        fromCache: true,
      );
    }

    try {
      final url =
          'https://router.project-osrm.org/route/v1/$profile/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}'
          '?overview=full&geometries=geojson';

      final response = await _dio.get(url);
      final routes = response.data?['routes'] as List<dynamic>? ?? const [];

      if (routes.isNotEmpty) {
        final primary = routes.first as Map<String, dynamic>;
        final geometry = primary['geometry'] as Map<String, dynamic>? ?? const {};
        final coords = geometry['coordinates'] as List<dynamic>? ?? const [];

        final points = coords.map((pair) {
          final p = pair as List<dynamic>;
          return LatLng(
            (p[1] as num).toDouble(),
            (p[0] as num).toDouble(),
          );
        }).toList(growable: false);

        if (points.length >= 2) {
          await _spatialRepository.saveCachedRoute(cacheKey, points);
          final distance =
              (primary['distance'] as num?)?.toDouble() ??
                  _polylineDistanceMeters(points);

          return RouteResult(
            points: points,
            distanceMeters: distance,
            durationSeconds: _estimateDurationSeconds(distance, mode),
          );
        }
      }
    } catch (_) {
      // Offline / timeout -> fall back to direct Haversine segment below.
    }

    final fallbackPoints = <LatLng>[origin, destination.coordinates];
    final directDistance = Geolocator.distanceBetween(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );

    return RouteResult(
      points: fallbackPoints,
      distanceMeters: directDistance,
      durationSeconds: _estimateDurationSeconds(directDistance, mode),
      isOfflineFallback: true,
    );
  }

  double _polylineDistanceMeters(List<LatLng> points) {
    var total = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      total += Geolocator.distanceBetween(
        points[i].latitude,
        points[i].longitude,
        points[i + 1].latitude,
        points[i + 1].longitude,
      );
    }
    return total;
  }

  int _estimateDurationSeconds(double meters, TravelMode mode) {
    // Walking ~1.35 m/s (~4.8 km/h); urban driving ~8.3 m/s (~30 km/h).
    final speedMetersPerSec = mode == TravelMode.foot ? 1.35 : 8.3;
    return (meters / speedMetersPerSec).ceil();
  }
}