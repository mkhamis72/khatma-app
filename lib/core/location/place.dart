import 'dart:math';

import 'package:adhan_dart/adhan_dart.dart' show Coordinates, Qibla;

/// A country from the built-in list, located at its capital.
class Country {
  const Country(
    this.code,
    this.nameAr,
    this.nameEn,
    this.latitude,
    this.longitude,
    this.method,
  );

  final String code;
  final String nameAr;
  final String nameEn;
  final double latitude;
  final double longitude;

  /// Prayer-time calculation method usually followed there.
  final String method;
}

/// Where the user is, for the Qibla and prayer times. Either the phone's
/// location ([fromDevice]) or a country they picked (its capital).
class Place {
  const Place({
    required this.latitude,
    required this.longitude,
    required this.countryCode,
    required this.fromDevice,
  });

  final double latitude;
  final double longitude;
  final String countryCode;
  final bool fromDevice;

  /// Qibla direction in degrees clockwise from true north.
  double get qibla => Qibla.qibla(Coordinates(latitude, longitude));

  /// Great-circle distance to the Kaaba in kilometres.
  double get kmToMakkah => distanceKm(
    latitude,
    longitude,
    Qibla.makkah.latitude,
    Qibla.makkah.longitude,
  );

  Map<String, Object> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'country': countryCode,
    'device': fromDevice,
  };

  static Place? fromJson(Map<String, Object?> json) {
    final lat = json['lat'], lng = json['lng'], country = json['country'];
    if (lat is! num || lng is! num || country is! String) return null;
    return Place(
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      countryCode: country,
      fromDevice: json['device'] == true,
    );
  }
}

double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a =
      pow(sin(dLat / 2), 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(dLng / 2), 2);
  return 6371 * 2 * atan2(sqrt(a), sqrt(1 - a));
}

/// The country for a location from the phone (used for its name and the
/// prayer calculation method; the user can still pick another): the one
/// the phone's time zone names, when it is listed and nearby, else the
/// listed country whose capital is closest.
Country countryFor(
  List<Country> list,
  Map<String, String> timeZones,
  double lat,
  double lng,
  String? timeZone,
) {
  final nearest = nearestCountry(list, lat, lng);
  final code = timeZones[timeZone];
  if (code == null || code == nearest.code) return nearest;
  final zoned = list.where((c) => c.code == code).firstOrNull;
  if (zoned == null) return nearest;
  // Big countries put their capital far away (Los Angeles to Washington is
  // 3,700 km), so allow for that, but not for a zone left from a trip.
  final dist = (Country c) => distanceKm(lat, lng, c.latitude, c.longitude);
  return dist(zoned) <= dist(nearest) * 1.5 + 1000 ? zoned : nearest;
}

/// The listed country whose capital is closest.
Country nearestCountry(List<Country> list, double lat, double lng) {
  var best = list.first;
  var bestKm = double.infinity;
  for (final c in list) {
    final km = distanceKm(lat, lng, c.latitude, c.longitude);
    if (km < bestKm) {
      best = c;
      bestKm = km;
    }
  }
  return best;
}
