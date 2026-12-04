class PlacesApiConstants {
  PlacesApiConstants._();

  /// Pass via: flutter run --dart-define=PLACES_API_KEY=your_key_here
  /// When empty, AttractionsRepository automatically falls back to local Cairo mock data.
  static const String apiKey = String.fromEnvironment(
    'PLACES_API_KEY',
    defaultValue: '',
  );

  static bool get hasApiKey => apiKey.trim().isNotEmpty;

  static const String baseUrl = 'https://places.googleapis.com/v1';
  static const String searchNearbyEndpoint = '/places:searchNearby';
  static const String searchTextEndpoint = '/places:searchText';

  /// Default coordinates: Tahrir Square, Cairo, Egypt
  static const double defaultLat = 30.0444;
  static const double defaultLng = 31.2357;

  /// Field mask to minimize billing & payload size (Places API New)
  static const String fieldMask =
      'places.id,'
      'places.displayName,'
      'places.formattedAddress,'
      'places.location,'
      'places.rating,'
      'places.userRatingCount,'
      'places.primaryType,'
      'places.types,'
      'places.currentOpeningHours.openNow,'
      'places.photos,'
      'places.editorialSummary';

  static String buildPhotoUrl(String photoName, {int maxWidthPx = 800}) {
    return '$baseUrl/$photoName/media?maxWidthPx=$maxWidthPx&key=$apiKey';
  }
}
