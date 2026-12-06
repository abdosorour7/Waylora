import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationAccessState {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

class LocationService {
  /// Ensures device GPS is enabled and runtime permission is granted.
  Future<LocationAccessState> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationAccessState.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse =>
      LocationAccessState.granted,
      LocationPermission.deniedForever => LocationAccessState.deniedForever,
      _ => LocationAccessState.denied,
    };
  }

  /// Fetches a single current GPS fix, or returns null if permission is unavailable.
  Future<LatLng?> getCurrentLocation() async {
    final access = await ensurePermission();
    if (access != LocationAccessState.granted) return null;

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return LatLng(pos.latitude, pos.longitude);
  }

  /// Emits updated coordinates every 10 meters of movement for proximity checks.
  Stream<LatLng> watchPosition({int distanceFilterMeters = 10}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    ).map((pos) => LatLng(pos.latitude, pos.longitude));
  }

  /// Native Haversine distance in meters between two map points.
  double distanceBetween(LatLng from, LatLng to) {
    return Geolocator.distanceBetween(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );
  }

  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}