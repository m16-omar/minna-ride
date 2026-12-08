import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_selector.dart';
import '../../widgets/ride_option_card.dart';

class FindingDriverSheet extends StatefulWidget {
  const FindingDriverSheet({super.key});

  @override
  State<FindingDriverSheet> createState() => _FindingDriverSheetState();
}

class _FindingDriverSheetState extends State<FindingDriverSheet> {
  static const _messages = [
    'Finding drivers near you…',
    'Contacting the closest driver…',
    'Almost there…',
  ];
  int _msg = 0;
  late final Timer _t = Timer.periodic(const Duration(seconds: 2), (_) => setState(() => _msg = (_msg + 1) % _messages.length));

  @override
  void initState() {
    super.initState();
    _t; // start rotating messages
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  Future<void> _confirmCancel(RideController r) async {
    final yes = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Cancel this request?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text("We're still looking for a driver. You won't be charged.", textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.grey600)),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Keep searching', onPressed: () => Navigator.pop(ctx, false)),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, cancel')),
          ],
        ),
      ),
    );
    if (yes == true) r.cancelRide();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RideController>();
    final opt = r.selected;
    return SheetCard(
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(_messages[_msg], key: ValueKey(_msg), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(minHeight: 5, color: AppColors.green, backgroundColor: AppColors.greenLight),
          ),
          const SizedBox(height: 18),
          if (opt != null)
            Row(
              children: [
                Container(
                  width: 52,
                  height: 46,
                  decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(12)),
                  child: Icon(vehicleIcon(opt.vehicle.code), size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(opt.vehicle.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text('To ${r.dropoff?.name ?? ''}', style: const TextStyle(color: AppColors.grey600), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(naira(opt.fare), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                    Row(children: [
                      Icon(paymentIcon(r.payment), size: 14, color: AppColors.grey600),
                      const SizedBox(width: 4),
                      Text(r.payment.name[0].toUpperCase() + r.payment.name.substring(1),
                          style: const TextStyle(color: AppColors.grey600, fontSize: 12.5)),
                    ]),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => _confirmCancel(r),
            icon: const Icon(Icons.close_rounded),
            label: const Text('Cancel request'),
          ),
        ],
      ),
    );
  }
}
