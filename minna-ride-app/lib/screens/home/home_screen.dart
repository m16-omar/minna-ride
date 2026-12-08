import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../models/place.dart';
import '../../services/location_service.dart';
import '../../services/route_service.dart';
import '../../state/app_state.dart';
import '../../state/ride_controller.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/common.dart';
import '../../widgets/map_assets.dart';
import '../ride/driver_assigned_sheet.dart';
import '../ride/finding_driver_sheet.dart';
import '../ride/on_trip_sheet.dart';
import '../ride/trip_complete_screen.dart';
import 'choose_ride_sheet.dart';
import 'destination_search_screen.dart';
import 'idle_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => RideController(ctx.read<AppState>())..init(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  final _scaffold = GlobalKey<ScaffoldState>();
  GoogleMapController? _map;
  BookingPhase? _lastPhase;
  int _lastRouteLen = -1;
  bool _myLocation = false;
  late final RideController _ride = context.read<RideController>();

  @override
  void initState() {
    super.initState();
    _ride.addListener(_onRideChanged);
    LocationService.hasPermission().then((v) => mounted ? setState(() => _myLocation = v) : null);
  }

  @override
  void dispose() {
    _ride.removeListener(_onRideChanged);
    super.dispose();
  }

  /// Keeps the camera framed on what matters for the current step.
  void _onRideChanged() {
    final r = _ride;
    final routeLen = r.phase == BookingPhase.choosing ? r.previewRoute.length : r.route.length;
    if (r.phase == _lastPhase && routeLen == _lastRouteLen) return;
    final firstTime = _lastPhase == null;
    _lastPhase = r.phase;
    _lastRouteLen = routeLen;

    if (r.phase == BookingPhase.completed) {
      Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ChangeNotifierProvider.value(value: r, child: const TripCompleteScreen()),
      ));
      return;
    }
    if (firstTime && r.pickup != null) {
      _map?.animateCamera(CameraUpdate.newLatLngZoom(r.pickup!.latLng, 14.5));
    }
    _frame();
  }

  void _frame() {
    final r = _ride;
    final pts = <LatLng>[];
    switch (r.phase) {
      case BookingPhase.idle:
        if (r.pickup != null) {
          _map?.animateCamera(CameraUpdate.newLatLngZoom(r.pickup!.latLng, 14.5));
        }
        return;
      case BookingPhase.choosing:
      case BookingPhase.searching:
        pts.addAll(r.previewRoute.isNotEmpty ? r.previewRoute : [r.pickup!.latLng, if (r.dropoff != null) r.dropoff!.latLng]);
      case BookingPhase.enRoute:
      case BookingPhase.onTrip:
        pts.addAll(r.route);
      case BookingPhase.arrived:
        _map?.animateCamera(CameraUpdate.newLatLngZoom(r.pickup!.latLng, 16.5));
        return;
      case BookingPhase.completed:
        return;
    }
    if (pts.length < 2) return;
    if (r.phase == BookingPhase.searching) {
      _map?.animateCamera(CameraUpdate.newLatLngZoom(r.pickup!.latLng, 15.5));
      return;
    }
    Future.delayed(const Duration(milliseconds: 250), () {
      _map?.animateCamera(CameraUpdate.newLatLngBounds(RouteService.bounds(pts), 70));
    });
  }

  double _sheetPadding(BookingPhase p, double screenH) => switch (p) {
        BookingPhase.idle => 330,
        BookingPhase.choosing => min(screenH * 0.62, 560),
        BookingPhase.searching => 300,
        BookingPhase.enRoute || BookingPhase.arrived => 330,
        BookingPhase.onTrip => 330,
        BookingPhase.completed => 200,
      };

  Set<Marker> _markers(RideController r) {
    final m = <Marker>{};
    final showNearby = r.phase == BookingPhase.idle || r.phase == BookingPhase.choosing || r.phase == BookingPhase.searching;
    if (showNearby) {
      for (final d in r.nearbyDrivers) {
        m.add(Marker(
          markerId: MarkerId('near_${d.id}'),
          position: d.latLng,
          icon: MapAssets.vehicle(d.vehicleCode),
          rotation: (d.id * 47) % 360,
          flat: true,
          anchor: const Offset(0.5, 0.5),
        ));
      }
    }
    if (r.pickup != null && r.phase != BookingPhase.onTrip) {
      m.add(Marker(
        markerId: const MarkerId('pickup'),
        position: r.pickup!.latLng,
        icon: MapAssets.pickup,
        anchor: const Offset(0.5, 0.5),
        infoWindow: InfoWindow(title: 'Pickup', snippet: r.pickup!.name),
      ));
    }
    if (r.dropoff != null && r.phase != BookingPhase.idle && r.phase != BookingPhase.enRoute && r.phase != BookingPhase.arrived) {
      m.add(Marker(
        markerId: const MarkerId('dropoff'),
        position: r.dropoff!.latLng,
        icon: MapAssets.dropoff,
        anchor: const Offset(0.5, 0.5),
        infoWindow: InfoWindow(title: 'Drop-off', snippet: r.dropoff!.name),
      ));
    }
    if (r.driver != null && !showNearby) {
      m.add(Marker(
        markerId: const MarkerId('driver'),
        position: r.driver!.latLng,
        icon: MapAssets.vehicle(r.driver!.vehicleCode),
        rotation: r.driverHeading,
        flat: true,
        anchor: const Offset(0.5, 0.5),
      ));
    }
    return m;
  }

  Set<Polyline> _polylines(RideController r) {
    switch (r.phase) {
      case BookingPhase.choosing:
      case BookingPhase.searching:
        if (r.previewRoute.length < 2) return {};
        return {
          Polyline(
            polylineId: const PolylineId('preview'),
            points: r.previewRoute,
            color: AppColors.black,
            width: 5,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        };
      case BookingPhase.enRoute:
      case BookingPhase.onTrip:
        if (r.route.length < 2) return {};
        return {
          Polyline(
            polylineId: const PolylineId('full'),
            points: r.route,
            color: AppColors.grey400.withValues(alpha: 0.5),
            width: 6,
            jointType: JointType.round,
          ),
          Polyline(
            polylineId: const PolylineId('ahead'),
            points: RouteService.remaining(r.route, r.progress),
            color: AppColors.green,
            width: 6,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        };
      default:
        return {};
    }
  }

  Future<void> _pickPlace({required bool forPickup}) async {
    final r = _ride;
    final place = await Navigator.of(context).push<Place>(MaterialPageRoute(
      builder: (_) => DestinationSearchScreen(
        pickup: r.pickup,
        dropoff: r.dropoff,
        editingPickup: forPickup,
      ),
    ));
    if (place == null) return;
    if (forPickup) {
      await r.setPickup(place);
      _frame();
    } else {
      await r.setDropoff(place);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RideController>();
    final app = context.watch<AppState>();
    final h = MediaQuery.sizeOf(context).height;
    final bottomPad = _sheetPadding(r.phase, h);
    final start = r.pickup?.latLng ?? const LatLng(9.6139, 6.5569);

    return Scaffold(
      key: _scaffold,
      drawer: const AppDrawer(),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: start, zoom: 14.5),
            style: MapAssets.style,
            onMapCreated: (c) {
              _map = c;
              _frame();
            },
            markers: _markers(r),
            polylines: _polylines(r),
            myLocationEnabled: _myLocation,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            padding: EdgeInsets.only(bottom: bottomPad - 20, top: 90),
          ),

          // Radar pulse over the pickup while searching.
          if (r.phase == BookingPhase.searching)
            Positioned(
              left: 0,
              right: 0,
              top: 90,
              bottom: bottomPad - 20,
              child: const IgnorePointer(child: Center(child: PulseRadar())),
            ),

          // Top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  if (r.phase == BookingPhase.choosing)
                    MapFab(icon: Icons.arrow_back_rounded, onTap: r.backToIdle)
                  else
                    MapFab(icon: Icons.menu_rounded, onTap: () => _scaffold.currentState?.openDrawer()),
                  const SizedBox(width: 12),
                  if (r.phase == BookingPhase.idle)
                    Expanded(child: _SearchBar(onTap: () => _pickPlace(forPickup: false)))
                  else
                    const Spacer(),
                  if (!app.backendOnline) ...[
                    const SizedBox(width: 8),
                    const _DemoBadge(),
                  ],
                ],
              ),
            ),
          ),

          // Re-centre button
          if (r.phase == BookingPhase.idle || r.phase == BookingPhase.choosing)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              right: 16,
              bottom: bottomPad + 8,
              child: MapFab(icon: Icons.my_location_rounded, onTap: _frame),
            ),

          // Bottom sheet for the current step.
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => SlideTransition(
                position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(anim),
                child: child,
              ),
              child: KeyedSubtree(
                key: ValueKey(r.phase == BookingPhase.arrived ? BookingPhase.enRoute : r.phase),
                child: switch (r.phase) {
                  BookingPhase.idle => IdleSheet(
                      onWhereTo: () => _pickPlace(forPickup: false),
                      onPickupTap: () => _pickPlace(forPickup: true),
                    ),
                  BookingPhase.choosing => ChooseRideSheet(
                      maxHeight: bottomPad,
                      onPickupTap: () => _pickPlace(forPickup: true),
                      onDropoffTap: () => _pickPlace(forPickup: false),
                    ),
                  BookingPhase.searching => const FindingDriverSheet(),
                  BookingPhase.enRoute || BookingPhase.arrived => const DriverAssignedSheet(),
                  BookingPhase.onTrip => const OnTripSheet(),
                  BookingPhase.completed => const SizedBox.shrink(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: AppColors.green),
              SizedBox(width: 10),
              Text('Where are you going?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'No server connection: running on demo data',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppColors.black, borderRadius: BorderRadius.circular(20)),
        child: const Text('DEMO', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ),
    );
  }
}

/// Expanding green rings, shown while looking for a driver.
class PulseRadar extends StatefulWidget {
  const PulseRadar({super.key, this.size = 220});
  final double size;

  @override
  State<PulseRadar> createState() => _PulseRadarState();
}

class _PulseRadarState extends State<PulseRadar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(builder: (_) {
                final t = (_c.value + i / 3) % 1;
                return Container(
                  width: widget.size * t,
                  height: widget.size * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.green.withValues(alpha: 0.28 * (1 - t)),
                    border: Border.all(color: AppColors.green.withValues(alpha: 0.6 * (1 - t)), width: 2),
                  ),
                );
              }),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

