import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

/// Extra facts about a place that the list endpoint does not return.
class PlaceDetails {
  PlaceDetails({this.rawOpeningHours, this.website, this.phone})
    : openingHours = OpeningHoursParser.tryParse(rawOpeningHours);

  /// The OSM `opening_hours` text as published, e.g. `Mo-Fr 09:00-17:00`.
  final String? rawOpeningHours;

  /// Parsed [rawOpeningHours]; `null` when missing or not understood.
  final OpeningHours? openingHours;

  final String? website;
  final String? phone;

  bool get hasOpeningHours =>
      rawOpeningHours != null && rawOpeningHours!.trim().isNotEmpty;
}
