import 'dart:math';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/vehicle.dart';

export '../models/vehicle.dart' show PricingConfig;

/// Same maths as the API's rides/pricing.py, so offline quotes match the
/// server's. Keep the two in step.
class Pricing {
  Pricing._();

  static const roadFactor = 1.3;
  static const minDistanceKm = 0.5;

  static double haversineKm(LatLng a, LatLng b) {
    const r = 6371.0;
    final p1 = a.latitude * pi / 180, p2 = b.latitude * pi / 180;
    final dp = (b.latitude - a.latitude) * pi / 180;
    final dl = (b.longitude - a.longitude) * pi / 180;
    final h = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2);
    return 2 * r * asin(sqrt(h));
  }

  static double roadDistanceKm(LatLng a, LatLng b) {
    final km = max(haversineKm(a, b) * roadFactor, minDistanceKm);
    return (km * 10).round() / 10;
  }

  static int tripMinutes(double km, int speedKmh) => max(3, (km / speedKmh * 60).round() + 2);

  /// (base fare + per-km rate x km) x comfort class x surge, rounded up to ₦50.
  static double fare(PricingConfig p, VehicleType v, double km) {
    final perKm = v.isKeke ? p.kekePerKm : p.carPerKm;
    final surge = p.activeSurge;
    final raw = (p.baseFare + perKm * km) * v.classMultiplier * surge;
    final floor = p.minimumFare * surge;
    return (max(raw, floor) / 50).ceil() * 50.0;
  }
}
