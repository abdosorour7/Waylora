import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';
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

  /// Fetches a true pedestrian polyline (footways, stairs, metro bridges) for
  /// [TravelMode.foot] and a vehicle polyline for [TravelMode.driving], with
  /// LazyBox caching and Haversine offline fallback.
  Future<RouteResult> getRoute({
    required LatLng origin,
    required AttractionModel destination,
    TravelMode mode = TravelMode.foot,
  }) async {
    final profile = mode == TravelMode.foot ? 'foot' : 'driving';
    final gridKey =
        'v2_${origin.latitude.toStringAsFixed(3)},${origin.longitude.toStringAsFixed(3)}_${profile}_${destination.id}';
    final activeTripKey = 'v2_last_route_${profile}_${destination.id}';

    // 1. Primary: Geoapify Routing API (supports true OSM walk & drive networks).
    if (PlacesApiConstants.hasApiKey) {
      final geoapifyResult = await _fetchFromGeoapify(
        origin: origin,
        destination: destination.coordinates,
        mode: mode,
      );
      if (geoapifyResult != null) {
        await _spatialRepository.saveCachedRoute(gridKey, geoapifyResult.points);
        await _spatialRepository.saveCachedRoute(
          activeTripKey,
          geoapifyResult.points,
        );
        return geoapifyResult;
      }
    }

    // 2. Secondary: Dedicated OpenStreetMap pedestrian vs. car OSRM servers.
    final osrmResult = await _fetchFromDedicatedOsrm(
      origin: origin,
      destination: destination.coordinates,
      mode: mode,
    );
    if (osrmResult != null) {
      await _spatialRepository.saveCachedRoute(gridKey, osrmResult.points);
      await _spatialRepository.saveCachedRoute(activeTripKey, osrmResult.points);
      return osrmResult;
    }

    // 3. Offline cache fallback.
    final cachedPoints =
        await _spatialRepository.getCachedRoute(gridKey) ??
            await _spatialRepository.getCachedRoute(activeTripKey);

    if (cachedPoints != null && cachedPoints.length >= 2) {
      final dist = _polylineDistanceMeters(cachedPoints);
      return RouteResult(
        points: cachedPoints,
        distanceMeters: dist,
        durationSeconds: _estimateDurationSeconds(dist, mode),
        fromCache: true,
      );
    }

    // 4. Direct Haversine fallback when completely offline with no cache.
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

  Future<RouteResult?> _fetchFromGeoapify({
    required LatLng origin,
    required LatLng destination,
    required TravelMode mode,
  }) async {
    try {
      final geoapifyMode = mode == TravelMode.foot ? 'walk' : 'drive';
      final url =
          'https://api.geoapify.com/v1/routing'
          '?waypoints=${origin.latitude},${origin.longitude}|${destination.latitude},${destination.longitude}'
          '&mode=$geoapifyMode'
          '&apiKey=${PlacesApiConstants.apiKey}';

      final response = await _dio.get(url);
      final features =
          response.data?['features'] as List<dynamic>? ?? const [];
      if (features.isEmpty) return null;

      final primary = features.first as Map<String, dynamic>;
      final geometry =
          primary['geometry'] as Map<String, dynamic>? ?? const {};
      final geomType = geometry['type']?.toString() ?? '';
      final rawCoords = geometry['coordinates'] as List<dynamic>? ?? const [];

      final points = <LatLng>[];
      if (geomType == 'MultiLineString') {
        for (final line in rawCoords) {
          for (final pair in (line as List<dynamic>)) {
            final p = pair as List<dynamic>;
            points.add(
              LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
            );
          }
        }
      } else if (geomType == 'LineString') {
        for (final pair in rawCoords) {
          final p = pair as List<dynamic>;
          points.add(
            LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
          );
        }
      }

      if (points.length < 2) return null;

      final props = primary['properties'] as Map<String, dynamic>? ?? const {};
      final distance = (props['distance'] as num?)?.toDouble() ??
          _polylineDistanceMeters(points);
      final duration = (props['time'] as num?)?.round() ??
          _estimateDurationSeconds(distance, mode);

      return RouteResult(
        points: points,
        distanceMeters: distance,
        durationSeconds: duration,
      );
    } catch (_) {
      return null;
    }
  }

  Future<RouteResult?> _fetchFromDedicatedOsrm({
    required LatLng origin,
    required LatLng destination,
    required TravelMode mode,
  }) async {
    try {
      final hostPath = mode == TravelMode.foot ? 'routed-foot' : 'routed-car';
      final url =
          'https://routing.openstreetmap.de/$hostPath/route/v1/driving/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}'
          '?overview=full&geometries=geojson';

      final response = await _dio.get(url);
      final routes = response.data?['routes'] as List<dynamic>? ?? const [];
      if (routes.isEmpty) return null;

      final primary = routes.first as Map<String, dynamic>;
      final geometry =
          primary['geometry'] as Map<String, dynamic>? ?? const {};
      final coords = geometry['coordinates'] as List<dynamic>? ?? const [];

      final points = coords.map((pair) {
        final p = pair as List<dynamic>;
        return LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble());
      }).toList(growable: false);

      if (points.length < 2) return null;

      final distance = (primary['distance'] as num?)?.toDouble() ??
          _polylineDistanceMeters(points);
      final duration = (primary['duration'] as num?)?.round() ??
          _estimateDurationSeconds(distance, mode);

      return RouteResult(
        points: points,
        distanceMeters: distance,
        durationSeconds: duration,
      );
    } catch (_) {
      return null;
    }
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
    final speedMetersPerSec = mode == TravelMode.foot ? 1.35 : 8.3;
    return (meters / speedMetersPerSec).ceil();
  }
}