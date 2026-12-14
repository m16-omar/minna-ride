import 'dart:math';

import '../models/driver.dart';
import '../models/place.dart';
import '../models/ride.dart';
import '../models/vehicle.dart';
import '../services/pricing.dart';

/// Demo data mirroring the API's seed_demo command, used when the app runs
/// without a backend. Coordinates are approximate.
class DummyData {
  DummyData._();

  static const minnaCentre = Place(name: 'Minna City Centre', area: 'Central Minna', lat: 9.6139, lng: 6.5569);

  static const places = <Place>[
    minnaCentre,
    Place(name: 'Tunga', area: 'Tunga', lat: 9.6010, lng: 6.5390),
    Place(name: 'Bosso', area: 'Bosso', lat: 9.6530, lng: 6.5190),
    Place(name: 'Maitumbi', area: 'Maitumbi', lat: 9.6400, lng: 6.5680),
    Place(name: 'Kpakungu', area: 'Kpakungu', lat: 9.5890, lng: 6.5330),
    Place(name: 'Chanchaga', area: 'Chanchaga', lat: 9.5660, lng: 6.5560),
    Place(name: 'Dutsen Kura', area: 'Dutsen Kura', lat: 9.6420, lng: 6.5460),
    Place(name: 'F-Layout', area: 'F-Layout', lat: 9.6060, lng: 6.5480),
    Place(name: 'Mobil Roundabout', area: 'Central Minna', lat: 9.6160, lng: 6.5520),
    Place(name: 'Minna Central Market', area: 'Central Minna', lat: 9.6175, lng: 6.5600),
    Place(name: 'FUT Minna (Bosso Campus)', area: 'Bosso', lat: 9.6540, lng: 6.5235),
    Place(name: 'FUT Minna (Gidan Kwano)', area: 'Gidan Kwano', lat: 9.5330, lng: 6.4570),
    Place(name: 'IBB University Hospital', area: 'Minna', lat: 9.6250, lng: 6.5380),
    Place(name: 'Shiroro Hotel', area: 'Central Minna', lat: 9.6120, lng: 6.5440),
    Place(name: 'Minna Railway Station', area: 'Central Minna', lat: 9.6205, lng: 6.5545),
    Place(name: 'Barkin Sale', area: 'Barkin Sale', lat: 9.6290, lng: 6.5180),
    Place(name: 'Sauka Kahuta', area: 'Sauka Kahuta', lat: 9.6080, lng: 6.5680),
    Place(name: 'Minna Airport', area: 'Maikunkele', lat: 9.6520, lng: 6.4620),
  ];

  static const vehicleTypes = <VehicleType>[
    VehicleType(code: 'keke', name: 'Keke', description: 'Affordable tricycle rides', category: 'keke', seats: 3, classMultiplier: 1.0, avgSpeedKmh: 25),
    VehicleType(code: 'mini', name: 'Mini Car', description: 'Compact car for quick trips', category: 'car', seats: 4, classMultiplier: 1.0, avgSpeedKmh: 32),
    VehicleType(code: 'sedan', name: 'Sedan', description: 'Comfortable everyday rides', category: 'car', seats: 4, classMultiplier: 1.2, avgSpeedKmh: 35),
    VehicleType(code: 'suv', name: 'SUV', description: 'Spacious rides for groups', category: 'car', seats: 6, classMultiplier: 1.6, avgSpeedKmh: 35),
  ];

  static const _drivers = [
    ('Musa Abubakar', 'keke', 'Bajaj RE Keke', 'Yellow', 'MNA-201-KK', 4.92, 1240, 'men/30'),
    ('Ibrahim Sani', 'keke', 'TVS King Deluxe', 'Green', 'MNA-318-KK', 4.85, 860, 'men/16'),
    ('Aisha Mohammed', 'keke', 'Bajaj RE Keke', 'Yellow', 'MNA-442-KK', 4.97, 1530, 'women/36'),
    ('Yusuf Danladi', 'keke', 'Piaggio Ape', 'Blue', 'MNA-509-KK', 4.78, 410, 'men/53'),
    ('Emeka Okafor', 'mini', 'Toyota Yaris', 'Silver', 'MKW-123-NG', 4.88, 720, 'men/54'),
    ('Fatima Bello', 'mini', 'Kia Picanto', 'Red', 'MKW-456-NG', 4.95, 980, 'women/62'),
    ('Usman Garba', 'sedan', 'Toyota Corolla 2016', 'Black', 'LKJ-782-NG', 4.90, 2100, 'men/80'),
    ('Grace Adeyemi', 'sedan', 'Honda Accord 2015', 'Grey', 'ABC-901-NG', 4.83, 650, 'women/92'),
    ('Abdullahi Kolo', 'sedan', 'Toyota Camry 2017', 'White', 'MNA-777-AA', 4.96, 1890, 'men/91'),
    ('Hassan Idris', 'suv', 'Toyota Highlander', 'Black', 'MNA-650-SV', 4.91, 540, 'men/83'),
    ('Zainab Yakubu', 'suv', 'Lexus RX 350', 'White', 'MNA-888-SV', 4.99, 330, 'women/16'),
    ('Bala Ndagi', 'keke', 'Bajaj RE Keke', 'Yellow', 'MNA-233-KK', 4.80, 1010, 'men/59'),
  ];

  /// Drivers scattered around a point, so cars show up near the user.
  static List<Driver> driversAround(double lat, double lng) {
    final rnd = Random(7);
    var i = 0;
    return _drivers.map((d) {
      i++;
      final vt = vehicleTypes.firstWhere((v) => v.code == d.$2);
      return Driver(
        id: i,
        name: d.$1,
        phone: '+23480900000${i.toString().padLeft(2, '0')}',
        photoUrl: 'https://randomuser.me/api/portraits/${d.$8}.jpg',
        vehicleCode: vt.code,
        vehicleName: vt.name,
        carModel: d.$3,
        carColor: d.$4,
        plate: d.$5,
        rating: d.$6,
        totalTrips: d.$7,
        lat: lat + (rnd.nextDouble() - 0.5) * 0.03,
        lng: lng + (rnd.nextDouble() - 0.5) * 0.03,
      );
    }).toList();
  }

  static const riderNames = ['Amina Usman', 'Sadiq Lawal', 'Halima Jibrin', 'Tunde Bakare', 'Maryam Salihu', 'Chidi Eze'];

  /// Past rides for Trip History in offline demo mode.
  static List<Ride> history(PricingConfig pricing) {
    final rnd = Random(11);
    final drivers = driversAround(minnaCentre.lat, minnaCentre.lng);
    final now = DateTime.now();
    return List.generate(8, (n) {
      final a = places[rnd.nextInt(places.length)];
      var b = places[rnd.nextInt(places.length)];
      if (b.name == a.name) b = places[(places.indexOf(a) + 3) % places.length];
      final vt = vehicleTypes[rnd.nextInt(vehicleTypes.length)];
      final km = Pricing.roadDistanceKm(a.latLng, b.latLng);
      return Ride(
        id: -(n + 1),
        status: RideStatus.completed,
        pickup: a,
        dropoff: b,
        vehicleCode: vt.code,
        vehicleName: vt.name,
        distanceKm: km,
        durationMin: Pricing.tripMinutes(km, vt.avgSpeedKmh),
        fare: Pricing.fare(pricing, vt, km),
        tip: [0.0, 0.0, 100.0, 200.0][rnd.nextInt(4)],
        paymentMethod: PaymentMethod.values[rnd.nextInt(3)],
        isPaid: true,
        rating: [4, 5, 5][rnd.nextInt(3)],
        createdAt: now.subtract(Duration(days: n * 2 + 1, hours: rnd.nextInt(9))),
        driver: drivers.firstWhere((d) => d.vehicleCode == vt.code),
        isLocal: true,
      );
    });
  }
}
