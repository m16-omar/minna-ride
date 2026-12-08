import '../config/formatters.dart';
import 'driver.dart';
import 'place.dart';

enum RideStatus { searching, accepted, arrived, inProgress, completed, cancelled }

RideStatus rideStatusFrom(String s) => switch (s) {
      'searching' => RideStatus.searching,
      'accepted' => RideStatus.accepted,
      'arrived' => RideStatus.arrived,
      'in_progress' => RideStatus.inProgress,
      'completed' => RideStatus.completed,
      _ => RideStatus.cancelled,
    };

String rideStatusToApi(RideStatus s) => switch (s) {
      RideStatus.inProgress => 'in_progress',
      _ => s.name,
    };

enum PaymentMethod { cash, transfer, card, wallet }

extension PaymentMethodX on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.cash => 'Cash',
        PaymentMethod.transfer => 'Transfer',
        PaymentMethod.card => 'Card',
        PaymentMethod.wallet => 'Wallet',
      };
}

PaymentMethod paymentFrom(String? s) =>
    PaymentMethod.values.firstWhere((m) => m.name == s, orElse: () => PaymentMethod.cash);

class Ride {
  Ride({
    required this.id,
    required this.status,
    required this.pickup,
    required this.dropoff,
    required this.vehicleCode,
    required this.vehicleName,
    required this.distanceKm,
    required this.durationMin,
    required this.fare,
    required this.paymentMethod,
    required this.createdAt,
    this.driver,
    this.tip = 0,
    this.isPaid = false,
    this.rating,
    this.riderName = '',
    this.riderPhone = '',
    this.isLocal = false,
  });

  /// Server id, or a negative number for rides that exist only on this phone.
  final int id;
  RideStatus status;
  final Place pickup;
  final Place dropoff;
  final String vehicleCode;
  final String vehicleName;
  final double distanceKm;
  final int durationMin;
  final double fare;
  PaymentMethod paymentMethod;
  final DateTime createdAt;
  Driver? driver;
  double tip;
  bool isPaid;
  int? rating;
  final String riderName;
  final String riderPhone;
  final bool isLocal;

  double get total => fare + tip;

  factory Ride.fromJson(Map<String, dynamic> j) => Ride(
        id: j['id'],
        status: rideStatusFrom(j['status']),
        pickup: Place(name: j['pickup_name'], lat: toDouble(j['pickup_lat']), lng: toDouble(j['pickup_lng'])),
        dropoff: Place(name: j['dropoff_name'], lat: toDouble(j['dropoff_lat']), lng: toDouble(j['dropoff_lng'])),
        vehicleCode: j['vehicle_type'],
        vehicleName: j['vehicle_name'] ?? '',
        distanceKm: toDouble(j['distance_km']),
        durationMin: j['duration_min'] ?? 0,
        fare: toDouble(j['final_fare'] ?? j['estimated_fare']),
        tip: toDouble(j['tip']),
        paymentMethod: paymentFrom(j['payment_method']),
        isPaid: j['is_paid'] == true,
        rating: j['rating'],
        createdAt: DateTime.tryParse(j['created_at'] ?? '') ?? DateTime.now(),
        driver: j['driver'] == null ? null : Driver.fromJson(j['driver']),
        riderName: j['rider_name'] ?? '',
        riderPhone: j['rider_phone'] ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'status': rideStatusToApi(status),
        'pickup_name': pickup.name, 'pickup_lat': pickup.lat, 'pickup_lng': pickup.lng,
        'dropoff_name': dropoff.name, 'dropoff_lat': dropoff.lat, 'dropoff_lng': dropoff.lng,
        'vehicle_type': vehicleCode,
        'vehicle_name': vehicleName,
        'distance_km': distanceKm,
        'duration_min': durationMin,
        'final_fare': fare,
        'tip': tip,
        'payment_method': paymentMethod.name,
        'is_paid': isPaid,
        'rating': rating,
        'created_at': createdAt.toIso8601String(),
        'rider_name': riderName,
        'driver': driver == null
            ? null
            : {
                'id': driver!.id, 'name': driver!.name, 'phone': driver!.phone, 'photo_url': driver!.photoUrl,
                'vehicle_type': driver!.vehicleCode, 'vehicle_name': driver!.vehicleName,
                'car_model': driver!.carModel, 'car_color': driver!.carColor, 'plate_number': driver!.plate,
                'rating': driver!.rating, 'total_trips': driver!.totalTrips, 'lat': driver!.lat, 'lng': driver!.lng,
              },
      };
}
