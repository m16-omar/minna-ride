import '../config/formatters.dart';

/// A ride category (Keke, Mini Car, Sedan, SUV) and how it is priced.
class VehicleType {
  const VehicleType({
    required this.code,
    required this.name,
    required this.description,
    required this.category,
    required this.seats,
    required this.classMultiplier,
    required this.avgSpeedKmh,
  });

  final String code;
  final String name;
  final String description;
  final String category; // 'keke' or 'car'
  final int seats;
  final double classMultiplier;
  final int avgSpeedKmh;

  bool get isKeke => category == 'keke';

  factory VehicleType.fromJson(Map<String, dynamic> j) => VehicleType(
        code: j['code'],
        name: j['name'],
        description: j['description'] ?? '',
        category: j['category'],
        seats: j['seats'],
        classMultiplier: toDouble(j['class_multiplier']),
        avgSpeedKmh: j['avg_speed_kmh'],
      );
}

/// A priced option shown on the booking sheet for one trip.
class RideOption {
  const RideOption({
    required this.vehicle,
    required this.fare,
    required this.etaMin,
    required this.tripMin,
  });

  final VehicleType vehicle;
  final double fare;
  final int? etaMin; // null when no driver of this type is nearby
  final int tripMin;
}

class PricingConfig {
  const PricingConfig({
    this.baseFare = 500,
    this.kekePerKm = 250,
    this.carPerKm = 350,
    this.minimumFare = 700,
    this.surgeEnabled = false,
    this.surgeMultiplier = 1.5,
    this.commissionPercent = 15,
  });

  final double baseFare;
  final double kekePerKm;
  final double carPerKm;
  final double minimumFare;
  final bool surgeEnabled;
  final double surgeMultiplier;
  final double commissionPercent;

  double get activeSurge => surgeEnabled ? surgeMultiplier : 1.0;

  factory PricingConfig.fromJson(Map<String, dynamic> j) => PricingConfig(
        baseFare: toDouble(j['base_fare']),
        kekePerKm: toDouble(j['keke_per_km']),
        carPerKm: toDouble(j['car_per_km']),
        minimumFare: toDouble(j['minimum_fare']),
        surgeEnabled: j['surge_enabled'] == true,
        surgeMultiplier: toDouble(j['surge_multiplier']),
        commissionPercent: toDouble(j['driver_commission_percent']),
      );
}
