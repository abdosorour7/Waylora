import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

/// Extra facts about a place that the list endpoint does not return.
class PlaceDetails {
  PlaceDetails({this.rawOpeningHours, this.website, this.phone, this.fee})
    : openingHours = OpeningHoursParser.tryParse(rawOpeningHours);

  /// The OSM `opening_hours` text as published, e.g. `Mo-Fr 09:00-17:00`.
  final String? rawOpeningHours;

  /// Parsed [rawOpeningHours]; `null` when missing or not understood.
  final OpeningHours? openingHours;

  final String? website;
  final String? phone;

  /// OSM `fee` tag: usually `yes` or `no`, sometimes free text.
  final String? fee;

  /// `true`/`false` when OSM says whether entry costs money; `null` if unknown.
  bool? get hasEntryFee => switch (fee?.trim().toLowerCase()) {
    'no' => false,
    null || '' => null,
    _ => true,
  };

  bool get hasOpeningHours =>
      rawOpeningHours != null && rawOpeningHours!.trim().isNotEmpty;
}
