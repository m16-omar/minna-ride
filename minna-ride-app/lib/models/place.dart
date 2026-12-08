import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/formatters.dart';

class Place {
  const Place({required this.name, required this.lat, required this.lng, this.area = ''});

  final String name;
  final String area;
  final double lat;
  final double lng;

  LatLng get latLng => LatLng(lat, lng);

  factory Place.fromJson(Map<String, dynamic> j) =>
      Place(name: j['name'], area: j['area'] ?? '', lat: toDouble(j['lat']), lng: toDouble(j['lng']));

  Map<String, dynamic> toJson() => {'name': name, 'area': area, 'lat': lat, 'lng': lng};

  Place copyWith({String? name}) => Place(name: name ?? this.name, area: area, lat: lat, lng: lng);
}
