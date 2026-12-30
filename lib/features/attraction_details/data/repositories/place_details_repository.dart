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

  /// Built-in landmarks that are the same place as a sample entry with hours.
  static const _sampleIdForSeed = <String, String>{
    'seed_cairo_01': 'giza_pyramids',
    'seed_cairo_03': 'egyptian_museum',
    'seed_cairo_04': 'citadel_of_saladin',
    'seed_cairo_05': 'khan_el_khalili',
    'seed_cairo_10': 'al_azhar_park',
  };

  Future<PlaceDetails?> _load(String placeId) {
    final sampleId = _sampleIdForSeed[placeId] ?? placeId;
    if (_mock.knows(sampleId)) return _mock.fetch(sampleId);
    // Other built-in landmarks have no online record to ask for.
    if (placeId.startsWith('seed_')) return Future.value();
    if (!_hasRemote) return Future.value();
    return _remote.fetch(placeId);
  }
}
