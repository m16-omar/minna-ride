import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_selector.dart';
import '../../widgets/ride_option_card.dart';

/// Ride options, fare estimate, payment method and "Request Ride".
class ChooseRideSheet extends StatelessWidget {
  const ChooseRideSheet({super.key, required this.maxHeight, required this.onPickupTap, required this.onDropoffTap});

  final double maxHeight;
  final VoidCallback onPickupTap;
  final VoidCallback onDropoffTap;

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RideController>();
    final app = context.watch<AppState>();
    final sel = r.selected;
    final surge = app.pricing.surgeEnabled;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SheetCard(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RouteSummary(
                pickup: r.pickup?.name ?? '',
                dropoff: r.dropoff?.name ?? '',
                onPickupTap: onPickupTap,
                onDropoffTap: onDropoffTap,
                dense: true,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Choose a ride', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  if (!r.loadingOptions)
                    Text('${r.distanceKm.toStringAsFixed(1)} km',
                        style: const TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w700)),
                ],
              ),
              if (surge)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.bolt_rounded, color: AppColors.amber, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('High demand: fares are ${app.pricing.surgeMultiplier}x right now',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  ]),
                ),
              const SizedBox(height: 10),
              Flexible(
                child: r.loadingOptions
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator(color: AppColors.green)),
                      )
                    : ListView(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        children: [
                          for (final o in r.options)
                            RideOptionCard(
                              option: o,
                              selected: o.vehicle.code == r.selectedCode,
                              surge: surge,
                              onTap: () => r.select(o.vehicle.code),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 6),
              PaymentSelector(value: r.payment, onChanged: r.setPayment, walletBalance: app.walletBalance),
              if (r.error != null) ...[
                const SizedBox(height: 10),
                Text(r.error!, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 12),
              PrimaryButton(
                label: sel == null ? 'Request Ride' : 'Request ${sel.vehicle.name} · ${naira(sel.fare)}',
                onPressed: sel == null || r.loadingOptions || sel.etaMin == null ? null : r.requestRide,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
