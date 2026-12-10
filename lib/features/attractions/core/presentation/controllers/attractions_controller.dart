import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/datascources/weather_remote_datasource.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/data/repositories/attractions_repository.dart';

enum AttractionSortBy { distance, rating }

class AttractionsController extends GetxController {
  final AttractionsRepository _repository;
  final WeatherRemoteDataSource _weatherDataSource;

  AttractionsController(this._repository, this._weatherDataSource);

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

  @override
  void onInit() {
    super.onInit();
    _searchDebounceWorker = debounce<String>(
      searchQuery,
      _performSearch,
      time: const Duration(milliseconds: 350),
    );
    loadInitialAttractions();
    unawaited(loadWeather());
  }

  @override
  void onClose() {
    _cancelToken?.cancel();
    _searchDebounceWorker?.dispose();
    searchTextController.dispose();
    super.onClose();
  }

  Future<void> loadWeather() async {
    final weather = await _weatherDataSource.fetchCurrentWeather();
    if (weather != null) {
      currentWeather.value = weather;
    }
  }

  Future<void> loadInitialAttractions() async {
    unawaited(loadWeather());
    try {
      isLoading.value = true;
      errorMessage.value = '';
      _cancelToken?.cancel();
      _cancelToken = CancelToken();

      final items = await _repository.getNearbyAttractions(
        cancelToken: _cancelToken,
      );
      allAttractions.assignAll(items);
      searchResults.assignAll(items);
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      errorMessage.value = 'Could not load attractions. Pull to refresh.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _performSearch(String query) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      _cancelToken?.cancel();
      _cancelToken = CancelToken();

      final items = await _repository.searchAttractions(
        query,
        cancelToken: _cancelToken,
      );
      searchResults.assignAll(items);
    } catch (e) {
      if (e is DioException && CancelToken.isCancel(e)) return;
      errorMessage.value = 'Search failed. Please try again.';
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

  /// Home: "Recommended for you" filtered by selected category
  List<AttractionModel> get homeRecommended {
    final base = _filterByCategory(allAttractions).toList();
    final recommended = base.where((a) => a.isRecommended).toList();
    return recommended.isNotEmpty ? recommended : base;
  }

  /// Home: "Nearby now" filtered by selected category & sorted by distance
  List<AttractionModel> get homeNearby {
    final list = _filterByCategory(allAttractions).toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return list;
  }

  /// Discovery: Full filtered & sorted list
  List<AttractionModel> get discoveryResults {
    final source = searchQuery.value.trim().isEmpty
        ? allAttractions
        : searchResults;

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