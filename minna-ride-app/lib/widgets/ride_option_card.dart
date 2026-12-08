import 'package:flutter/material.dart';

import '../config/formatters.dart';
import '../config/theme.dart';
import '../models/vehicle.dart';

IconData vehicleIcon(String code) => switch (code) {
      'keke' => Icons.electric_rickshaw_rounded,
      'mini' => Icons.directions_car_filled_rounded,
      'sedan' => Icons.local_taxi_rounded,
      'suv' => Icons.airport_shuttle_rounded,
      _ => Icons.directions_car_rounded,
    };

class RideOptionCard extends StatelessWidget {
  const RideOptionCard({super.key, required this.option, required this.selected, required this.onTap, this.surge = false});

  final RideOption option;
  final bool selected;
  final VoidCallback onTap;
  final bool surge;

  @override
  Widget build(BuildContext context) {
    final v = option.vehicle;
    final available = option.etaMin != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: selected ? AppColors.greenLight : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? AppColors.green : AppColors.grey200, width: selected ? 2 : 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 48,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.grey100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(vehicleIcon(v.code), size: 30, color: v.isKeke ? AppColors.green : AppColors.black),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(v.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        const Icon(Icons.person_rounded, size: 15, color: AppColors.grey600),
                        Text('${v.seats}', style: const TextStyle(fontSize: 13, color: AppColors.grey600, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      available ? '${option.etaMin} min away · ${v.description}' : 'No drivers nearby',
                      style: TextStyle(fontSize: 12.5, color: available ? AppColors.grey600 : AppColors.red),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(naira(option.fare), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  if (surge)
                    const Row(children: [
                      Icon(Icons.bolt_rounded, size: 14, color: AppColors.amber),
                      Text('Surge', style: TextStyle(fontSize: 11.5, color: AppColors.amber, fontWeight: FontWeight.w700)),
                    ])
                  else
                    Text('${option.tripMin} min trip', style: const TextStyle(fontSize: 11.5, color: AppColors.grey600)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
