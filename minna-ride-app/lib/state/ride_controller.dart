import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/app_config.dart';
import '../data/dummy_data.dart';
import '../models/driver.dart';
import '../models/place.dart';
import '../models/ride.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';
import '../services/pricing.dart';
import '../services/route_service.dart';
import 'app_state.dart';

enum BookingPhase { idle, choosing, searching, enRoute, arrived, onTrip, completed }

/// Drives one booking from "Where to?" to the rating screen.
///
/// Rides matched to a simulated driver (always the case offline, and for the
/// API's demo drivers) are animated on the phone. Rides a real driver accepts
/// in the driver app are followed by polling the API.
class RideController extends ChangeNotifier {
  RideController(this.app);

  final AppState app;
  final _rnd = Random();

  BookingPhase phase = BookingPhase.idle;
  Place? pickup;
  Place? dropoff;
  List<Driver> nearbyDrivers = [];

  bool loadingOptions = false;
  double distanceKm = 0;
  List<RideOption> options = [];
  String? selectedCode;
  PaymentMethod payment = PaymentMethod.cash;

  Ride? ride;
  Driver? driver;
  double driverHeading = 0;
  List<LatLng> route = [];
  List<LatLng> previewRoute = [];
  double progress = 0;
  double liveFare = 0;
  String? error;

  Timer? _anim;
  Timer? _poll;
  Timer? _drift;
  Timer? _arrivedWait;
  bool _disposed = false;

  RideOption? get selected => options.where((o) => o.vehicle.code == selectedCode).firstOrNull;
  bool get isFollowingRealDriver => app.useApi && driver != null && !driver!.isDemo;

  Future<void> init() async {
    pickup = await LocationService.currentPickup();
    await _loadNearbyDrivers();
    _drift = Timer.periodic(const Duration(seconds: 2), (_) => _driftDrivers());
    if (app.useApi) {
      // Clear any ride left open by a previous session so a new one can start.
      try {
        final active = await app.api.get('rides/active/');
        if (active != null) await app.api.post('rides/${active['id']}/cancel/');
      } catch (_) {}
    }
    _notify();
  }

  Future<void> _loadNearbyDrivers() async {
    final p = pickup ?? DummyData.minnaCentre;
    final dummies = DummyData.driversAround(p.lat, p.lng);
    if (app.backendOnline) {
      try {
        final list = await app.api.get('drivers/nearby/') as List;
        // The API only shares positions; reuse dummy profiles for the markers.
        nearbyDrivers = [
          for (var i = 0; i < list.length; i++)
            dummies[i % dummies.length].movedTo(LatLng((list[i]['lat'] as num).toDouble(), (list[i]['lng'] as num).toDouble())),
        ];
        return;
      } catch (_) {}
    }
    nearbyDrivers = dummies;
  }

  /// Nudges idle cars a little so the home map feels alive.
  void _driftDrivers() {
    if (phase != BookingPhase.idle && phase != BookingPhase.choosing) return;
    nearbyDrivers = nearbyDrivers
        .map((d) => d.movedTo(LatLng(d.lat + (_rnd.nextDouble() - 0.5) * 0.0006, d.lng + (_rnd.nextDouble() - 0.5) * 0.0006)))
        .toList();
    _notify();
  }

  // --- Choosing a trip -----------------------------------------------------------

  Future<void> setPickup(Place p) async {
    pickup = p;
    if (dropoff != null) await _quote();
    _notify();
  }

  Future<void> setDropoff(Place p) async {
    dropoff = p;
    phase = BookingPhase.choosing;
    error = null;
    _notify();
    await _quote();
  }

  void backToIdle() {
    phase = BookingPhase.idle;
    dropoff = null;
    options = [];
    previewRoute = [];
    error = null;
    _notify();
  }

  void select(String code) {
    selectedCode = code;
    _notify();
  }

  void setPayment(PaymentMethod m) {
    payment = m;
    _notify();
  }

  Future<void> _quote() async {
    final a = pickup!, b = dropoff!;
    loadingOptions = true;
    _notify();
    previewRoute = await RouteService.route(a.latLng, b.latLng);

    if (app.backendOnline) {
      try {
        final res = await app.api.post('rides/estimate/', {
          'pickup': a.toJson(),
          'dropoff': b.toJson(),
        });
        distanceKm = (res['distance_km'] as num).toDouble();
        options = (res['options'] as List).map((o) {
          final vt = app.vehicleTypes.firstWhere((v) => v.code == o['code'], orElse: () => DummyData.vehicleTypes.first);
          return RideOption(
            vehicle: vt,
            fare: double.parse('${o['fare']}'),
            etaMin: o['eta_min'],
            tripMin: o['trip_min'],
          );
        }).toList();
      } catch (_) {
        _localQuote(a, b);
      }
    } else {
      _localQuote(a, b);
    }
    selectedCode ??= options.isNotEmpty ? options.first.vehicle.code : null;
    loadingOptions = false;
    _notify();
  }

  void _localQuote(Place a, Place b) {
    distanceKm = Pricing.roadDistanceKm(a.latLng, b.latLng);
    options = app.vehicleTypes.map((vt) {
      final ofType = nearbyDrivers.where((d) => d.vehicleCode == vt.code).toList();
      int? eta;
      if (ofType.isNotEmpty) {
        final nearestKm = ofType.map((d) => Pricing.roadDistanceKm(d.latLng, a.latLng)).reduce(min);
        eta = max(2, (nearestKm / vt.avgSpeedKmh * 60).round() + 1);
      }
      return RideOption(
        vehicle: vt,
        fare: Pricing.fare(app.pricing, vt, distanceKm),
        etaMin: eta,
        tripMin: Pricing.tripMinutes(distanceKm, vt.avgSpeedKmh),
      );
    }).toList();
  }

  // --- Requesting and matching -----------------------------------------------------

  Future<void> requestRide() async {
    final opt = selected;
    if (opt == null || pickup == null || dropoff == null) return;
    if (payment == PaymentMethod.wallet && app.walletBalance < opt.fare) {
      error = 'Your wallet balance is too low. Top up or choose another payment method.';
      _notify();
      return;
    }
    error = null;
    phase = BookingPhase.searching;
    _notify();

    if (app.useApi) {
      try {
        final res = await app.api.post('rides/', {
          'pickup': pickup!.toJson(),
          'dropoff': dropoff!.toJson(),
          'vehicle_type': opt.vehicle.code,
          'payment_method': payment.name,
        });
        ride = Ride.fromJson(res);
        _pollForDriver(DateTime.now());
      } on ApiException catch (e) {
        _searchFailed(e.message);
      } catch (_) {
        _searchFailed('Could not reach Minna Ride. Check your connection.');
      }
      return;
    }

    // Offline demo: "find" the nearest simulated driver after a short search.
    ride = Ride(
      id: -DateTime.now().millisecondsSinceEpoch,
      status: RideStatus.searching,
      pickup: pickup!,
      dropoff: dropoff!,
      vehicleCode: opt.vehicle.code,
      vehicleName: opt.vehicle.name,
      distanceKm: distanceKm,
      durationMin: opt.tripMin,
      fare: opt.fare,
      paymentMethod: payment,
      createdAt: DateTime.now(),
      isLocal: true,
    );
    final searchFor = Duration(milliseconds: 4000 + _rnd.nextInt(2500));
    _poll = Timer(searchFor, () {
      if (phase != BookingPhase.searching) return;
      final candidates = nearbyDrivers.where((d) => d.vehicleCode == opt.vehicle.code).toList()
        ..sort((x, y) => Pricing.haversineKm(x.latLng, pickup!.latLng).compareTo(Pricing.haversineKm(y.latLng, pickup!.latLng)));
      if (candidates.isEmpty) {
        _searchFailed('No ${opt.vehicle.name} drivers nearby right now. Try another ride type.');
        return;
      }
      ride!.driver = candidates.first;
      ride!.status = RideStatus.accepted;
      _onDriverAssigned();
    });
  }

  void _pollForDriver(DateTime started) {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 2), (t) async {
      if (phase != BookingPhase.searching || ride == null) return t.cancel();
      if (DateTime.now().difference(started).inSeconds > 90) {
        t.cancel();
        await _cancelOnServer();
        return _searchFailed('No drivers accepted your request. Please try again.');
      }
      try {
        final r = Ride.fromJson(await app.api.get('rides/${ride!.id}/'));
        if (r.status == RideStatus.accepted && r.driver != null) {
          t.cancel();
          ride = r;
          _onDriverAssigned();
        } else if (r.status == RideStatus.cancelled) {
          t.cancel();
          _searchFailed('The ride was cancelled.');
        }
      } catch (_) {/* try again next tick */}
    });
  }

  void _searchFailed(String msg) {
    _poll?.cancel();
    error = msg;
    phase = BookingPhase.choosing;
    ride = null;
    _notify();
  }

  Future<void> _onDriverAssigned() async {
    driver = ride!.driver;
    phase = BookingPhase.enRoute;
    progress = 0;
    route = await RouteService.route(driver!.latLng, pickup!.latLng);
    _notify();
    if (isFollowingRealDriver) {
      _followRealDriver();
    } else {
      _animate(AppConfig.demoDriverApproachSeconds, onDone: _driverArrived);
    }
  }

  void _driverArrived() {
    phase = BookingPhase.arrived;
    ride?.status = RideStatus.arrived;
    _pushStatus(RideStatus.arrived);
    _notify();
    // In the demo the rider gets in after a few seconds.
    _arrivedWait = Timer(const Duration(seconds: 6), startTrip);
  }

  Future<void> startTrip() async {
    _arrivedWait?.cancel();
    if (phase != BookingPhase.arrived) return;
    phase = BookingPhase.onTrip;
    ride?.status = RideStatus.inProgress;
    _pushStatus(RideStatus.inProgress);
    progress = 0;
    liveFare = app.pricing.baseFare;
    route = previewRoute.isNotEmpty ? previewRoute : await RouteService.route(pickup!.latLng, dropoff!.latLng);
    _notify();
    _animate(AppConfig.demoTripSeconds, onTick: _updateFare, onDone: _tripCompleted);
  }

  void _updateFare() {
    final total = ride?.fare ?? 0;
    final base = min(app.pricing.baseFare, total);
    liveFare = base + (total - base) * progress;
  }

  void _tripCompleted() {
    liveFare = ride?.fare ?? liveFare;
    phase = BookingPhase.completed;
    ride?.status = RideStatus.completed;
    _pushStatus(RideStatus.completed);
    _notify();
  }

  /// Moves the driver marker along [route] over [seconds].
  void _animate(int seconds, {VoidCallback? onTick, required VoidCallback onDone}) {
    _anim?.cancel();
    const tick = Duration(milliseconds: 100);
    final step = tick.inMilliseconds / (seconds * 1000);
    _anim = Timer.periodic(tick, (t) {
      progress = min(1, progress + step);
      if (route.length > 1 && driver != null) {
        final (pos, heading) = RouteService.pointAt(route, progress);
        driver = driver!.movedTo(pos);
        driverHeading = heading;
      }
      onTick?.call();
      _notify();
      if (progress >= 1) {
        t.cancel();
        onDone();
      }
    });
  }

  /// A real driver is moving the ride along from the driver app.
  void _followRealDriver() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (t) async {
      try {
        final r = Ride.fromJson(await app.api.get('rides/${ride!.id}/'));
        if (r.driver != null) {
          final old = driver!.latLng;
          driver = r.driver;
          if (old != driver!.latLng) driverHeading = RouteService.bearing(old, driver!.latLng);
        }
        ride = r;
        switch (r.status) {
          case RideStatus.arrived when phase == BookingPhase.enRoute:
            phase = BookingPhase.arrived;
          case RideStatus.inProgress when phase != BookingPhase.onTrip:
            phase = BookingPhase.onTrip;
            route = previewRoute;
            liveFare = r.fare;
          case RideStatus.completed:
            t.cancel();
            liveFare = r.fare;
            phase = BookingPhase.completed;
          case RideStatus.cancelled:
            t.cancel();
            _searchFailed('Your driver cancelled the ride.');
          default:
            break;
        }
        _notify();
      } catch (_) {}
    });
  }

  Future<void> _pushStatus(RideStatus s) async {
    if (!app.useApi || ride == null || ride!.isLocal || isFollowingRealDriver) return;
    try {
      await app.api.post('rides/${ride!.id}/status/', {'status': rideStatusToApi(s)});
    } catch (_) {}
  }

  Future<void> _cancelOnServer() async {
    if (app.useApi && ride != null && !ride!.isLocal) {
      try {
        await app.api.post('rides/${ride!.id}/cancel/');
      } catch (_) {}
    }
  }

  Future<void> cancelRide() async {
    _anim?.cancel();
    _poll?.cancel();
    _arrivedWait?.cancel();
    await _cancelOnServer();
    ride = null;
    driver = null;
    route = [];
    phase = dropoff == null ? BookingPhase.idle : BookingPhase.choosing;
    _notify();
  }

  // --- Paying and rating ------------------------------------------------------------

  Future<void> finish({required PaymentMethod method, required double tip, required int stars, String comment = ''}) async {
    final r = ride!;
    r
      ..paymentMethod = method
      ..tip = tip
      ..rating = stars
      ..isPaid = true;
    if (app.useApi && !r.isLocal) {
      await app.api.post('rides/${r.id}/pay/', {'payment_method': method.name, 'tip': tip});
      await app.api.post('rides/${r.id}/rate/', {'stars': stars, 'comment': comment});
      await app.refreshAll();
    } else {
      app.recordOfflineRide(r);
    }
    reset();
  }

  void reset() {
    _anim?.cancel();
    _poll?.cancel();
    _arrivedWait?.cancel();
    phase = BookingPhase.idle;
    dropoff = null;
    ride = null;
    driver = null;
    options = [];
    route = [];
    previewRoute = [];
    progress = 0;
    error = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _anim?.cancel();
    _poll?.cancel();
    _drift?.cancel();
    _arrivedWait?.cancel();
    super.dispose();
  }
}
