import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../services/route_service.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';
import 'driver_assigned_sheet.dart';
import 'ride_actions.dart';

/// Trip progress, live fare, Share Trip and the SOS button.
class OnTripSheet extends StatelessWidget {
  const OnTripSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RideController>();
    final d = r.driver!;
    final remainingKm = r.route.length > 1 ? RouteService.lengthKm(r.route) * (1 - r.progress) : 0.0;
    final speed = context.read<AppState>().vehicleTypes.where((v) => v.code == d.vehicleCode).firstOrNull?.avgSpeedKmh ?? 30;
    final etaMin = (remainingKm / speed * 60).ceil().clamp(1, 99);
    final arrival = DateTime.now().add(Duration(minutes: etaMin));
    void share() => shareTrip(driver: d, pickup: r.pickup, dropoff: r.dropoff!, riderName: context.read<AppState>().user?.name ?? 'I');

    return SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Heading to ${r.dropoff!.name}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      'Arrive ~${TimeOfDay.fromDateTime(arrival).format(context)} · ${remainingKm.toStringAsFixed(1)} km left',
                      style: const TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => showSosSheet(context, onShare: share, rideId: r.ride?.isLocal == false ? r.ride!.id : null, driver: d, destination: r.dropoff!.name),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(14)),
                  child: const Row(children: [
                    Icon(Icons.sos_rounded, color: Colors.white, size: 20),
                    SizedBox(width: 4),
                    Text('SOS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: r.progress,
              minHeight: 8,
              color: AppColors.green,
              backgroundColor: AppColors.greenLight,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: Text(r.pickup!.name, style: const TextStyle(fontSize: 12, color: AppColors.grey600), overflow: TextOverflow.ellipsis)),
              Text('${(r.progress * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              Expanded(
                child: Text(r.dropoff!.name, textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, color: AppColors.grey600), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.black, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                const Icon(Icons.receipt_long_rounded, color: AppColors.green),
                const SizedBox(width: 10),
                const Text('Fare so far', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: r.liveFare),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, _) => Text(naira(v), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          DriverCard(driver: d),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: share, icon: const Icon(Icons.share_location_rounded), label: const Text('Share Trip')),
        ],
      ),
    );
  }
}
