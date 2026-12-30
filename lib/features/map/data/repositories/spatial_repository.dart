import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/seed/landmark_seeder.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';

class _MigratedSeedState {
  final bool saved;
  final bool visited;

  const _MigratedSeedState({
    required this.saved,
    required this.visited,
  });
}

class SpatialRepository {
  static const String attractionsBoxName = 'attractions';
  static const String routeCacheBoxName = 'route_cache';
  static const String backgroundCatalogBoxName = 'waylora_bg_catalog';

  static const Set<String> _legacyMockIds = <String>{
    'egyptian_museum',
    'coptic_museum',
    'khan_el_khalili',
    'citadel_of_saladin',
    'al_azhar_park',
    'giza_pyramids',
  };

  static bool isPlaceholderId(String id) =>
      id.startsWith('seed_') ||
          id.startsWith('mock_') ||
          _legacyMockIds.contains(id);

  Box<AttractionModel>? _attractionsBox;
  LazyBox<String>? _routeCacheBox;

  Future<void> Function()? onAttractionsChanged;

  Future<void> reloadFromDisk() async {
    if (_attractionsBox != null && _attractionsBox!.isOpen) {
      await _attractionsBox!.close();
    }
    _attractionsBox =
    await Hive.openBox<AttractionModel>(attractionsBoxName);
  }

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

  Future<void> init() async {
    final attractionsBox = Hive.isBoxOpen(attractionsBoxName)
        ? Hive.box<AttractionModel>(attractionsBoxName)
        : await Hive.openBox<AttractionModel>(attractionsBoxName);

    final routeBox = Hive.isBoxOpen(routeCacheBoxName)
        ? Hive.lazyBox<String>(routeCacheBoxName)
        : await Hive.openLazyBox<String>(routeCacheBoxName);

    _attractionsBox = attractionsBox;
    _routeCacheBox = routeBox;

    if (attractionsBox.isEmpty) {
      final seedMap = <String, AttractionModel>{
        for (final landmark in LandmarkSeeder.initialLandmarks)
          landmark.id: landmark,
      };
      await attractionsBox.putAll(seedMap);
    } else if (hasSyncedRemoteAttractions) {
      await _migrateSavedSeedsAndClearPlaceholders(
        attractionsBox.values
            .where((a) => !isPlaceholderId(a.id))
            .toList(growable: false),
      );
    }

    final healed = <String, AttractionModel>{};
    final seedPhotos = <String, String>{
      for (final landmark in LandmarkSeeder.initialLandmarks)
        landmark.id: landmark.imageUrl,
    };
    for (final item in attractionsBox.values) {
      var updated = item.withNormalizedCategory();
      final seedId = LandmarkSeeder.brokenImageUrls[updated.imageUrl];
      if (seedId != null) {
        updated = updated.copyWith(imageUrl: seedPhotos[seedId]);
      }
      if (updated.category != item.category ||
          updated.subtitleCategory != item.subtitleCategory ||
          updated.imageUrl != item.imageUrl) {
        healed[item.id] = updated;
      }
    }
    if (healed.isNotEmpty) {
      await attractionsBox.putAll(healed);
    }

    await _deduplicateCachedAttractions();
    await _syncBackgroundCatalog();
  }

  Future<void> _deduplicateCachedAttractions() async {
    final all = _box.values.toList(growable: false);
    if (all.length < 2) return;

    final kept = <AttractionModel>[];
    final toDelete = <String>[];

    for (final item in all) {
      final existingIdx = kept.indexWhere(
            (k) => _areSamePhysicalLandmark(k, item),
      );
      if (existingIdx == -1) {
        kept.add(item);
      } else {
        final existing = kept[existingIdx];
        final preferItem =
            (isPlaceholderId(existing.id) && !isPlaceholderId(item.id)) ||
                (existing.imageUrl.isEmpty && item.imageUrl.isNotEmpty);
        if (preferItem) {
          toDelete.add(existing.id);
          kept[existingIdx] = item.copyWith(
            isRecommended: existing.isRecommended || item.isRecommended,
            isInVisitList: existing.isInVisitList || item.isInVisitList,
            isVisited: existing.isVisited || item.isVisited,
            imageUrl:
            item.imageUrl.isNotEmpty ? item.imageUrl : existing.imageUrl,
          );
        } else {
          toDelete.add(item.id);
          kept[existingIdx] = existing.copyWith(
            isRecommended: existing.isRecommended || item.isRecommended,
            isInVisitList: existing.isInVisitList || item.isInVisitList,
            isVisited: existing.isVisited || item.isVisited,
            imageUrl:
            existing.imageUrl.isNotEmpty ? existing.imageUrl : item.imageUrl,
          );
        }
      }
    }

    if (toDelete.isNotEmpty) {
      await _box.deleteAll(toDelete);
      await _box.putAll({for (final k in kept) k.id: k});
    }
  }

  Future<void> _syncBackgroundCatalog() async {
    try {
      final bgBox = Hive.isBoxOpen(backgroundCatalogBoxName)
          ? Hive.box<dynamic>(backgroundCatalogBoxName)
          : await Hive.openBox<dynamic>(backgroundCatalogBoxName);
      final snapshot = <String, Map<String, dynamic>>{};
      var rank = 0;
      for (final site in _box.values) {
        snapshot[site.id] = <String, dynamic>{
          'name': site.name,
          'category': site.category,
          'imageUrl': site.imageUrl,
          'latitude': site.latitude,
          'longitude': site.longitude,
          'radius': site.geofenceRadiusMeters,
          'isInVisitList': site.isInVisitList,
          'isVisited': site.isVisited,
          'rank': rank++,
        };
      }
      await bgBox.clear();
      await bgBox.putAll(snapshot);
    } catch (_) {}
  }

  bool get hasSyncedRemoteAttractions =>
      _box.values.any((item) => !isPlaceholderId(item.id));

  List<AttractionModel> getAllAttractions() {
    return _box.values.toList(growable: false);
  }

  AttractionModel? getAttractionById(String id) {
    return _box.get(id);
  }

  AttractionModel resolveCanonical(AttractionModel candidate) {
    return _box.get(candidate.id) ??
        findMatchingAttraction(candidate) ??
        candidate;
  }

  AttractionModel? findMatchingAttraction(AttractionModel candidate) {
    final direct = _box.get(candidate.id);
    if (direct != null) return direct;
    for (final existing in _box.values) {
      if (_areSamePhysicalLandmark(existing, candidate)) {
        return existing;
      }
    }
    return null;
  }

  /// Synchronizes Hive's `isInVisitList` and `isVisited` flags with the
  /// authoritative VisitList entries, clearing removed or unchecked items.
  Future<void> syncVisitListItems(Iterable<VisitListItem> items) async {
    final box = _attractionsBox;
    if (box == null || !box.isOpen) return;

    final listItems = items.toList(growable: false);
    final updates = <String, AttractionModel>{};

    for (final site in box.values) {
      VisitListItem? matched;
      for (final entry in listItems) {
        if (entry.id == site.id ||
            _areSamePhysicalLandmark(site, entry.attraction)) {
          matched = entry;
          break;
        }
      }

      final desiredInList = matched != null;
      final desiredVisited = matched?.visited ?? false;

      if (site.isInVisitList != desiredInList ||
          site.isVisited != desiredVisited) {
        updates[site.id] = site.copyWith(
          isInVisitList: desiredInList,
          isVisited: desiredVisited,
        );
      }
    }

    for (final entry in listItems) {
      if (isPlaceholderId(entry.id) && hasSyncedRemoteAttractions) continue;
      final existing = box.get(entry.id) ?? findMatchingAttraction(entry.attraction);
      if (existing == null && !updates.containsKey(entry.id)) {
        updates[entry.id] = entry.attraction.withNormalizedCategory().copyWith(
          isInVisitList: true,
          isVisited: entry.visited,
        );
      }
    }

    if (updates.isNotEmpty) {
      await box.putAll(updates);
      await _syncBackgroundCatalog();
    }
  }

  Future<void> upsertAttractions(Iterable<AttractionModel> items) async {
    final incoming = items.toList(growable: false);
    if (incoming.isEmpty) return;

    final incomingRemote = incoming
        .where((item) => !isPlaceholderId(item.id))
        .toList(growable: false);

    final migratedFlags = <String, _MigratedSeedState>{};
    if (incomingRemote.isNotEmpty) {
      migratedFlags.addAll(
        await _migrateSavedSeedsAndClearPlaceholders(incomingRemote),
      );
    }

    final updates = <String, AttractionModel>{};
    for (final rawItem in incoming) {
      final item = rawItem.withNormalizedCategory();

      if (isPlaceholderId(item.id) &&
          (hasSyncedRemoteAttractions || incomingRemote.isNotEmpty)) {
        continue;
      }

      final existing = _box.get(item.id) ?? findMatchingAttraction(item);
      final targetId = existing?.id ?? item.id;
      final migrated = migratedFlags[item.id] ?? migratedFlags[targetId];

      if (existing == null) {
        updates[targetId] = item.copyWith(
          isInVisitList: item.isInVisitList || (migrated?.saved ?? false),
          isVisited: item.isVisited || (migrated?.visited ?? false),
        );
      } else {
        updates[targetId] = existing.copyWith(
          name: item.name,
          category: item.category,
          subtitleCategory: item.subtitleCategory,
          address: item.address,
          latitude: item.latitude,
          longitude: item.longitude,
          distanceMeters: item.distanceMeters,
          isOpenNow: item.isOpenNow,
          isRecommended: existing.isRecommended || item.isRecommended,
          imageUrl:
          item.imageUrl.isNotEmpty ? item.imageUrl : existing.imageUrl,
          description: item.description.isNotEmpty
              ? item.description
              : existing.description,
          isInVisitList: existing.isInVisitList ||
              item.isInVisitList ||
              (migrated?.saved ?? false),
          isVisited: existing.isVisited ||
              item.isVisited ||
              (migrated?.visited ?? false),
        );
      }
    }

    await _box.putAll(updates);
    await _deduplicateCachedAttractions();
    await _syncBackgroundCatalog();
    if (onAttractionsChanged != null) {
      unawaited(onAttractionsChanged!());
    }
  }

  Future _migrateSavedSeedsAndClearPlaceholders(
      List<AttractionModel> remoteItems,
      ) async {
    final seeds = _box.values
        .where((a) => isPlaceholderId(a.id))
        .toList(growable: false);
    if (seeds.isEmpty) return const <String, _MigratedSeedState>{};

    final visitList = Get.isRegistered<VisitListController>()
        ? Get.find<VisitListController>()
        : null;

    final migrated = <String, _MigratedSeedState>{};

    for (final seed in seeds) {
      final isSavedSeed =
          seed.isInVisitList || (visitList?.isSaved(seed.id) ?? false);
      if (!isSavedSeed) continue;

      final wasVisited = seed.isVisited ||
          (visitList?.visited.any((e) => e.id == seed.id) ?? false);

      for (final apiItem in remoteItems) {
        if (_areSamePhysicalLandmark(seed, apiItem)) {
          migrated[apiItem.id] =
              _MigratedSeedState(saved: true, visited: wasVisited);
          if (visitList != null && visitList.isSaved(seed.id)) {
            visitList.remove(seed.id);
            visitList.add(apiItem);
            if (wasVisited) {
              visitList.toggleVisited(apiItem.id);
            }
          }
          break;
        }
      }
    }

    await _box.deleteAll(seeds.map((s) => s.id));
    return migrated;
  }

  bool _areSamePhysicalLandmark(AttractionModel a, AttractionModel b) {
    if (a.id == b.id) return true;
    final dist = Geolocator.distanceBetween(
      a.latitude,
      a.longitude,
      b.latitude,
      b.longitude,
    );

    final oneIsPlaceholder = isPlaceholderId(a.id) != isPlaceholderId(b.id);
    if (oneIsPlaceholder && dist <= 300.0 && a.category == b.category) {
      return true;
    }

    if (dist > 300.0) return false;
    if (_isSamePlaceName(a.name, _normalizeName(b.name))) return true;
    return dist <= 50.0;
  }

  String _normalizeName(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'\b(the|of|al|el)\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _isSamePlaceName(String a, String normalizedB) {
    final normA = _normalizeName(a);
    if (normA.isEmpty || normalizedB.isEmpty) return false;
    if (normA == normalizedB) return true;
    return normA.contains(normalizedB) || normalizedB.contains(normA);
  }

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

  Stream<BoxEvent> watchAttractions() {
    return _box.watch();
  }

  Future<void> markAsVisited(String id) async {
    final existing = _box.get(id);
    if (existing == null || existing.isVisited) return;
    await _box.put(id, existing.copyWith(isVisited: true));
    await _syncBackgroundCatalog();
  }

  Future<void> saveCachedRoute(String routeKey, List<LatLng> points) async {
    if (points.isEmpty) return;

    final coordinatePairs = points
        .map((point) => <double>[point.latitude, point.longitude])
        .toList(growable: false);

    await _routeBox.put(routeKey, jsonEncode(coordinatePairs));
  }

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