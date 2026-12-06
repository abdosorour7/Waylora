import 'dart:convert';
import 'package:hive/hive.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/seed/landmark_seeder.dart';

class SpatialRepository {
  static const String attractionsBoxName = 'attractions';
  static const String routeCacheBoxName = 'route_cache';

  Box<AttractionModel>? _attractionsBox;
  LazyBox<String>? _routeCacheBox;

  Box<AttractionModel> get _box {
    final box = _attractionsBox;
    if (box == null || !box.isOpen) {
      throw StateError(
        'SpatialRepository.init() must be called before accessing attractions.',
      );
    }
    return box;
  }

  LazyBox<String> get _routeBox {
    final box = _routeCacheBox;
    if (box == null || !box.isOpen) {
      throw StateError(
        'SpatialRepository.init() must be called before accessing route cache.',
      );
    }
    return box;
  }

  /// Opens Hive boxes safely and seeds initial Cairo/Giza landmarks once.
  Future<void> init() async {
    final attractionsBox = Hive.isBoxOpen(attractionsBoxName)
        ? Hive.box<AttractionModel>(attractionsBoxName)
        : await Hive.openBox<AttractionModel>(attractionsBoxName);

    final routeBox = Hive.isBoxOpen(routeCacheBoxName)
        ? Hive.lazyBox<String>(routeCacheBoxName)
        : await Hive.openLazyBox<String>(routeCacheBoxName);

    _attractionsBox = attractionsBox;
    _routeCacheBox = routeBox;

    // Idempotent seed: only runs on a fresh install so cached edits are preserved.
    if (attractionsBox.isEmpty) {
      final seedMap = <String, AttractionModel>{
        for (final landmark in LandmarkSeeder.initialLandmarks)
          landmark.id: landmark,
      };
      await attractionsBox.putAll(seedMap);
    }
  }

  /// Synchronous RAM read of all cached attractions.
  List<AttractionModel> getAllAttractions() {
    return _box.values.toList(growable: false);
  }

  /// O(1) synchronous RAM lookup by unique place ID.
  AttractionModel? getAttractionById(String id) {
    return _box.get(id);
  }

  /// Upserts live Geoapify/enriched attractions into Hive while preserving local flags.
  Future<void> upsertAttractions(Iterable<AttractionModel> items) async {
    final updates = <String, AttractionModel>{};
    for (final item in items) {
      final existing = _box.get(item.id);
      updates[item.id] = existing == null
          ? item
          : item.copyWith(
        imageUrl: item.imageUrl.isNotEmpty
            ? item.imageUrl
            : existing.imageUrl,
        geofenceRadiusMeters: existing.geofenceRadiusMeters,
        isInVisitList: existing.isInVisitList,
        isVisited: existing.isVisited,
      );
    }
    if (updates.isNotEmpty) {
      await _box.putAll(updates);
    }
  }

  /// Synchronous offline/online filtering by category chip and trimmed search text.
  List<AttractionModel> searchAttractions(
      String query, {
        String? categoryFilter,
      }) {
    final normalizedQuery = query.trim().toLowerCase();
    final normalizedCategory = categoryFilter?.trim().toLowerCase();
    final hasCategoryFilter = normalizedCategory != null &&
        normalizedCategory.isNotEmpty &&
        normalizedCategory != 'all';

    return _box.values.where((attraction) {
      if (hasCategoryFilter &&
          attraction.category.toLowerCase() != normalizedCategory) {
        return false;
      }

      if (normalizedQuery.isEmpty) return true;

      return attraction.name.toLowerCase().contains(normalizedQuery) ||
          attraction.address.toLowerCase().contains(normalizedQuery) ||
          attraction.category.toLowerCase().contains(normalizedQuery);
    }).toList(growable: false);
  }

  /// Emits whenever any screen mutates an AttractionModel in Hive.
  Stream<BoxEvent> watchAttractions() {
    return _box.watch();
  }

  /// Persists visited status immutably when the user enters a landmark's geofence.
  Future<void> markAsVisited(String id) async {
    final existing = _box.get(id);
    if (existing == null || existing.isVisited) return;

    await _box.put(id, existing.copyWith(isVisited: true));
  }

  /// Compresses and writes an OSRM route polyline onto disk via LazyBox.
  Future<void> saveCachedRoute(String routeKey, List<LatLng> points) async {
    if (points.isEmpty) return;

    final coordinatePairs = points
        .map((point) => <double>[point.latitude, point.longitude])
        .toList(growable: false);

    await _routeBox.put(routeKey, jsonEncode(coordinatePairs));
  }

  /// Reads and decodes a cached route polyline from disk; returns null on miss/corruption.
  Future<List<LatLng>?> getCachedRoute(String routeKey) async {
    final rawJson = await _routeBox.get(routeKey);
    if (rawJson == null || rawJson.isEmpty) return null;

    try {
      final decoded = jsonDecode(rawJson) as List<dynamic>;
      return decoded.map((entry) {
        final pair = entry as List<dynamic>;
        final lat = (pair[0] as num).toDouble();
        final lng = (pair[1] as num).toDouble();
        return LatLng(lat, lng);
      }).toList(growable: false);
    } catch (_) {
      await _routeBox.delete(routeKey);
      return null;
    }
  }
}