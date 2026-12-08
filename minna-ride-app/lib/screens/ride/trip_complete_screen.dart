import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/ride.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_selector.dart';

/// Total fare, payment, tip and driver rating.
class TripCompleteScreen extends StatefulWidget {
  const TripCompleteScreen({super.key});

  @override
  State<TripCompleteScreen> createState() => _TripCompleteScreenState();
}

class _TripCompleteScreenState extends State<TripCompleteScreen> {
  late final RideController _r = context.read<RideController>();
  late PaymentMethod _method = _r.payment;
  int _stars = 5;
  double _tip = 0;
  final _comment = TextEditingController();
  bool _loading = false;
  static const _tips = [0.0, 100.0, 200.0, 500.0];

  Future<void> _submit() async {
    final app = context.read<AppState>();
    final total = (_r.ride?.fare ?? 0) + _tip;
    if (_method == PaymentMethod.wallet && app.walletBalance < total) {
      showSnack(context, 'Not enough in your wallet. Choose another method or top up.');
      return;
    }
    setState(() => _loading = true);
    try {
      await _r.finish(method: _method, tip: _tip, stars: _stars, comment: _comment.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Thanks for riding with Minna Ride! 💚');
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ride = _r.ride;
    final d = _r.driver;
    if (ride == null) return const Scaffold();
    final total = ride.fare + _tip;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(color: AppColors.greenLight, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, color: AppColors.green, size: 48),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text("You've arrived!", textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(ride.dropoff.name, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w600)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    const Text('Total fare', style: TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(naira(total), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: -1)),
                    const SizedBox(height: 12),
                    _line('Trip fare (${ride.distanceKm.toStringAsFixed(1)} km, ${ride.vehicleName})', naira(ride.fare)),
                    if (_tip > 0) _line('Tip for ${d?.firstName ?? 'driver'}', naira(_tip)),
                    if (app.pricing.surgeEnabled) _line('Includes surge', '${app.pricing.surgeMultiplier}x'),
                    const SizedBox(height: 8),
                    RouteSummary(pickup: ride.pickup.name, dropoff: ride.dropoff.name, dense: true),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const SectionTitle('Pay with'),
              PaymentSelector(value: _method, onChanged: (m) => setState(() => _method = m), walletBalance: app.walletBalance),
              if (_method == PaymentMethod.transfer) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(border: Border.all(color: AppColors.grey200), borderRadius: BorderRadius.circular(14)),
                  child: const Text('Transfer to Minna Ride Ltd · Moniepoint MFB · 0123456789 (demo account)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 24),
              if (d != null) ...[
                Center(child: Avatar(name: d.name, url: d.photoUrl, radius: 34)),
                const SizedBox(height: 8),
                Text('How was your ride with ${d.firstName}?', textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ],
              const SizedBox(height: 10),
              RatingStars(value: _stars, onChanged: (v) => setState(() => _stars = v)),
              const SizedBox(height: 14),
              TextField(
                controller: _comment,
                decoration: const InputDecoration(hintText: 'Leave a comment (optional)'),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Add a tip'),
              Row(
                children: _tips.map((t) {
                  final sel = t == _tip;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: () => setState(() => _tip = t),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.green : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: sel ? AppColors.green : AppColors.grey200, width: 1.4),
                          ),
                          child: Text(t == 0 ? 'No tip' : naira(t),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w800, color: sel ? Colors.white : AppColors.black)),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 28),
              PrimaryButton(
                label: _method == PaymentMethod.cash ? 'Paid ${naira(total)} cash · Done' : 'Pay ${naira(total)}',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.grey600))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}
