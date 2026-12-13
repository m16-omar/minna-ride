import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../state/app_state.dart';
import '../../state/driver_controller.dart';
import '../../widgets/common.dart';

class DriverEarningsScreen extends StatelessWidget {
  const DriverEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Reuse the live driver session when opened from driver mode.
    DriverController? existing;
    try {
      existing = context.read<DriverController>();
    } catch (_) {}
    if (existing != null) {
      return ChangeNotifierProvider.value(value: existing, child: const _EarningsView());
    }
    return ChangeNotifierProvider(
      create: (ctx) => DriverController(ctx.read<AppState>())..refreshEarnings(),
      child: const _EarningsView(),
    );
  }
}

class _EarningsView extends StatelessWidget {
  const _EarningsView();

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DriverController>();
    final maxNet = d.last7.isEmpty ? 1.0 : max(1.0, d.last7.map((e) => e.net).reduce(max));

    return Scaffold(
      appBar: AppBar(title: const Text('Earnings')),
      body: RefreshIndicator(
        color: AppColors.green,
        onRefresh: d.refreshEarnings,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: AppColors.black, borderRadius: BorderRadius.circular(24)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('This week', style: TextStyle(color: Colors.white60, fontWeight: FontWeight.w600)),
                  Text(naira(d.weekNet), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900)),
                  Text('${d.weekTrips} trips · after ${d.app.pricing.commissionPercent.round()}% commission',
                      style: const TextStyle(color: Colors.white60)),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 130,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: d.last7.map((day) {
                        final isToday = day == d.last7.last;
                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: day.net / maxNet),
                                duration: const Duration(milliseconds: 700),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, _) => Container(
                                  height: max(4, 100 * v),
                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: isToday ? AppColors.green : Colors.white24,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(dayLabel(day.date), style: TextStyle(color: isToday ? Colors.white : Colors.white60, fontSize: 12)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _card('Today', naira(d.todayNet), '${d.todayTrips} trips'),
                const SizedBox(width: 10),
                d.walletBalance < 0
                    ? _card('You owe', naira(-d.walletBalance), 'Commission on cash trips')
                    : _card('Wallet', naira(d.walletBalance), 'Cash out anytime'),
              ],
            ),
            const SizedBox(height: 24),
            const SectionTitle('Recent trips'),
            if (d.recent.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Complete a trip to see it here', style: TextStyle(color: AppColors.grey600))),
              ),
            for (final r in d.recent)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(backgroundColor: AppColors.greenLight, child: Icon(Icons.route_rounded, color: AppColors.green)),
                title: Text('${r.pickup.name} → ${r.dropoff.name}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${shortDate(r.createdAt)} · ${r.distanceKm.toStringAsFixed(1)} km'),
                trailing: Text('+${naira(d.netFor(r))}', style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w900)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(String label, String value, String sub) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w600)),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              Text(sub, style: const TextStyle(color: AppColors.grey600, fontSize: 12)),
            ],
          ),
        ),
      );
}
