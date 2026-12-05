import 'package:waylora/features/attraction_details/data/datasources/place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';

/// Details for the offline sample attractions (`MockAttractionsDataSource`).
///
/// Egyptian Museum and Giza hours match egymonuments.gov.eg (checked
/// 2026-12). The others are SAMPLE hours for demos and offline use: check the
/// official sites before relying on them.
class MockPlaceDetailsDataSource implements PlaceDetailsDataSource {
  const MockPlaceDetailsDataSource();

  static const Duration _latency = Duration(milliseconds: 350);

  static final Map<String, PlaceDetails> _details = {
    'egyptian_museum': PlaceDetails(
      rawOpeningHours: 'Mo-Su 08:00-17:00',
      website: 'https://egymonuments.gov.eg/en/museums/egyptian-museum',
    ),
    'coptic_museum': PlaceDetails(rawOpeningHours: 'Mo-Su 09:00-16:00'),
    'khan_el_khalili': PlaceDetails(rawOpeningHours: 'Mo-Su 10:00-23:00'),
    'citadel_of_saladin': PlaceDetails(rawOpeningHours: 'Mo-Su 08:00-17:00'),
    'al_azhar_park': PlaceDetails(rawOpeningHours: 'Mo-Su 09:00-22:00'),
    'giza_pyramids': PlaceDetails(
      rawOpeningHours: 'Mo-Su 07:00-17:00',
      website:
          'https://egymonuments.gov.eg/en/archaeological-sites/giza-plateau',
    ),
  };

  bool knows(String placeId) => _details.containsKey(placeId);

  @override
  Future<PlaceDetails?> fetch(String placeId) =>
      Future.delayed(_latency, () => _details[placeId]);
}
