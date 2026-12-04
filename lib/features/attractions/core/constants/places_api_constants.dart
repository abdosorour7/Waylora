class PlacesApiConstants {
  PlacesApiConstants._();

  /// Pass via:
  /// flutter run --dart-define-from-file=env.json
  static const String apiKey = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
    defaultValue: '',
  );

  static bool get hasApiKey => apiKey.trim().isNotEmpty;

  static const String baseUrl = 'https://api.geoapify.com/v2';
  static const String placesEndpoint = '/places';

  /// Default coordinates: Tahrir Square, Cairo, Egypt
  static const double defaultLat = 30.0444;
  static const double defaultLng = 31.2357;

  /// Geoapify categories mapped to Waylora's Museums, History, Nature, and Food tabs
  static const String defaultCategories =
      'tourism.sights,'
      'entertainment.museum,'
      'heritage,'
      'leisure.park,'
      'catering.restaurant,'
      'catering.cafe';

  /// Legacy compatibility stub for AttractionModel.fromGooglePlaceJson
  static String buildPhotoUrl(String photoName, {int maxWidthPx = 800}) => '';
}
