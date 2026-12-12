import 'package:geolocator/geolocator.dart';

/// Result of a location-permission request.
enum LocationAccess {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  unavailable,
}

/// A latitude/longitude pair returned by the device.
class DeviceLocation {
  const DeviceLocation({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// Device location boundary.
///
/// The production implementation uses `geolocator`; tests can inject a fake
/// through `AppServices` without touching platform channels.
abstract class LocationService {
  Future<LocationAccess> requestAccess();
  Future<DeviceLocation?> currentLocation();
  Future<void> openSettings();
}

/// Real device location backed by `geolocator`.
///
/// Every platform call is wrapped: a missing plugin or a disabled service
/// reports a clear outcome instead of throwing into the UI.
class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationAccess> requestAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceDisabled;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccess.denied,
      };
    } catch (_) {
      return LocationAccess.unavailable;
    }
  }

  @override
  Future<DeviceLocation?> currentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last == null) return null;
        return DeviceLocation(
          latitude: last.latitude,
          longitude: last.longitude,
        );
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // Settings cannot be opened on this platform; the rationale stays.
    }
  }
}
