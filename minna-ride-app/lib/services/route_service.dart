import 'dart:convert';
import 'dart:math';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'pricing.dart';

/// Builds the line drawn between two points and moves markers along it.
class RouteService {
  RouteService._();

  static Future<List<LatLng>> route(LatLng from, LatLng to) async {
    if (AppConfig.directionsApiKey.isNotEmpty) {
      try {
        final road = await _directions(from, to);
        if (road.length > 1) return road;
      } catch (_) {
        // Fall through to the approximate route.
      }
    }
    return _approximate(from, to);
  }

  static Future<List<LatLng>> _directions(LatLng from, LatLng to) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/directions/json', {
      'origin': '${from.latitude},${from.longitude}',
      'destination': '${to.latitude},${to.longitude}',
      'mode': 'driving',
      'key': AppConfig.directionsApiKey,
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final routes = body['routes'] as List? ?? [];
    if (routes.isEmpty) return [];
    return decodePolyline(routes.first['overview_polyline']['points'] as String);
  }

  /// A street-like path: a few right-angle legs with slight wobble, so a demo
  /// without the Directions API still looks like a city route.
  static List<LatLng> _approximate(LatLng a, LatLng b) {
    final rnd = Random((a.latitude * 1e5 + b.longitude * 1e5).round());
    final pts = <LatLng>[a];
    const legs = 3;
    var cur = a;
    for (var i = 1; i <= legs; i++) {
      final t = i / legs;
      final target = LatLng(
        a.latitude + (b.latitude - a.latitude) * t + (i < legs ? (rnd.nextDouble() - 0.5) * 0.002 : 0),
        a.longitude + (b.longitude - a.longitude) * t + (i < legs ? (rnd.nextDouble() - 0.5) * 0.002 : 0),
      );
      final corner = i.isOdd ? LatLng(cur.latitude, target.longitude) : LatLng(target.latitude, cur.longitude);
      pts
        ..add(corner)
        ..add(target);
      cur = target;
    }
    return _densify(pts);
  }

  /// Adds points every ~40 m so animation along the path is smooth.
  static List<LatLng> _densify(List<LatLng> pts) {
    final out = <LatLng>[pts.first];
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final steps = max(1, (Pricing.haversineKm(a, b) / 0.04).ceil());
      for (var s = 1; s <= steps; s++) {
        final t = s / steps;
        out.add(LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t));
      }
    }
    return out;
  }

  static double lengthKm(List<LatLng> path) {
    var d = 0.0;
    for (var i = 1; i < path.length; i++) {
      d += Pricing.haversineKm(path[i - 1], path[i]);
    }
    return d;
  }

  /// Position and heading at fraction [t] (0..1) of the way along [path].
  static (LatLng, double) pointAt(List<LatLng> path, double t) {
    if (path.length < 2) return (path.first, 0);
    final total = lengthKm(path);
    var target = total * t.clamp(0.0, 1.0);
    for (var i = 1; i < path.length; i++) {
      final seg = Pricing.haversineKm(path[i - 1], path[i]);
      if (target <= seg || i == path.length - 1) {
        final f = seg == 0 ? 0.0 : (target / seg).clamp(0.0, 1.0);
        final a = path[i - 1], b = path[i];
        final p = LatLng(a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f);
        return (p, bearing(a, b));
      }
      target -= seg;
    }
    return (path.last, 0);
  }

  /// The part of [path] still ahead after fraction [t].
  static List<LatLng> remaining(List<LatLng> path, double t) {
    if (path.length < 2) return path;
    final (p, _) = pointAt(path, t);
    final total = lengthKm(path);
    var walked = 0.0;
    for (var i = 1; i < path.length; i++) {
      walked += Pricing.haversineKm(path[i - 1], path[i]);
      if (walked >= total * t) return [p, ...path.sublist(i)];
    }
    return [path.last];
  }

  static double bearing(LatLng a, LatLng b) {
    final lat1 = a.latitude * pi / 180, lat2 = b.latitude * pi / 180;
    final dl = (b.longitude - a.longitude) * pi / 180;
    final y = sin(dl) * cos(lat2);
    final x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dl);
    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  static LatLngBounds bounds(Iterable<LatLng> pts) {
    var minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
    for (final p in pts) {
      minLat = min(minLat, p.latitude);
      maxLat = max(maxLat, p.latitude);
      minLng = min(minLng, p.longitude);
      maxLng = max(maxLng, p.longitude);
    }
    return LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng));
  }

  static List<LatLng> decodePolyline(String encoded) {
    final pts = <LatLng>[];
    var index = 0, lat = 0, lng = 0;
    while (index < encoded.length) {
      for (var k = 0; k < 2; k++) {
        var shift = 0, result = 0, b = 0;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        if (k == 0) {
          lat += delta;
        } else {
          lng += delta;
        }
      }
      pts.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return pts;
  }
}
