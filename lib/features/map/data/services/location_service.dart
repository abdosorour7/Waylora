import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationAccessState {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

class LocationService {
  LocationSettings _buildLocationSettings({int distanceFilterMeters = 0}) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
        intervalDuration: const Duration(seconds: 2),
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilterMeters,
    );
  }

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

  Future<LatLng?> getCurrentLocation() async {
    final access = await ensurePermission();
    if (access != LocationAccessState.granted) return null;

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: _buildLocationSettings(),
      ).timeout(const Duration(seconds: 6));
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        return LatLng(lastKnown.latitude, lastKnown.longitude);
      }
      return null;
    }
  }

  Stream<LatLng> watchPosition({int distanceFilterMeters = 2}) {
    return Geolocator.getPositionStream(
      locationSettings: _buildLocationSettings(
        distanceFilterMeters: distanceFilterMeters,
      ),
    ).map((pos) => LatLng(pos.latitude, pos.longitude));
  }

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