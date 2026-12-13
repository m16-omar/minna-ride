import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/ride.dart';
import '../../services/route_service.dart';
import '../../state/app_state.dart';
import '../../state/driver_controller.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/common.dart';
import '../../widgets/map_assets.dart';
import '../ride/ride_actions.dart';

class DriverHomeScreen extends StatelessWidget {
  const DriverHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => DriverController(ctx.read<AppState>())..init(),
      child: const _DriverView(),
    );
  }
}

class _DriverView extends StatefulWidget {
  const _DriverView();

  @override
  State<_DriverView> createState() => _DriverViewState();
}

class _DriverViewState extends State<_DriverView> {
  final _scaffold = GlobalKey<ScaffoldState>();
  GoogleMapController? _map;
  late final DriverController _d = context.read<DriverController>();
  int _lastRouteLen = -1;
  Ride? _shownSummary;

  @override
  void initState() {
    super.initState();
    _d.addListener(_onChange);
  }

  @override
  void dispose() {
    _d.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (_d.route.length != _lastRouteLen) {
      _lastRouteLen = _d.route.length;
      if (_d.route.length > 1) {
        _map?.animateCamera(CameraUpdate.newLatLngBounds(RouteService.bounds(_d.route), 80));
      } else {
        _map?.animateCamera(CameraUpdate.newLatLngZoom(_d.position, 15));
      }
    }
    final done = _d.justCompleted;
    if (done != null && done != _shownSummary) {
      _shownSummary = done;
      _showSummary(done);
    }
  }

  Future<void> _showSummary(Ride r) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TripDoneSheet(ride: r, driver: _d),
    );
    _d.dismissSummary();
  }

  Future<void> _navigate(LatLng to) async {
    final nav = Uri.parse('google.navigation:q=${to.latitude},${to.longitude}&mode=d');
    if (!await launchUrl(nav)) {
      await launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${to.latitude},${to.longitude}'),
          mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DriverController>();
    final app = context.watch<AppState>();
    final job = d.job;

    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('me'),
        position: d.position,
        icon: MapAssets.keke,
        rotation: d.heading,
        flat: true,
        anchor: const Offset(0.5, 0.5),
      ),
      if (job != null && d.jobPhase != JobPhase.onTrip)
        Marker(markerId: const MarkerId('pickup'), position: job.pickup.latLng, icon: MapAssets.pickup, anchor: const Offset(0.5, 0.5)),
      if (job != null && d.jobPhase == JobPhase.onTrip)
        Marker(markerId: const MarkerId('dropoff'), position: job.dropoff.latLng, icon: MapAssets.dropoff, anchor: const Offset(0.5, 0.5)),
      if (d.request != null) ...[
        Marker(markerId: const MarkerId('req_pickup'), position: d.request!.pickup.latLng, icon: MapAssets.pickup, anchor: const Offset(0.5, 0.5)),
      ],
    };
    final polylines = <Polyline>{
      if (d.route.length > 1)
        Polyline(
          polylineId: const PolylineId('route'),
          points: RouteService.remaining(d.route, d.progress),
          color: d.jobPhase == JobPhase.onTrip ? AppColors.black : AppColors.green,
          width: 6,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
    };

    return Scaffold(
      key: _scaffold,
      drawer: const AppDrawer(driver: true),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: d.position, zoom: 15),
            style: MapAssets.style,
            onMapCreated: (c) => _map = c,
            markers: markers,
            polylines: polylines,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            padding: const EdgeInsets.only(top: 100, bottom: 280),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  MapFab(icon: Icons.menu_rounded, onTap: () => _scaffold.currentState?.openDrawer()),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(context, Routes.earnings),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.black,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
                      ),
                      child: Row(children: [
                        const Text('Today ', style: TextStyle(color: Colors.white60, fontWeight: FontWeight.w600)),
                        Text(naira(d.todayNet), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                      ]),
                    ),
                  ),
                  const Spacer(),
                  MapFab(icon: Icons.bar_chart_rounded, onTap: () => Navigator.pushNamed(context, Routes.earnings)),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, anim) => SlideTransition(
                position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                child: child,
              ),
              child: job != null
                  ? _JobSheet(key: const ValueKey('job'), onNavigate: _navigate)
                  : d.request != null
                      ? _RequestSheet(key: ValueKey('req${d.request!.id}'))
                      : _StatusSheet(key: ValueKey('status${d.online}'), demo: !app.useApi),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({super.key, required this.demo});
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DriverController>();
    return SheetCard(
      child: Column(
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(d.online ? "You're online" : "You're offline", style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  Text(d.online ? 'Looking for ride requests nearby…' : 'Go online to start receiving rides',
                      style: const TextStyle(color: AppColors.grey600)),
                ],
              ),
              const Spacer(),
              if (d.busy)
                const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.green))
              else
                Transform.scale(
                  scale: 1.2,
                  child: Switch(
                    value: d.online,
                    activeTrackColor: AppColors.green,
                    onChanged: d.setOnline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (d.online) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const LinearProgressIndicator(minHeight: 4, color: AppColors.green, backgroundColor: AppColors.greenLight),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: d.simulateRequest,
              icon: const Icon(Icons.science_outlined),
              label: const Text('Simulate a ride request (demo)'),
            ),
          ] else
            PrimaryButton(label: 'Go Online', icon: Icons.power_settings_new_rounded, onPressed: () => d.setOnline(true)),
          const SizedBox(height: 14),
          Row(
            children: [
              _mini('Trips today', '${d.todayTrips}'),
              _mini('This week', naira(d.weekNet)),
              _mini('Rating', '4.9 ★'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text(label, style: const TextStyle(color: AppColors.grey600, fontSize: 12)),
          ],
        ),
      );
}

class _RequestSheet extends StatelessWidget {
  const _RequestSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DriverController>();
    final r = d.request!;
    final pickupKm = RouteService.lengthKm([d.position, r.pickup.latLng]) * 1.3;
    return SheetCard(
      child: Column(
        children: [
          Row(
            children: [
              const Text('New ride request', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const Spacer(),
              SizedBox(
                width: 46,
                height: 46,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: d.requestSecondsLeft / DriverController.requestTimeoutSeconds,
                      color: AppColors.green,
                      backgroundColor: AppColors.greenLight,
                      strokeWidth: 4,
                    ),
                    Text('${d.requestSecondsLeft}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Avatar(name: r.riderName.isEmpty ? 'Rider' : r.riderName, radius: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.riderName.isEmpty ? 'Rider' : r.riderName, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${pickupKm.toStringAsFixed(1)} km away · ${r.paymentMethod.label}', style: const TextStyle(color: AppColors.grey600)),
                ]),
              ),
              Text(naira(r.fare), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 8),
          RouteSummary(pickup: r.pickup.name, dropoff: r.dropoff.name),
          Text('${r.distanceKm.toStringAsFixed(1)} km · about ${r.durationMin} min trip', style: const TextStyle(color: AppColors.grey600)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: d.reject, child: const Text('Reject'))),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Accept',
                  onPressed: () async {
                    final err = await d.accept();
                    if (err != null && context.mounted) showSnack(context, err);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _JobSheet extends StatelessWidget {
  const _JobSheet({super.key, required this.onNavigate});
  final Future<void> Function(LatLng) onNavigate;

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DriverController>();
    final job = d.job!;
    final (title, target, action, onAction) = switch (d.jobPhase) {
      JobPhase.toPickup => ('Pick up ${job.riderName.isEmpty ? 'rider' : job.riderName.split(' ').first}', job.pickup, "I've arrived", d.markArrived),
      JobPhase.atPickup => ('Waiting at pickup', job.pickup, 'Start Trip', d.startTrip),
      JobPhase.onTrip => ('Drop off at ${job.dropoff.name}', job.dropoff, 'Complete Trip', d.completeTrip),
    };
    final remaining = d.route.length > 1 ? RouteService.lengthKm(d.route) * (1 - d.progress) : 0.0;

    return SheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  Text(
                    d.jobPhase == JobPhase.atPickup ? target.name : '${target.name} · ${remaining.toStringAsFixed(1)} km',
                    style: const TextStyle(color: AppColors.grey600),
                  ),
                ]),
              ),
              if (d.jobPhase != JobPhase.atPickup)
                MapFab(
                  icon: Icons.navigation_rounded,
                  color: AppColors.green,
                  iconColor: Colors.white,
                  onTap: () => onNavigate(target.latLng),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Avatar(name: job.riderName.isEmpty ? 'Rider' : job.riderName, radius: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(job.riderName.isEmpty ? 'Rider' : job.riderName, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              IconButton.filledTonal(
                onPressed: job.riderPhone.isEmpty ? null : () => callNumber(context, job.riderPhone),
                icon: const Icon(Icons.call_rounded),
              ),
              const SizedBox(width: 6),
              Text(naira(job.fare), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            ],
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: action,
            color: d.jobPhase == JobPhase.onTrip ? AppColors.black : null,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }
}

/// Earnings for the finished trip, plus a quick rating of the rider.
class _TripDoneSheet extends StatefulWidget {
  const _TripDoneSheet({required this.ride, required this.driver});
  final Ride ride;
  final DriverController driver;

  @override
  State<_TripDoneSheet> createState() => _TripDoneSheetState();
}

class _TripDoneSheetState extends State<_TripDoneSheet> {
  int _stars = 0;
  bool _sending = false;

  Future<void> _done() async {
    if (_stars > 0) {
      setState(() => _sending = true);
      try {
        await widget.driver.rateRider(widget.ride, _stars);
      } catch (_) {/* rating is optional; never block the next ride */}
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.ride;
    final d = widget.driver;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 56),
            const SizedBox(height: 8),
            const Text('Trip completed', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('${r.pickup.name} → ${r.dropoff.name}', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey600)),
            const SizedBox(height: 16),
            Text(naira(d.netFor(r)), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
            Text('You earned · fare ${naira(r.fare)} − ${d.app.pricing.commissionPercent.round()}% commission',
                style: const TextStyle(color: AppColors.grey600, fontSize: 13)),
            const SizedBox(height: 6),
            Text('Collect: ${r.paymentMethod.label}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Divider(height: 32),
            Text('How was ${r.riderName.isEmpty ? 'your rider' : r.riderName.split(' ').first}?',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            RatingStars(value: _stars, size: 36, onChanged: (v) => setState(() => _stars = v)),
            const SizedBox(height: 20),
            PrimaryButton(label: _stars > 0 ? 'Submit & find next ride' : 'Find next ride', loading: _sending, onPressed: _done),
          ],
        ),
      ),
    );
  }
}
