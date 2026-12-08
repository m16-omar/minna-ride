import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/common.dart';

class IdleSheet extends StatelessWidget {
  const IdleSheet({super.key, required this.onWhereTo, required this.onPickupTap});

  final VoidCallback onWhereTo;
  final VoidCallback onPickupTap;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final r = context.watch<RideController>();
    final quick = app.places.where((p) => !(r.pickup?.name.contains(p.name) ?? false)).take(8).toList();

    return SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${_greeting()}, ${app.user?.firstName ?? 'there'}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.3)),
          const SizedBox(height: 4),
          const Text('Your City, Your Ride', style: TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          InkWell(
            onTap: onPickupTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  const Icon(Icons.my_location_rounded, color: AppColors.green, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pickup · Current location', style: TextStyle(fontSize: 12, color: AppColors.grey600)),
                        Text(r.pickup?.name ?? 'Finding your location…',
                            style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_rounded, size: 18, color: AppColors.grey400),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onWhereTo,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(color: AppColors.black, borderRadius: BorderRadius.circular(14)),
              child: const Row(
                children: [
                  Icon(Icons.search_rounded, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(child: Text('Where to?', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
                  Icon(Icons.schedule_rounded, color: Colors.white70, size: 20),
                  SizedBox(width: 4),
                  Text('Now', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Popular in Minna', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: quick.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ActionChip(
                avatar: const Icon(Icons.place_rounded, size: 18, color: AppColors.green),
                label: Text(quick[i].name, style: const TextStyle(fontWeight: FontWeight.w700)),
                backgroundColor: AppColors.greenLight,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                onPressed: () => r.setDropoff(quick[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
