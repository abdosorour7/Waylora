import 'package:dio/dio.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';
import 'package:waylora/features/attractions/core/data/datascources/mock_attractions_datasource.dart';
import 'package:waylora/features/attractions/core/data/datascources/places_remote_datasource.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

class AttractionsRepository {
  final PlacesRemoteDataSource _remoteDataSource;
  final MockAttractionsDataSource _mockDataSource;

  AttractionsRepository({
    required PlacesRemoteDataSource remoteDataSource,
    required MockAttractionsDataSource mockDataSource,
  }) : _remoteDataSource = remoteDataSource,
       _mockDataSource = mockDataSource;

  Future<List<AttractionModel>> getNearbyAttractions({
    CancelToken? cancelToken,
  }) async {
    if (!PlacesApiConstants.hasApiKey) {
      return _mockDataSource.fetchAttractions();
    }

    try {
      final results = await _remoteDataSource.fetchNearbyAttractions(
        cancelToken: cancelToken,
      );
      return results.isNotEmpty
          ? results
          : await _mockDataSource.fetchAttractions();
    } catch (_) {
      // Automatic safety fallback if key quota is hit or offline
      return _mockDataSource.fetchAttractions();
    }
  }

  Future<List<AttractionModel>> searchAttractions(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final cleanQuery = query.trim();
    if (!PlacesApiConstants.hasApiKey || cleanQuery.isEmpty) {
      final all = await _mockDataSource.fetchAttractions();
      if (cleanQuery.isEmpty) return all;
      final lower = cleanQuery.toLowerCase();
      return all.where((p) {
        return p.name.toLowerCase().contains(lower) ||
            p.category.toLowerCase().contains(lower) ||
            p.subtitleCategory.toLowerCase().contains(lower) ||
            p.address.toLowerCase().contains(lower);
      }).toList();
    }

    try {
      return await _remoteDataSource.searchAttractions(
        query: cleanQuery,
        cancelToken: cancelToken,
      );
    } catch (_) {
      final all = await _mockDataSource.fetchAttractions();
      final lower = cleanQuery.toLowerCase();
      return all.where((p) => p.name.toLowerCase().contains(lower)).toList();
    }
  }
}
