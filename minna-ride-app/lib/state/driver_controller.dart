import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/dummy_data.dart';
import '../models/ride.dart';
import '../services/location_service.dart';
import '../services/pricing.dart';
import '../services/route_service.dart';
import 'app_state.dart';

enum JobPhase { toPickup, atPickup, onTrip }

class DayEarning {
  DayEarning(this.date, this.net, this.trips);
  final DateTime date;
  final double net;
  final int trips;
}

/// Driver mode: go online, get ride requests, drive the job, see earnings.
///
/// With the API, requests are real rides booked by riders. Offline (or with
/// the "simulate request" button) the app invents nearby requests to demo.
class DriverController extends ChangeNotifier {
  DriverController(this.app);

  final AppState app;
  final _rnd = Random();
  static const requestTimeoutSeconds = 15;

  bool online = false;
  bool busy = false;
  LatLng position = DummyData.minnaCentre.latLng;
  double heading = 0;

  Ride? request;
  int requestSecondsLeft = requestTimeoutSeconds;
  Ride? job;
  JobPhase jobPhase = JobPhase.toPickup;
  List<LatLng> route = [];
  double progress = 0;
  Ride? justCompleted;

  // Earnings
  double todayNet = 0;
  int todayTrips = 0;
  double weekNet = 0;
  int weekTrips = 0;
  double walletBalance = 0;
  List<DayEarning> last7 = [];
  List<Ride> recent = [];
  final List<Ride> _localJobs = [];

  Timer? _poll;
  Timer? _countdown;
  Timer? _nextFake;
  Timer? _drive;
  bool _disposed = false;

  double get commission => app.pricing.commissionPercent / 100;
  double netFor(Ride r) => r.fare * (1 - commission) + r.tip;

  Future<void> init() async {
    final p = await LocationService.currentPickup();
    position = p.latLng;
    await refreshEarnings();
  }

  Future<void> setOnline(bool value) async {
    busy = true;
    _notify();
    if (app.useApi) {
      try {
        await app.api.post('driver/status/', {'online': value, 'lat': position.latitude, 'lng': position.longitude});
      } catch (_) {}
    }
    online = value;
    busy = false;
    _poll?.cancel();
    _nextFake?.cancel();
    if (!online) {
      _clearRequest();
    } else if (app.useApi) {
      _poll = Timer.periodic(const Duration(seconds: 4), (_) => _pollRequests());
      _pollRequests();
    } else {
      _scheduleFakeRequest();
    }
    _notify();
  }

  Future<void> _pollRequests() async {
    if (!online || job != null || request != null) return;
    try {
      final list = await app.api.get('driver/requests/') as List;
      if (list.isNotEmpty) _showRequest(Ride.fromJson(list.first));
    } catch (_) {}
  }

  void _scheduleFakeRequest() {
    _nextFake?.cancel();
    _nextFake = Timer(Duration(seconds: 5 + _rnd.nextInt(5)), simulateRequest);
  }

  /// Invents a ride request near the driver (for demos).
  void simulateRequest() {
    if (!online || job != null || request != null) return;
    final places = app.places;
    final near = [...places]..sort((a, b) => Pricing.haversineKm(position, a.latLng).compareTo(Pricing.haversineKm(position, b.latLng)));
    final pickup = near[_rnd.nextInt(min(4, near.length))];
    var dropoff = places[_rnd.nextInt(places.length)];
    if (dropoff.name == pickup.name) dropoff = places[(places.indexOf(pickup) + 5) % places.length];
    final vt = app.vehicleTypes.first; // demo driver drives a Keke
    final km = Pricing.roadDistanceKm(pickup.latLng, dropoff.latLng);
    _showRequest(Ride(
      id: -DateTime.now().millisecondsSinceEpoch,
      status: RideStatus.searching,
      pickup: pickup,
      dropoff: dropoff,
      vehicleCode: vt.code,
      vehicleName: vt.name,
      distanceKm: km,
      durationMin: Pricing.tripMinutes(km, vt.avgSpeedKmh),
      fare: Pricing.fare(app.pricing, vt, km),
      paymentMethod: PaymentMethod.values[_rnd.nextInt(3)],
      createdAt: DateTime.now(),
      riderName: DummyData.riderNames[_rnd.nextInt(DummyData.riderNames.length)],
      riderPhone: '+2348031234567',
      isLocal: true,
    ));
  }

  void _showRequest(Ride r) {
    request = r;
    requestSecondsLeft = requestTimeoutSeconds;
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      requestSecondsLeft--;
      if (requestSecondsLeft <= 0) {
        t.cancel();
        reject();
      }
      _notify();
    });
    _notify();
  }

  void _clearRequest() {
    _countdown?.cancel();
    request = null;
  }

  Future<String?> accept() async {
    final r = request;
    if (r == null) return null;
    if (app.useApi && !r.isLocal) {
      try {
        await app.api.post('rides/${r.id}/accept/');
      } catch (e) {
        _clearRequest();
        _notify();
        return '$e';
      }
    }
    _clearRequest();
    job = r..status = RideStatus.accepted;
    jobPhase = JobPhase.toPickup;
    await _driveTo(r.pickup.latLng, seconds: 14);
    return null;
  }

  Future<void> reject() async {
    final r = request;
    _clearRequest();
    _notify();
    if (r != null && app.useApi && !r.isLocal) {
      try {
        await app.api.post('rides/${r.id}/reject/');
      } catch (_) {}
    }
    if (online && !app.useApi) _scheduleFakeRequest();
  }

  /// Draws the route and glides the car along it (simulated driving).
  Future<void> _driveTo(LatLng target, {required int seconds}) async {
    route = await RouteService.route(position, target);
    progress = 0;
    _notify();
    _drive?.cancel();
    const tick = Duration(milliseconds: 100);
    final step = tick.inMilliseconds / (seconds * 1000);
    var sinceSync = 0;
    _drive = Timer.periodic(tick, (t) {
      progress = min(1, progress + step);
      final (p, h) = RouteService.pointAt(route, progress);
      position = p;
      heading = h;
      if (++sinceSync >= 30) {
        sinceSync = 0;
        _syncLocation();
      }
      if (progress >= 1) t.cancel();
      _notify();
    });
  }

  void _syncLocation() {
    if (!app.useApi) return;
    app.api.post('driver/status/', {'online': true, 'lat': position.latitude, 'lng': position.longitude}).catchError((_) => null);
  }

  Future<void> markArrived() async {
    await _pushStatus(RideStatus.arrived);
    jobPhase = JobPhase.atPickup;
    _drive?.cancel();
    position = job!.pickup.latLng;
    route = [];
    _notify();
  }

  Future<void> startTrip() async {
    await _pushStatus(RideStatus.inProgress);
    jobPhase = JobPhase.onTrip;
    await _driveTo(job!.dropoff.latLng, seconds: 20);
  }

  Future<void> completeTrip() async {
    await _pushStatus(RideStatus.completed);
    _drive?.cancel();
    position = job!.dropoff.latLng;
    job!.status = RideStatus.completed;
    if (job!.isLocal || !app.useApi) _localJobs.insert(0, job!);
    justCompleted = job;
    job = null;
    route = [];
    await refreshEarnings();
    if (online && !app.useApi) _scheduleFakeRequest();
    _notify();
  }

  /// The driver rates the rider after a trip. Simulated (local) trips have no server ride to rate.
  Future<void> rateRider(Ride r, int stars) async {
    if (r.isLocal || !app.useApi) return;
    await app.api.post('rides/${r.id}/rate-rider/', {'stars': stars});
  }

  void dismissSummary() {
    justCompleted = null;
    _notify();
  }

  Future<void> _pushStatus(RideStatus s) async {
    final j = job;
    if (j == null || j.isLocal || !app.useApi) return;
    try {
      await app.api.post('rides/${j.id}/status/', {'status': rideStatusToApi(s)});
    } catch (_) {}
  }

  Future<void> refreshEarnings() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localToday = _localJobs.where((r) => !r.createdAt.isBefore(today));
    final localNet = localToday.fold<double>(0, (s, r) => s + netFor(r));

    if (app.useApi) {
      try {
        final e = await app.api.get('driver/earnings/');
        double d(v) => double.tryParse('$v') ?? 0;
        todayNet = d(e['today']['net']) + localNet;
        todayTrips = (e['today']['trips'] as int) + localToday.length;
        weekNet = d(e['week']['net']) + localNet;
        weekTrips = (e['week']['trips'] as int) + localToday.length;
        walletBalance = d(e['wallet_balance']);
        last7 = (e['last_7_days'] as List).map((x) => DayEarning(DateTime.parse(x['date']), d(x['net']), x['trips'])).toList();
        if (last7.isNotEmpty) {
          final l = last7.last;
          last7[last7.length - 1] = DayEarning(l.date, l.net + localNet, l.trips + localToday.length);
        }
        recent = [..._localJobs, ...(e['recent'] as List).map((j) => Ride.fromJson(j))];
        _notify();
        return;
      } catch (_) {}
    }

    // Offline: a plausible past week plus today's demo jobs.
    final rnd = Random(3);
    last7 = List.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      if (i == 6) return DayEarning(day, localNet, localToday.length);
      final trips = 4 + rnd.nextInt(9);
      return DayEarning(day, trips * (900 + rnd.nextInt(700)) * (1 - commission), trips);
    });
    todayNet = localNet;
    todayTrips = localToday.length;
    weekNet = last7.skip(7 - (now.weekday)).fold(0, (s, d) => s + d.net);
    weekTrips = last7.skip(7 - (now.weekday)).fold(0, (s, d) => s + d.trips);
    walletBalance = weekNet;
    recent = [..._localJobs];
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _countdown?.cancel();
    _nextFake?.cancel();
    _drive?.cancel();
    if (online && app.useApi) {
      app.api.post('driver/status/', {'online': false}).catchError((_) => null);
    }
    super.dispose();
  }
}
