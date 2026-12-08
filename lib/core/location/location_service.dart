import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';

/// The phone's location, for the Qibla and prayer times. Only used on the
/// phone; it is never sent anywhere.
abstract class LocationService {
  /// Current position as (latitude, longitude), or null when location is
  /// off, not allowed, or takes too long.
  Future<(double, double)?> current();

  /// The phone's time zone (e.g. Africa/Cairo), when known.
  Future<String?> timeZone();
}

class NoLocation implements LocationService {
  const NoLocation();

  @override
  Future<(double, double)?> current() async => null;

  @override
  Future<String?> timeZone() async => null;
}

class DeviceLocationService implements LocationService {
  @override
  Future<String?> timeZone() async {
    try {
      return (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<(double, double)?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      // A city-level fix is plenty for the Qibla and prayer times, and is
      // quick and easy on the battery.
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return (p.latitude, p.longitude);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition().catchError(
        (_) => null,
      );
      return last == null ? null : (last.latitude, last.longitude);
    }
  }
}
