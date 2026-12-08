import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../models/place.dart';
import '../../services/location_service.dart';
import '../../services/pricing.dart';
import '../../state/app_state.dart';

/// Search Minna places for the pickup or the destination. Pops the Place.
class DestinationSearchScreen extends StatefulWidget {
  const DestinationSearchScreen({super.key, this.pickup, this.dropoff, this.editingPickup = false});

  final Place? pickup;
  final Place? dropoff;
  final bool editingPickup;

  @override
  State<DestinationSearchScreen> createState() => _DestinationSearchScreenState();
}

class _DestinationSearchScreenState extends State<DestinationSearchScreen> {
  late final _pickupCtl = TextEditingController(text: widget.editingPickup ? '' : widget.pickup?.name ?? '');
  late final _dropCtl = TextEditingController(text: widget.editingPickup ? '' : '');
  late bool _editingPickup = widget.editingPickup;
  String _query = '';

  @override
  void dispose() {
    _pickupCtl.dispose();
    _dropCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final places = context.read<AppState>().places;
    final q = _query.toLowerCase().trim();
    final origin = widget.pickup?.latLng;
    final results = places.where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.area.toLowerCase().contains(q)).toList();
    if (origin != null) {
      results.sort((a, b) => Pricing.haversineKm(origin, a.latLng).compareTo(Pricing.haversineKm(origin, b.latLng)));
    }

    return Scaffold(
      appBar: AppBar(title: Text(_editingPickup ? 'Set pickup' : 'Where to?')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                const Column(children: [
                  Icon(Icons.circle, size: 12, color: AppColors.green),
                  SizedBox(height: 4),
                  SizedBox(height: 34, child: VerticalDivider(width: 2, thickness: 1.5, color: AppColors.grey200)),
                  SizedBox(height: 4),
                  Icon(Icons.square_rounded, size: 12, color: AppColors.black),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      TextField(
                        controller: _pickupCtl,
                        autofocus: _editingPickup,
                        onTap: () => setState(() => _editingPickup = true),
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: widget.pickup?.name ?? 'Pickup location',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _dropCtl,
                        autofocus: !_editingPickup,
                        onTap: () => setState(() => _editingPickup = false),
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: widget.dropoff?.name ?? 'Search destination, e.g. Bosso',
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_editingPickup)
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppColors.greenLight, child: Icon(Icons.my_location_rounded, color: AppColors.green)),
              title: const Text('Use current location', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () async {
                final p = await LocationService.currentPickup();
                if (context.mounted) Navigator.pop(context, p);
              },
            ),
          const Divider(),
          Expanded(
            child: results.isEmpty
                ? const Center(child: Text('No matching places in Minna yet', style: TextStyle(color: AppColors.grey600)))
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const Divider(indent: 72),
                    itemBuilder: (_, i) {
                      final p = results[i];
                      final km = origin == null ? null : Pricing.roadDistanceKm(origin, p.latLng);
                      return ListTile(
                        leading: const CircleAvatar(backgroundColor: AppColors.grey100, child: Icon(Icons.place_rounded, color: AppColors.black)),
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(p.area.isEmpty ? 'Minna, Niger State' : '${p.area}, Minna'),
                        trailing: km == null ? null : Text('${km.toStringAsFixed(1)} km', style: const TextStyle(color: AppColors.grey600)),
                        onTap: () => Navigator.pop(context, p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
