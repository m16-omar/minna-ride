import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/dummy_data.dart';
import '../models/place.dart';
import 'pricing.dart';

class LocationService {
  LocationService._();

  /// The rider's position, or Minna City Centre when location is off or the
  /// device is far from Minna (the emulator defaults to California).
  static Future<Place> currentPickup() async {
    final pos = await _position();
    if (pos == null || Pricing.haversineKm(pos, DummyData.minnaCentre.latLng) > 40) {
      return DummyData.minnaCentre.copyWith(name: 'Minna City Centre');
    }
    final near = nearestPlace(pos);
    return Place(name: 'Near ${near.name}', area: near.area, lat: pos.latitude, lng: pos.longitude);
  }

  static Place nearestPlace(LatLng p) {
    final list = [...DummyData.places]
      ..sort((a, b) => Pricing.haversineKm(p, a.latLng).compareTo(Pricing.haversineKm(p, b.latLng)));
    return list.first;
  }

  /// The device's position, or null when location is off or not allowed.
  static Future<LatLng?> currentLatLng() => _position();

  static Future<bool> hasPermission() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  static Future<LatLng?> _position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }
}
