import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/formatters.dart';

class Driver {
  const Driver({
    required this.id,
    required this.name,
    required this.phone,
    required this.photoUrl,
    required this.vehicleCode,
    required this.vehicleName,
    required this.carModel,
    required this.carColor,
    required this.plate,
    required this.rating,
    required this.totalTrips,
    required this.lat,
    required this.lng,
    this.isDemo = true,
  });

  final int id;
  final String name;
  final String phone;
  final String photoUrl;
  final String vehicleCode;
  final String vehicleName;
  final String carModel;
  final String carColor;
  final String plate;
  final double rating;
  final int totalTrips;
  final double lat;
  final double lng;
  final bool isDemo;

  LatLng get latLng => LatLng(lat, lng);
  String get firstName => name.split(' ').first;

  factory Driver.fromJson(Map<String, dynamic> j) => Driver(
        id: j['id'],
        name: j['name'] ?? 'Driver',
        phone: j['phone'] ?? '',
        photoUrl: j['photo_url'] ?? '',
        vehicleCode: j['vehicle_type'] ?? '',
        vehicleName: j['vehicle_name'] ?? '',
        carModel: j['car_model'] ?? '',
        carColor: j['car_color'] ?? '',
        plate: j['plate_number'] ?? '',
        rating: toDouble(j['rating']),
        totalTrips: j['total_trips'] ?? 0,
        lat: toDouble(j['lat']),
        lng: toDouble(j['lng']),
        isDemo: j['is_demo'] ?? true,
      );

  Driver movedTo(LatLng p) => Driver(
        id: id, name: name, phone: phone, photoUrl: photoUrl, vehicleCode: vehicleCode,
        vehicleName: vehicleName, carModel: carModel, carColor: carColor, plate: plate,
        rating: rating, totalTrips: totalTrips, lat: p.latitude, lng: p.longitude, isDemo: isDemo,
      );
}
