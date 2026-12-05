import 'package:waylora/features/attraction_details/data/models/place_details.dart';

abstract interface class PlaceDetailsDataSource {
  /// Details for [placeId], or `null` when the source does not know it.
  Future<PlaceDetails?> fetch(String placeId);
}
