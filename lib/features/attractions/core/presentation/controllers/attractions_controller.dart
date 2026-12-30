import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attraction_details/data/datasources/opentripmap_place_details_datasource.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';
import 'package:waylora/features/attractions/core/data/datascources/weather_remote_datasource.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/data/repositories/attractions_repository.dart';
import 'package:waylora/features/attractions/core/data/services/opening_hours_registry.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/location_service.dart';

enum AttractionSortBy { distance, rating }

class AttractionsController extends GetxController {
  final AttractionsRepository _repository;
  final WeatherRemoteDataSource _weatherDataSource;

  AttractionsController(
      this._repository, [
        WeatherRemoteDataSource? weatherDataSource,
      ]) : _weatherDataSource = weatherDataSource ??
      WeatherRemoteDataSource(
        Get.isRegistered<Dio>() ? Get.find<Dio>() : Dio(),
      );

  static const List<String> categories = [
    'All',
    'History',
    'Museums',
    'Food',
    'Nature',
    'Religious Sites',
    'Shopping',
  ];

  // Raw data
  final RxList<AttractionModel> allAttractions = <AttractionModel>[].obs;
  final RxList<AttractionModel> searchResults = <AttractionModel>[].obs;
  final Rxn<WeatherInfo> currentWeather = Rxn<WeatherInfo>();

  // UI & Filter State
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString selectedCategory = 'All'.obs;
  final RxString searchQuery = ''.obs;
  final RxBool openNowOnly = false.obs;
  final RxBool indoorOnly = false.obs;
  final Rx<AttractionSortBy> sortBy = AttractionSortBy.distance.obs;

  final TextEditingController searchTextController = TextEditingController();
  CancelToken? _cancelToken;
  Worker? _searchDebounceWorker;
  StreamSubscription<LatLng>? _locationSub;
  Timer? _statusClockTimer;
  LatLng? _latestUserLocation;

  Future<void>? _inFlightFetch;
  (double, double)? _lastFetchCoords;
  DateTime? _lastFetchAt;

  @override
  void onInit() {
    super.onInit();
    _searchDebounceWorker = debounce<String>(
      searchQuery,
      _performSearch,
      time: const Duration(milliseconds: 350),
    );
    _bindLiveLocationAndClock();
    loadInitialAttractions();
  }

  @override
  void onClose() {
    _cancelToken?.cancel();
    _searchDebounceWorker?.dispose();
    _locationSub?.cancel();
    _statusClockTimer?.cancel();
    searchTextController.dispose();
    super.onClose();
  }

  void _bindLiveLocationAndClock() {
    if (Get.isRegistered<LocationService>()) {
      final locationService = Get.find<LocationService>();
      _locationSub = locationService
          .watchPosition(distanceFilterMeters: 15)
          .listen((pos) {
        _latestUserLocation = pos;
        _refreshDynamicMetrics();

        if (_lastFetchCoords != null) {
          final moved = Geolocator.distanceBetween(
            _lastFetchCoords!.$1,
            _lastFetchCoords!.$2,
            pos.latitude,
            pos.longitude,
          );
          if (moved >= 1000.0) {
            unawaited(
              loadInitialAttractions(lat: pos.latitude, lng: pos.longitude),
            );
          }
        }
      });
    }

    // Re-evaluate Open now / Closed badges every minute just like Details.
    _statusClockTimer = Timer.periodic(
      const Duration(minutes: 1),
          (_) => _refreshDynamicMetrics(),
    );
  }

  AttractionModel _withLiveMetrics(AttractionModel item) {
    final loc = _latestUserLocation;
    final liveDistance = loc == null
        ? item.distanceMeters
        : Geolocator.distanceBetween(
      loc.latitude,
      loc.longitude,
      item.latitude,
      item.longitude,
    );

    // Ensure every cached or placeholder attraction has a fallback schedule
    // registered so Open now / Closed updates dynamically with the clock.
    if (OpeningHoursRegistry.isOpenAt(item.id, DateTime.now()) == null) {
      OpeningHoursRegistry.registerRaw(
        item.id,
        OpenTripMapPlaceDetailsDataSource.defaultHoursForKinds(
          '${item.category},${item.subtitleCategory}',
        ),
      );
    }

    final liveOpen =
        OpeningHoursRegistry.isOpenAt(item.id, DateTime.now()) ?? item.isOpenNow;

    if (liveDistance == item.distanceMeters && liveOpen == item.isOpenNow) {
      return item;
    }
    return item.copyWith(
      distanceMeters: liveDistance,
      isOpenNow: liveOpen,
    );
  }

  List<AttractionModel> _applyLiveMetricsList(List<AttractionModel> items) {
    return items.map(_withLiveMetrics).toList(growable: false);
  }

  void _refreshDynamicMetrics() {
    if (allAttractions.isNotEmpty) {
      allAttractions.assignAll(_applyLiveMetricsList(allAttractions));
    }
    if (searchResults.isNotEmpty) {
      searchResults.assignAll(_applyLiveMetricsList(searchResults));
    }
  }

  Future<(double, double)> _resolveQueryCoordinates({
    double? lat,
    double? lng,
  }) async {
    if (lat != null && lng != null) {
      _latestUserLocation = LatLng(lat, lng);
      return (lat, lng);
    }
    if (Get.isRegistered<LocationService>()) {
      try {
        final current =
        await Get.find<LocationService>().getCurrentLocation();
        if (current != null) {
          _latestUserLocation = current;
          return (current.latitude, current.longitude);
        }
      } catch (_) {}
    }
    if (_latestUserLocation != null) {
      return (_latestUserLocation!.latitude, _latestUserLocation!.longitude);
    }
    return (PlacesApiConstants.defaultLat, PlacesApiConstants.defaultLng);
  }

  Future<void> loadWeather({double? lat, double? lng}) async {
    final (queryLat, queryLng) =
    await _resolveQueryCoordinates(lat: lat, lng: lng);
    final weather = await _weatherDataSource.fetchCurrentWeather(
      lat: queryLat,
      lng: queryLng,
    );
    if (weather != null) {
      currentWeather.value = weather;
    }
  }

  Future<void> loadInitialAttractions({
    double? lat,
    double? lng,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _inFlightFetch != null) {
      return _inFlightFetch!;
    }

    final task = _executeLoadInitialAttractions(
      lat: lat,
      lng: lng,
      forceRefresh: forceRefresh,
    );
    _inFlightFetch = task;
    try {
      await task;
    } finally {
      if (identical(_inFlightFetch, task)) {
        _inFlightFetch = null;
      }
    }
  }

  Future<void> _executeLoadInitialAttractions({
    double? lat,
    double? lng,
    required bool forceRefresh,
  }) async {
    final spatialRepo = Get.isRegistered<SpatialRepository>()
        ? Get.find<SpatialRepository>()
        : null;

    final (queryLat, queryLng) =
    await _resolveQueryCoordinates(lat: lat, lng: lng);

    // 1. Offline-first: populate immediately from Hive cache with live metrics.
    if (spatialRepo != null && allAttractions.isEmpty) {
      final cached = spatialRepo.getAllAttractions();
      if (cached.isNotEmpty) {
        final enriched = _applyLiveMetricsList(cached);
        allAttractions.assignAll(enriched);
        searchResults.assignAll(enriched);
      }
    }

    unawaited(loadWeather(lat: queryLat, lng: queryLng));

    // 2. Skip redundant API calls only when real remote items are already cached
    //    and the user hasn't moved more than 500 m in the last 2 minutes.
    if (!forceRefresh &&
        _lastFetchCoords != null &&
        _lastFetchAt != null &&
        spatialRepo != null &&
        spatialRepo.hasSyncedRemoteAttractions) {
      final age = DateTime.now().difference(_lastFetchAt!);
      final movedMeters = Geolocator.distanceBetween(
        _lastFetchCoords!.$1,
        _lastFetchCoords!.$2,
        queryLat,
        queryLng,
      );
      if (age < const Duration(minutes: 2) && movedMeters < 500.0) {
        _refreshDynamicMetrics();
        return;
      }
    }

    try {
      if (allAttractions.isEmpty) {
        isLoading.value = true;
      }
      errorMessage.value = '';
      _cancelToken?.cancel();
      _cancelToken = CancelToken();

      final items = await _repository.getNearbyAttractions(
        lat: queryLat,
        lng: queryLng,
        cancelToken: _cancelToken,
      );

      final hasRemoteItems =
      items.any((item) => !SpatialRepository.isPlaceholderId(item.id));
      if (hasRemoteItems) {
        _lastFetchCoords = (queryLat, queryLng);
        _lastFetchAt = DateTime.now();
      }

      if (items.isNotEmpty) {
        if (spatialRepo != null) {
          await spatialRepo.upsertAttractions(items);
          final merged = _applyLiveMetricsList(spatialRepo.getAllAttractions());
          allAttractions.assignAll(merged);
          searchResults.assignAll(merged);
        } else {
          final enriched = _applyLiveMetricsList(items);
          allAttractions.assignAll(enriched);
          searchResults.assignAll(enriched);
        }
      }
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;

      if (allAttractions.isEmpty && spatialRepo != null) {
        final cached = spatialRepo.getAllAttractions();
        if (cached.isNotEmpty) {
          final enriched = _applyLiveMetricsList(cached);
          allAttractions.assignAll(enriched);
          searchResults.assignAll(enriched);
          return;
        }
      }

      if (allAttractions.isEmpty) {
        errorMessage.value = 'Could not load attractions. Pull to refresh.';
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _performSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      searchResults.assignAll(allAttractions);
      return;
    }

    final spatialRepo = Get.isRegistered<SpatialRepository>()
        ? Get.find<SpatialRepository>()
        : null;

    try {
      isLoading.value = true;
      errorMessage.value = '';
      _cancelToken?.cancel();
      _cancelToken = CancelToken();

      final (queryLat, queryLng) = await _resolveQueryCoordinates();

      final items = await _repository.searchAttractions(
        trimmed,
        lat: queryLat,
        lng: queryLng,
        cancelToken: _cancelToken,
      );

      if (spatialRepo != null && items.isNotEmpty) {
        await spatialRepo.upsertAttractions(items);
        final canonicalResults = items
            .map((item) => spatialRepo.getAttractionById(item.id) ?? item)
            .toList(growable: false);
        searchResults.assignAll(_applyLiveMetricsList(canonicalResults));
      } else {
        searchResults.assignAll(_applyLiveMetricsList(items));
      }
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;

      if (spatialRepo != null) {
        final offlineMatches = spatialRepo.searchAttractions(trimmed);
        searchResults.assignAll(_applyLiveMetricsList(offlineMatches));
        errorMessage.value = '';
      } else {
        errorMessage.value = 'Search failed. Please try again.';
      }
    } finally {
      isLoading.value = false;
    }
  }

  void updateSearchQuery(String value) {
    searchQuery.value = value;
  }

  void clearSearch() {
    searchTextController.clear();
    searchQuery.value = '';
    searchResults.assignAll(allAttractions);
  }

  void selectCategory(String category) {
    selectedCategory.value = category;
  }

  void toggleOpenNow() {
    openNowOnly.value = !openNowOnly.value;
  }

  void toggleIndoorOnly() {
    indoorOnly.value = !indoorOnly.value;
  }

  void setSortBy(AttractionSortBy value) {
    sortBy.value = value;
  }

  void applyIndoorWeatherPreset() {
    selectedCategory.value = 'All';
    indoorOnly.value = true;
    openNowOnly.value = false;
    sortBy.value = AttractionSortBy.distance;
  }

  void resetFilters() {
    selectedCategory.value = 'All';
    openNowOnly.value = false;
    indoorOnly.value = false;
    sortBy.value = AttractionSortBy.distance;
    clearSearch();
  }

  /// Home: "Recommended for you" — Well-known landmarks ranked by fame/rating.
  List<AttractionModel> get homeRecommended {
    final base = _filterByCategory(allAttractions).toList();
    final wellKnown = base.where((a) => a.isRecommended).toList()
      ..sort((a, b) {
        final byPhoto = _photoRank(a).compareTo(_photoRank(b));
        if (byPhoto != 0) return byPhoto;
        final byRating = b.rating.compareTo(a.rating);
        if (byRating != 0) return byRating;
        // Among equals, lead with museums.
        final byMuseum = (a.category == 'Museums' ? 0 : 1).compareTo(
          b.category == 'Museums' ? 0 : 1,
        );
        if (byMuseum != 0) return byMuseum;
        return a.distanceMeters.compareTo(b.distanceMeters);
      });
    return wellKnown.isNotEmpty ? wellKnown : base;
  }

  static int _photoRank(AttractionModel a) => a.imageUrl.trim().isEmpty ? 1 : 0;

  /// Home: "Nearby now" — places within 8 km, those with photos first, then
  /// by distance.
  List<AttractionModel> get homeNearby {
    final base = _filterByCategory(allAttractions).toList()
      ..sort((a, b) {
        final byPhoto = _photoRank(a).compareTo(_photoRank(b));
        if (byPhoto != 0) return byPhoto;
        return a.distanceMeters.compareTo(b.distanceMeters);
      });
    final closeBy =
    base.where((a) => a.distanceMeters <= 8500.0).toList(growable: false);
    return closeBy.isNotEmpty ? closeBy : base;
  }

  /// Discovery: Full filtered & sorted list
  List<AttractionModel> get discoveryResults {
    final source =
    searchQuery.value.trim().isEmpty ? allAttractions : searchResults;

    final filtered = source.where((place) {
      final matchesCategory =
          selectedCategory.value == 'All' ||
              place.category == selectedCategory.value;
      final matchesOpen = !openNowOnly.value || place.isOpenNow;
      final matchesIndoor = !indoorOnly.value || place.isIndoor;
      return matchesCategory && matchesOpen && matchesIndoor;
    }).toList();

    if (sortBy.value == AttractionSortBy.rating) {
      filtered.sort((a, b) => b.rating.compareTo(a.rating));
    } else {
      filtered.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    }
    return filtered;
  }

  Iterable<AttractionModel> _filterByCategory(List<AttractionModel> source) {
    if (selectedCategory.value == 'All') return source;
    return source.where((p) => p.category == selectedCategory.value);
  }
}