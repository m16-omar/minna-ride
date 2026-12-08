import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/driver.dart';
import '../../services/pricing.dart';
import '../../services/route_service.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';
import 'ride_actions.dart';

/// Driver photo, rating, car and plate, with call / chat and the live ETA.
class DriverAssignedSheet extends StatelessWidget {
  const DriverAssignedSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RideController>();
    final d = r.driver!;
    final arrived = r.phase == BookingPhase.arrived;
    final remainingKm = r.route.length > 1 ? RouteService.lengthKm(r.route) * (1 - r.progress) : 0.0;
    final speed = context.read<AppState>().vehicleTypes.where((v) => v.code == d.vehicleCode).firstOrNull?.avgSpeedKmh ?? 30;
    final etaMin = (remainingKm / speed * 60).ceil().clamp(1, 99);

    return SheetCard(
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: arrived ? AppColors.green : AppColors.black,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(arrived ? Icons.where_to_vote_rounded : Icons.navigation_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    arrived ? '${d.firstName} has arrived. Meet at pickup.' : '${d.firstName} is on the way',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5),
                  ),
                ),
                if (!arrived)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(10)),
                    child: Text('$etaMin min', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DriverCard(driver: d),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ActionButton(icon: Icons.call_rounded, label: 'Call', onTap: () => callNumber(context, d.phone)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(icon: Icons.chat_bubble_rounded, label: 'Chat', onTap: () => showChatSheet(context, d)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.share_rounded,
                  label: 'Share',
                  onTap: () => shareTrip(driver: d, pickup: r.pickup, dropoff: r.dropoff!, riderName: context.read<AppState>().user?.name ?? 'I'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.close_rounded,
                  label: 'Cancel',
                  danger: true,
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Cancel ride?'),
                        content: Text('${d.firstName} is already on the way to you.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep ride')),
                          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel ride', style: TextStyle(color: AppColors.red))),
                        ],
                      ),
                    );
                    if (ok == true) r.cancelRide();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.payments_outlined, size: 18, color: AppColors.grey600),
              const SizedBox(width: 6),
              Text('${r.payment.name[0].toUpperCase()}${r.payment.name.substring(1)} · ${naira(r.ride?.fare ?? 0)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${Pricing.roadDistanceKm(r.pickup!.latLng, r.dropoff!.latLng)} km trip', style: const TextStyle(color: AppColors.grey600)),
            ],
          ),
          if (arrived && !r.isFollowingRealDriver) ...[
            const SizedBox(height: 12),
            PrimaryButton(label: "I'm in the car · Start trip", onPressed: r.startTrip),
          ],
        ],
      ),
    );
  }
}

class DriverCard extends StatelessWidget {
  const DriverCard({super.key, required this.driver});
  final Driver driver;

  @override
  Widget build(BuildContext context) {
    final d = driver;
    return Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Avatar(name: d.name, url: d.photoUrl, radius: 30),
            Positioned(
              bottom: -6,
              left: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.star_rounded, size: 13, color: AppColors.amber),
                    Text(d.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${d.carColor} ${d.carModel}', style: const TextStyle(color: AppColors.grey600)),
              Text('${d.totalTrips} trips', style: const TextStyle(color: AppColors.grey400, fontSize: 12.5)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.grey100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.grey200),
          ),
          child: Text(d.plate, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.red : AppColors.black;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: color)),
          ],
        ),
      ),
    );
  }
}
