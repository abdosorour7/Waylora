class PlacesApiConstants {
  PlacesApiConstants._();

  /// Pass via:
  /// flutter run --dart-define-from-file=env.json
  static const String apiKey = String.fromEnvironment(
    'OPENTRIPMAP_API_KEY',
    defaultValue: '',
  );

  static const String geoapifyApiKey = String.fromEnvironment(
    'GEOAPIFY_API_KEY',
    defaultValue: '',
  );

  static bool get hasApiKey => apiKey.trim().isNotEmpty;
  static bool get hasGeoapifyApiKey => geoapifyApiKey.trim().isNotEmpty;

  // OpenTripMap (Primary discovery, photos, Wikipedia extracts & fame ratings)
  static const String baseUrl = 'https://api.opentripmap.com/0.1/en/places';
  static const String radiusEndpoint = '/radius';
  static const String autosuggestEndpoint = '/autosuggest';
  static const String detailsEndpoint = '/xid';

  // Geoapify (Opening hours, contact enrichment & Walk/Drive routing)
  static const String geoapifyBaseUrl = 'https://api.geoapify.com/v2';
  static const String placesEndpoint = '/places';

  /// Default coordinates: Tahrir Square, Cairo, Egypt
  static const double defaultLat = 30.0444;
  static const double defaultLng = 31.2357;

  /// OpenTripMap kinds mapped to Waylora's category tabs
  static const String defaultKinds =
      'museums,'
      'historic,'
      'architecture,'
      'cultural,'
      'religion,'
      'natural,'
      'gardens_and_parks,'
      'foods,'
      'shops';

  /// Geoapify categories for opening-hours enrichment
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