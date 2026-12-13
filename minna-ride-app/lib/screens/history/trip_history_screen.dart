import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/ride.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_selector.dart';
import '../../widgets/ride_option_card.dart';
import '../support/report_problem_screen.dart';

class TripHistoryScreen extends StatelessWidget {
  const TripHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rides = app.history;
    final spent = rides.where((r) => r.status == RideStatus.completed).fold<double>(0, (s, r) => s + r.total);

    return Scaffold(
      appBar: AppBar(title: const Text('Trip History')),
      body: RefreshIndicator(
        color: AppColors.green,
        onRefresh: app.refreshHistory,
        child: rides.isEmpty
            ? ListView(children: const [
                SizedBox(height: 160),
                Icon(Icons.route_rounded, size: 64, color: AppColors.grey200),
                SizedBox(height: 12),
                Center(child: Text('No trips yet. Your rides will show up here.', style: TextStyle(color: AppColors.grey600))),
              ])
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  Row(
                    children: [
                      _stat('Trips', '${rides.length}'),
                      const SizedBox(width: 10),
                      _stat('Spent', naira(spent)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (final r in rides) _TripTile(ride: r),
                ],
              ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      );
}

class _TripTile extends StatelessWidget {
  const _TripTile({required this.ride});
  final Ride ride;

  @override
  Widget build(BuildContext context) {
    final cancelled = ride.status == RideStatus.cancelled;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: AppColors.grey200)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showTripHelp(context, ride),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
        children: [
          Row(
            children: [
              Icon(vehicleIcon(ride.vehicleCode), color: AppColors.green),
              const SizedBox(width: 8),
              Text(ride.vehicleName, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('· ${shortDate(ride.createdAt)}', style: const TextStyle(color: AppColors.grey600, fontSize: 13)),
              const Spacer(),
              Text(
                cancelled ? 'Cancelled' : naira(ride.total),
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: cancelled ? AppColors.red : AppColors.black),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RouteSummary(pickup: ride.pickup.name, dropoff: ride.dropoff.name, dense: true),
          const Divider(height: 20),
          Row(
            children: [
              Icon(paymentIcon(ride.paymentMethod), size: 16, color: AppColors.grey600),
              const SizedBox(width: 4),
              Text(ride.paymentMethod.label, style: const TextStyle(color: AppColors.grey600, fontSize: 13)),
              const SizedBox(width: 12),
              Text('${ride.distanceKm.toStringAsFixed(1)} km', style: const TextStyle(color: AppColors.grey600, fontSize: 13)),
              const Spacer(),
              if (ride.driver != null) ...[
                Avatar(name: ride.driver!.name, url: ride.driver!.photoUrl, radius: 11),
                const SizedBox(width: 6),
                Text(ride.driver!.firstName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ],
              if (ride.rating != null) ...[
                const SizedBox(width: 8),
                const Icon(Icons.star_rounded, size: 16, color: AppColors.amber),
                Text('${ride.rating}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> _showTripHelp(BuildContext context, Ride ride) => showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${ride.pickup.name} → ${ride.dropoff.name}',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text('${shortDate(ride.createdAt)} · ${ride.vehicleName} · ${naira(ride.total)}',
                          style: const TextStyle(color: AppColors.grey600)),
                    ],
                  ),
                ),
                for (final (icon, label, category) in const [
                  (Icons.flag_rounded, 'Report a problem with this trip', 'ride'),
                  (Icons.payments_rounded, 'Question about the fare', 'payment'),
                  (Icons.backpack_rounded, 'I left something in the car', 'lost_item'),
                ])
                  ListTile(
                    leading: Icon(icon, color: AppColors.black),
                    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(context, Routes.report, arguments: ReportArgs(ride: ride, category: category));
                    },
                  ),
              ],
            ),
          ),
        ),
      );
}
