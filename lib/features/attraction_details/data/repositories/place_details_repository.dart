import 'package:waylora/features/attraction_details/data/datasources/mock_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';

/// Loads [PlaceDetails], preferring the sample data for sample places, and
/// caches each place for the session so reopening it is instant.
class PlaceDetailsRepository {
  PlaceDetailsRepository({
    required this._remote,
    required this._mock,
    required this._hasRemote,
  });

  final PlaceDetailsDataSource _remote;
  final MockPlaceDetailsDataSource _mock;
  final bool _hasRemote;

  final Map<String, Future<PlaceDetails?>> _cache = {};

  /// `null` when no source has details for [placeId]. Failed requests are
  /// not cached, so a retry goes back to the network.
  Future<PlaceDetails?> getDetails(String placeId) {
    final cached = _cache[placeId];
    if (cached != null) return cached;

    final request = _load(placeId);
    _cache[placeId] = request;
    request.catchError((Object _) {
      _cache.remove(placeId);
      return null;
    });
    return request;
  }

  Future<PlaceDetails?> _load(String placeId) {
    if (_mock.knows(placeId)) return _mock.fetch(placeId);
    if (!_hasRemote) return Future.value();
    return _remote.fetch(placeId);
  }
}
