import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:waylora/features/attraction_details/data/datasources/opentripmap_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';
import 'package:waylora/features/attractions/core/data/services/opening_hours_registry.dart';

import '../../constants/places_api_constants.dart';
import '../models/attraction_model.dart';

class PlacesRemoteDataSource {
  final Dio _dio;
  final Map<String, Map<String, dynamic>> _detailsCache = {};

  PlacesRemoteDataSource(this._dio);

  /// Fetches both hyper-local nearby attractions (8 km, rate >= 1) and
  /// well-known metropolitan landmarks (35 km, rate >= 3) in parallel.
  Future<List<AttractionModel>> fetchNearbyAttractions({
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    double radiusMeters = 8000,
    CancelToken? cancelToken,
  }) async {
    final nearbyFuture = _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.radiusEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'radius': radiusMeters.round(),
        'lon': lng,
        'lat': lat,
        'kinds': PlacesApiConstants.defaultKinds,
        'rate': 1,
        'limit': 25,
        'format': 'json',
        'apikey': PlacesApiConstants.apiKey,
      },
    );

    final wellKnownFuture = _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.radiusEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'radius': 35000,
        'lon': lng,
        'lat': lat,
        'kinds': PlacesApiConstants.defaultKinds,
        'rate': 3,
        'limit': 30,
        'format': 'json',
        'apikey': PlacesApiConstants.apiKey,
      },
    );

    final geoHoursFuture = _fetchGeoapifyOpeningHours(
      lat: lat,
      lng: lng,
      radiusMeters: 15000,
      cancelToken: cancelToken,
    );

    final responses = await Future.wait<Response<dynamic>>([
      nearbyFuture,
      wellKnownFuture,
    ]);
    final geoHoursByName = await geoHoursFuture;

    final nearbyRaw = _extractList(responses[0].data);
    final wellKnownRaw = _extractList(responses[1].data)
        .map((item) => <String, dynamic>{...item, '_forceRecommended': true})
        .toList(growable: false);

    // Eagerly fetch /xid photos & wiki extracts only for the top 8 nearby +
    // top 8 well-known items so breaking the 15-cap stays fast and avoids 429s.
    final priorityXids = <String>{
      ...nearbyRaw
          .where((e) => ((e['name'] as String?)?.trim() ?? '').isNotEmpty)
          .take(8)
          .map((e) => (e['xid'] as String?)?.trim() ?? ''),
      ...wellKnownRaw
          .where((e) => ((e['name'] as String?)?.trim() ?? '').isNotEmpty)
          .take(8)
          .map((e) => (e['xid'] as String?)?.trim() ?? ''),
    }..remove('');

    return _hydrateAttractions(
    [...nearbyRaw, ...wellKnownRaw],
    userLat: lat,
    userLng: lng,
    geoHoursByName: geoHoursByName,
    priorityXids: priorityXids,
    cancelToken: cancelToken,
    );
  }

  Future<List<AttractionModel>> searchAttractions({
    required String query,
    double lat = PlacesApiConstants.defaultLat,
    double lng = PlacesApiConstants.defaultLng,
    CancelToken? cancelToken,
  }) async {
    final cleanQuery = query.trim();

    final otmFuture = _dio.get(
      '${PlacesApiConstants.baseUrl}${PlacesApiConstants.autosuggestEndpoint}',
      cancelToken: cancelToken,
      queryParameters: {
        'name': cleanQuery,
        'radius': 25000,
        'lon': lng,
        'lat': lat,
        'kinds': PlacesApiConstants.defaultKinds,
        'limit': 20,
        'format': 'json',
        'apikey': PlacesApiConstants.apiKey,
      },
    );

    final geoHoursFuture = _fetchGeoapifyOpeningHours(
      lat: lat,
      lng: lng,
      radiusMeters: 25000,
      query: cleanQuery,
      cancelToken: cancelToken,
    );

    final response = await otmFuture;
    final geoHoursByName = await geoHoursFuture;

    final rawList = _extractList(response.data);
    final priorityXids = rawList
        .where((e) => ((e['name'] as String?)?.trim() ?? '').isNotEmpty)
        .take(10)
        .map((e) => (e['xid'] as String?)?.trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    return _hydrateAttractions(
      rawList,
      userLat: lat,
      userLng: lng,
      geoHoursByName: geoHoursByName,
      priorityXids: priorityXids,
      cancelToken: cancelToken,
    );
  }

  Future _fetchGeoapifyOpeningHours({
    required double lat,
    required double lng,
    required double radiusMeters,
    String? query,
    CancelToken? cancelToken,
  }) async {
    if (!PlacesApiConstants.hasGeoapifyApiKey) return const {};

    try {
      final response = await _dio.get(
        '${PlacesApiConstants.geoapifyBaseUrl}${PlacesApiConstants.placesEndpoint}',
        cancelToken: cancelToken,
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
        queryParameters: {
          'categories': PlacesApiConstants.defaultCategories,
          if (query != null && query.isNotEmpty) 'name': query,
          'filter': 'circle:$lng,$lat,${radiusMeters.round()}',
          'bias': 'proximity:$lng,$lat',
          'limit': 20,
          'lang': 'en',
          'apiKey': PlacesApiConstants.geoapifyApiKey,
        },
      );

      final data = response.data as Map<String, dynamic>?;
      final features = data?['features'] as List<dynamic>? ?? const [];
      final hoursMap = <String, String>{};

      for (final item in features) {
        final feature = item as Map<String, dynamic>;
        final props = feature['properties'] as Map<String, dynamic>? ?? const {};
        final name = (props['name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;

        final raw =
            (props['datasource'] as Map<String, dynamic>?)?['raw']
            as Map<String, dynamic>? ??
                const {};
        final openingHours =
        (props['opening_hours'] ?? raw['opening_hours'])?.toString().trim();

        if (openingHours != null && openingHours.isNotEmpty) {
          hoursMap[_normalizeName(name)] = openingHours;
        }
      }

      return hoursMap;
    } catch (_) {
      return const {};
    }
  }

  List _extractList(dynamic data) {
    if (data is List) {
      return data.whereType().toList();
    }
    return const [];
  }

  Future<List<AttractionModel>> _hydrateAttractions(
  List items, {
  required double userLat,
  required double userLng,
  required Map<String, String> geoHoursByName,
  required Set<String> priorityXids,
  CancelToken? cancelToken,
  }) async {
  final validItems = items.where((item) {
  final name = (item['name'] as String?)?.trim() ?? '';
  final xid = (item['xid'] as String?)?.trim() ?? '';
  return name.isNotEmpty && xid.isNotEmpty;
  }).toList();

  final seenIds = <String>{};
  final uniqueItems = [];
  for (final item in validItems) {
  final xid = (item['xid'] as String).trim();
  if (seenIds.add(xid)) {
  uniqueItems.add(item);
  }
  }

  final results = <AttractionModel>[];
  const batchSize = 2;

  for (var i = 0; i < uniqueItems.length; i += batchSize) {
  if (cancelToken?.isCancelled ?? false) break;

  final batch = uniqueItems.skip(i).take(batchSize).toList();
  final hitsNetwork = batch.any((item) {
  final xid = (item['xid'] as String).trim();
  return priorityXids.contains(xid) && !_detailsCache.containsKey(xid);
  });
  if (i > 0 && hitsNetwork) {
  await Future<void>.delayed(const Duration(milliseconds: 110));
  }

  final hydrated = await Future.wait(
  batch.map((item) {
  final xid = (item['xid'] as String).trim();
  return _buildAttraction(
  item,
  userLat: userLat,
  userLng: userLng,
  geoHoursByName: geoHoursByName,
  fetchRemoteDetails: priorityXids.contains(xid),
  cancelToken: cancelToken,
  );
  }),
  );

  for (final candidate in hydrated.whereType<AttractionModel>()) {
  final dupIndex = results.indexWhere(
  (existing) => _isDuplicateAttraction(existing, candidate),
  );
  if (dupIndex != -1) {
  final existing = results[dupIndex];
  results[dupIndex] = existing.copyWith(
  isRecommended: existing.isRecommended || candidate.isRecommended,
  imageUrl: existing.imageUrl.isNotEmpty
  ? existing.imageUrl
      : candidate.imageUrl,
  );
  continue;
  }
  results.add(candidate);
  }
  }

  return results;
  }

  Future<AttractionModel?> _buildAttraction(
  Map<String, dynamic> item, {
  required double userLat,
  required double userLng,
  required Map<String, String> geoHoursByName,
  required bool fetchRemoteDetails,
  CancelToken? cancelToken,
  }) async {
  final xid = (item['xid'] as String).trim();
  final name = (item['name'] as String).trim();
  final kinds = (item['kinds'] as String?) ?? '';
  final rate = (item['rate'] as num?)?.toInt() ?? 1;
  final forceRecommended = item['_forceRecommended'] == true;

  final point = item['point'] as Map<String, dynamic>? ?? const {};
  final lat =
  (point['lat'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLat;
  final lon =
  (point['lon'] as num?)?.toDouble() ?? PlacesApiConstants.defaultLng;

  final rawDist = (item['dist'] as num?)?.toDouble();
  final distance = (rawDist != null && rawDist > 0)
  ? rawDist
      : Geolocator.distanceBetween(userLat, userLng, lat, lon);

  final details = fetchRemoteDetails
  ? await _fetchDetails(xid, cancelToken: cancelToken)
      : _detailsCache[xid];

  final category = _mapCategory(kinds);
  final subtitleCategory = _mapSubtitle(category);
  final isIndoor = _inferIsIndoor(kinds, category);

  final preview = details?['preview'] as Map<String, dynamic>?;
  final rawImage = (preview?['source'] as String?)?.trim();
  final imageUrl =
  (rawImage != null && rawImage.startsWith('http')) ? rawImage : '';

  final address = _formatAddress(details?['address']);

  final wiki = details?['wikipedia_extracts'] as Map<String, dynamic>?;
  final wikiText = (wiki?['text'] as String?)?.trim();
  final description = (wikiText != null && wikiText.isNotEmpty)
  ? wikiText
      : 'Discover $name in $address.';

  final rawHours =
  geoHoursByName[_normalizeName(name)] ??
  OpenTripMapPlaceDetailsDataSource.defaultHoursForKinds(kinds);
  OpeningHoursRegistry.registerRaw(xid, rawHours);
  final isOpenNow =
  OpeningHoursParser.tryParse(rawHours)?.isOpenAt(DateTime.now()) ??
  true;

  return AttractionModel(
  id: xid,
  name: name,
  category: category,
  subtitleCategory: subtitleCategory,
  description: description,
  address: address,
  imageUrl: imageUrl,
  rating: _mapRateToRating(rate),
  reviewCount: 0,
  latitude: lat,
  longitude: lon,
  distanceMeters: distance,
  isOpenNow: isOpenNow,
  isIndoor: isIndoor,
  isRecommended: forceRecommended || rate >= 3,
  ).withNormalizedCategory(kinds: kinds);
  }

  Future? _fetchDetails(
  String xid, {
  CancelToken? cancelToken,
  }) async {
  if (_detailsCache.containsKey(xid)) {
  return _detailsCache[xid];
  }

  try {
  final response = await _dio.get(
  '${PlacesApiConstants.baseUrl}${PlacesApiConstants.detailsEndpoint}/$xid',
  cancelToken: cancelToken,
  options: Options(
  sendTimeout: const Duration(seconds: 5),
  receiveTimeout: const Duration(seconds: 5),
  ),
  queryParameters: {'apikey': PlacesApiConstants.apiKey},
  );

  final data = response.data as Map<String, dynamic>?;
  if (data != null) {
  _detailsCache[xid] = data;
  }
  return data;
  } on DioException catch (e) {
  if (CancelToken.isCancel(e)) rethrow;
  return null;
  } catch (_) {
  return null;
  }
  }

  static bool _isDuplicateAttraction(AttractionModel a, AttractionModel b) {
  final dist = Geolocator.distanceBetween(
  a.latitude,
  a.longitude,
  b.latitude,
  b.longitude,
  );
  if (dist > 300.0) return false;

  final normA = _normalizeName(a.name);
  final normB = _normalizeName(b.name);
  if (normA.isNotEmpty &&
  normB.isNotEmpty &&
  (normA == normB || normA.contains(normB) || normB.contains(normA))) {
  return true;
  }

  return dist <= 50.0;
  }

  static String _normalizeName(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^the '), '');

  String _formatAddress(dynamic rawAddress) {
  if (rawAddress is! Map<String, dynamic>) return 'Cairo, Egypt';

  final parts = <String>[
  if (rawAddress['road'] != null) rawAddress['road'].toString().trim(),
  if (rawAddress['suburb'] != null) rawAddress['suburb'].toString().trim(),
  if (rawAddress['city'] != null) rawAddress['city'].toString().trim(),
  if (rawAddress['country'] != null)
  rawAddress['country'].toString().trim(),
  ].where((p) => p.isNotEmpty).toList();

  return parts.isNotEmpty ? parts.join(', ') : 'Cairo, Egypt';
  }

  double _mapRateToRating(int rate) {
  if (rate >= 7) return 4.9;
  if (rate >= 3) return 4.7;
  if (rate >= 2) return 4.5;
  return 4.3;
  }

  String _mapCategory(String kinds) {
  final lower = kinds.toLowerCase();
  if (lower.contains('museum')) return 'Museums';
  if (lower.contains('religion') ||
  lower.contains('mosque') ||
  lower.contains('church') ||
  lower.contains('cathedral') ||
  lower.contains('monastery')) {
  return 'Religious Sites';
  }
  if (lower.contains('natural') ||
  lower.contains('garden') ||
  lower.contains('park')) {
  return 'Nature';
  }
  if (lower.contains('food') ||
  lower.contains('restaurant') ||
  lower.contains('cafe')) {
  return 'Food';
  }
  if (lower.contains('shop') || lower.contains('market')) {
  return 'Shopping';
  }
  return 'History';
  }

  String _mapSubtitle(String category) {
  switch (category) {
  case 'Museums':
  return 'Museums & Culture';
  case 'Religious Sites':
  return 'Religious Sites';
  case 'Nature':
  return 'Nature & Parks';
  case 'Food':
  return 'Food & Cafes';
  case 'Shopping':
  return 'Shopping & Bazaars';
  default:
  return 'History & Landmarks';
  }
  }

  bool _inferIsIndoor(String kinds, String category) {
  final lower = kinds.toLowerCase();
  if (lower.contains('museum') ||
  lower.contains('cafe') ||
  lower.contains('restaurant') ||
  lower.contains('church') ||
  lower.contains('mosque')) {
  return true;
  }
  return category == 'Museums' || category == 'Food';
  }
}