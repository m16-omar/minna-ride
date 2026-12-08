import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dummy_data.dart';
import '../models/place.dart';
import '../models/ride.dart';
import '../models/user.dart';
import '../models/vehicle.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';

/// Session, config, wallet and trip history shared by every screen.
///
/// When the API is reachable (and the user has an API token) data comes from
/// Django; otherwise the app runs on local demo data saved on the phone.
class AppState extends ChangeNotifier {
  AppState() : api = ApiClient() {
    auth = AuthService(api);
  }

  final ApiClient api;
  late final AuthService auth;
  late SharedPreferences _prefs;

  bool backendOnline = false;
  PricingConfig pricing = const PricingConfig();
  List<VehicleType> vehicleTypes = DummyData.vehicleTypes;
  List<Place> places = DummyData.places;

  bool seenOnboarding = false;
  AppUser? user;
  String? token;
  bool driverMode = false;

  double walletBalance = 0;
  List<WalletTxn> transactions = [];
  List<Ride> history = [];

  /// Live data only when the server is up and we hold a token for it.
  bool get useApi => backendOnline && token != null;
  bool get isLoggedIn => user != null;

  Future<void> bootstrap() async {
    _prefs = await SharedPreferences.getInstance();
    await auth.init();
    seenOnboarding = _prefs.getBool('seen_onboarding') ?? false;
    driverMode = _prefs.getBool('driver_mode') ?? false;
    token = _prefs.getString('token');
    api.token = token;
    final u = _prefs.getString('user');
    if (u != null) user = AppUser.fromJson(jsonDecode(u));

    backendOnline = await api.ping();
    if (backendOnline) {
      try {
        final cfg = await api.get('config/');
        pricing = PricingConfig.fromJson(cfg['pricing']);
        vehicleTypes = (cfg['vehicle_types'] as List).map((j) => VehicleType.fromJson(j)).toList();
        final p = (cfg['places'] as List).map((j) => Place.fromJson(j)).toList();
        if (p.isNotEmpty) places = p;
      } catch (_) {
        backendOnline = false;
      }
    }
    if (isLoggedIn) await refreshAll();
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    seenOnboarding = true;
    await _prefs.setBool('seen_onboarding', true);
    notifyListeners();
  }

  Future<void> signIn(LoginResult r) async {
    user = r.user;
    token = r.token;
    api.token = token;
    if (token != null) {
      await _prefs.setString('token', token!);
    } else {
      await _prefs.remove('token');
    }
    await _saveUser();
    await refreshAll();
    notifyListeners();
  }

  Future<void> updateProfile({required String name, required String email}) async {
    user = user!.copyWith(name: name, email: email);
    if (useApi) {
      final first = name.trim().split(' ').first;
      final last = name.trim().split(' ').skip(1).join(' ');
      try {
        final res = await api.patch('me/', {'first_name': first, 'last_name': last, 'email': email});
        user = AppUser.fromJson(res);
      } catch (_) {/* keep the local copy */}
    }
    await _saveUser();
    notifyListeners();
  }

  Future<void> signOut() async {
    await auth.signOut();
    user = null;
    token = null;
    api.token = null;
    driverMode = false;
    await _prefs.remove('token');
    await _prefs.remove('user');
    await _prefs.setBool('driver_mode', false);
    notifyListeners();
  }

  Future<void> setDriverMode(bool on) async {
    driverMode = on;
    await _prefs.setBool('driver_mode', on);
    notifyListeners();
  }

  Future<void> refreshAll() async {
    await Future.wait([refreshWallet(), refreshHistory()]);
  }

  // --- Wallet ------------------------------------------------------------------

  Future<void> refreshWallet() async {
    if (useApi) {
      try {
        final w = await api.get('wallet/');
        walletBalance = double.tryParse('${w['balance']}') ?? 0;
        transactions = (w['transactions'] as List).map((j) => WalletTxn.fromJson(j)).toList();
        notifyListeners();
        return;
      } catch (_) {}
    }
    _loadOfflineWallet();
    notifyListeners();
  }

  Future<void> topUp(double amount, String method) async {
    if (useApi) {
      final w = await api.post('wallet/topup/', {'amount': amount, 'method': method});
      walletBalance = double.tryParse('${w['balance']}') ?? walletBalance;
      transactions = (w['transactions'] as List).map((j) => WalletTxn.fromJson(j)).toList();
    } else {
      await Future.delayed(const Duration(milliseconds: 900));
      _offlineTxn(amount, 'topup', 'Wallet top up (${method == 'card' ? 'Card' : 'Bank transfer'})');
    }
    notifyListeners();
  }

  void _loadOfflineWallet() {
    final raw = _prefs.getString('offline_wallet');
    if (raw == null) {
      // First run: start the demo with some money and one top-up.
      walletBalance = 10000;
      transactions = [
        WalletTxn(
          amount: 10000,
          kind: 'topup',
          description: 'Welcome bonus (demo)',
          createdAt: DateTime.now().subtract(const Duration(days: 3)),
        ),
      ];
      _saveOfflineWallet();
      return;
    }
    final j = jsonDecode(raw);
    walletBalance = (j['balance'] as num).toDouble();
    transactions = (j['transactions'] as List).map((t) => WalletTxn.fromJson(t)).toList();
  }

  void _offlineTxn(double signedAmount, String kind, String description) {
    walletBalance += signedAmount;
    transactions.insert(0, WalletTxn(amount: signedAmount, kind: kind, description: description, createdAt: DateTime.now()));
    _saveOfflineWallet();
  }

  void _saveOfflineWallet() => _prefs.setString(
        'offline_wallet',
        jsonEncode({'balance': walletBalance, 'transactions': transactions.map((t) => t.toJson()).toList()}),
      );

  // --- Trip history --------------------------------------------------------------

  Future<void> refreshHistory() async {
    if (useApi) {
      try {
        final list = await api.get('rides/') as List;
        history = list.map((j) => Ride.fromJson(j)).where((r) => r.status == RideStatus.completed || r.status == RideStatus.cancelled).toList();
        notifyListeners();
        return;
      } catch (_) {}
    }
    final raw = _prefs.getString('offline_history');
    history = raw == null
        ? DummyData.history(pricing)
        : (jsonDecode(raw) as List).map((j) => Ride.fromJson(j)).toList();
    notifyListeners();
  }

  /// Records a finished ride that ran in offline demo mode, and pays for it
  /// from the wallet when that was the method chosen.
  void recordOfflineRide(Ride ride) {
    history.insert(0, ride);
    _prefs.setString('offline_history', jsonEncode(history.map((r) => r.toJson()).toList()));
    if (ride.paymentMethod == PaymentMethod.wallet) {
      _offlineTxn(-ride.total, 'ride', 'Ride to ${ride.dropoff.name}');
    }
    notifyListeners();
  }

  Future<void> _saveUser() async {
    if (user != null) await _prefs.setString('user', jsonEncode(user!.toJson()));
  }
}
