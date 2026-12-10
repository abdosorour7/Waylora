import 'package:waylora/features/attractions/core/data/datascources/mock_attractions_datasource.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

/// Resolves the assistant's place ids to the app's attractions.
///
/// The backend dataset (`functions/src/data/places.cairo.json`) uses the same
/// slugs as [MockAttractionsDataSource]; a backend test keeps them in step.
class PlaceCatalog {
  PlaceCatalog([List<AttractionModel>? places])
    : _byId = {
        for (final p in places ?? MockAttractionsDataSource.cairoAttractions)
          p.id: p,
      };

  final Map<String, AttractionModel> _byId;

  AttractionModel? find(String placeId) => _byId[placeId];

  String nameOf(String placeId) => _byId[placeId]?.name ?? _humanize(placeId);

  static String _humanize(String id) => id
      .split('_')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
