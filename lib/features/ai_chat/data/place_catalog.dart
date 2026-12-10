import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/attractions/core/data/datascources/mock_attractions_datasource.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

/// Resolves the assistant's place ids to the app's attractions.
///
/// Curated places use the same slugs as [MockAttractionsDataSource]; a backend
/// test keeps them in step. Map-database places (Geoapify) come with each trip's
/// [TripPlan.places] and are added with [remember]; their attraction id is the
/// Geoapify place id, so details and the Visit List work as for any place.
class PlaceCatalog {
  PlaceCatalog([List<AttractionModel>? places])
    : _byId = {
        for (final p in places ?? MockAttractionsDataSource.cairoAttractions)
          p.id: p,
      };

  final Map<String, AttractionModel> _byId;
  final Map<String, AttractionModel> _fromTrips = {};

  AttractionModel? find(String placeId) =>
      _byId[placeId] ?? _fromTrips[placeId];

  String nameOf(String placeId) => find(placeId)?.name ?? _humanize(placeId);

  /// The id the Visit List and details use for a trip place.
  String attractionIdOf(String placeId) => find(placeId)?.id ?? placeId;

  /// Adds the places of a trip that the app's own list doesn't have.
  void remember(Iterable<TripPlace> places) {
    for (final p in places) {
      if (_byId.containsKey(p.placeId)) continue;
      _fromTrips[p.placeId] = _toAttraction(p);
    }
  }

  static AttractionModel _toAttraction(TripPlace p) {
    final category = switch (p.category) {
      'Museums' => 'Museums',
      'Nature' => 'Nature',
      _ => 'History',
    };
    return AttractionModel(
      id: p.geoapifyId ?? p.placeId,
      name: p.name,
      category: category,
      subtitleCategory: switch (category) {
        'Museums' => 'Museums & Culture',
        'Nature' => 'Nature & Parks',
        _ => 'History & Landmarks',
      },
      description:
          'Suggested by the trip assistant. Ticket price not confirmed.',
      address: 'Cairo, Egypt',
      imageUrl: '',
      rating: 0,
      reviewCount: 0,
      latitude: p.lat,
      longitude: p.lng,
      distanceMeters: 0,
      isOpenNow: true,
      isIndoor: category == 'Museums',
    );
  }

  static String _humanize(String id) => id
      .split('_')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
