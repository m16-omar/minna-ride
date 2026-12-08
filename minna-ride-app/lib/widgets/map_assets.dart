import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/theme.dart';

/// Marker icons drawn in code (no image assets needed) plus the map style.
class MapAssets {
  MapAssets._();

  static BitmapDescriptor car = BitmapDescriptor.defaultMarker;
  static BitmapDescriptor keke = BitmapDescriptor.defaultMarker;
  static BitmapDescriptor pickup = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
  static BitmapDescriptor dropoff = BitmapDescriptor.defaultMarker;
  static BitmapDescriptor me = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
  static bool _loaded = false;

  static BitmapDescriptor vehicle(String code) => code == 'keke' ? keke : car;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    car = await _draw(const Size(30, 56), (c, s) => _paintCar(c, s, AppColors.black));
    keke = await _draw(const Size(30, 44), (c, s) => _paintCar(c, s, AppColors.green, keke: true));
    pickup = await _draw(const Size(30, 30), (c, s) => _paintDot(c, s, AppColors.green, round: true));
    dropoff = await _draw(const Size(28, 28), (c, s) => _paintDot(c, s, AppColors.black, round: false));
    me = await _draw(const Size(30, 30), (c, s) => _paintDot(c, s, const Color(0xFF1E88E5), round: true));
  }

  static Future<BitmapDescriptor> _draw(Size logical, void Function(Canvas, Size) paint) async {
    const ratio = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    paint(canvas, logical);
    final img = await recorder.endRecording().toImage((logical.width * ratio).ceil(), (logical.height * ratio).ceil());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List(), width: logical.width, height: logical.height);
  }

  /// Top-down vehicle pointing up, so marker rotation equals heading.
  static void _paintCar(Canvas c, Size s, Color body, {bool keke = false}) {
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final r = Rect.fromLTWH(4, 3, s.width - 8, s.height - 6);
    c.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(0, 1.5)), const Radius.circular(8)), shadow);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(keke ? 10 : 8)), Paint()..color = body);
    final glass = Paint()..color = Colors.white.withValues(alpha: 0.85);
    // windscreen and rear window
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 3, r.top + r.height * 0.18, r.width - 6, r.height * 0.16), const Radius.circular(3)),
      glass,
    );
    if (!keke) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 3, r.bottom - r.height * 0.22, r.width - 6, r.height * 0.11), const Radius.circular(3)),
        glass,
      );
    }
    // roof accent
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 5, r.top + r.height * 0.4, r.width - 10, r.height * 0.28), const Radius.circular(3)),
      Paint()..color = (keke ? Colors.white : AppColors.green).withValues(alpha: keke ? 0.9 : 1),
    );
  }

  static void _paintDot(Canvas c, Size s, Color color, {required bool round}) {
    final center = Offset(s.width / 2, s.height / 2);
    final outer = s.width / 2 - 2;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    if (round) {
      c.drawCircle(center.translate(0, 1), outer, shadow);
      c.drawCircle(center, outer, Paint()..color = color);
      c.drawCircle(center, outer * 0.42, Paint()..color = Colors.white);
    } else {
      final rect = Rect.fromCenter(center: center, width: outer * 2, height: outer * 2);
      c.drawRRect(RRect.fromRectAndRadius(rect.shift(const Offset(0, 1)), const Radius.circular(4)), shadow);
      c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = color);
      c.drawRect(Rect.fromCenter(center: center, width: outer * 0.8, height: outer * 0.8), Paint()..color = Colors.white);
    }
  }

  /// A quiet, light map so markers and the green route stand out.
  static const style = '''
[
  {"elementType":"geometry","stylers":[{"color":"#f5f6f7"}]},
  {"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#5f6368"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#f5f6f7"}]},
  {"featureType":"administrative.land_parcel","stylers":[{"visibility":"off"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#eceeef"}]},
  {"featureType":"poi.business","stylers":[{"visibility":"off"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#d7f0e0"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#ffffff"}]},
  {"featureType":"road.arterial","elementType":"labels.text.fill","stylers":[{"color":"#757575"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#e3e6e8"}]},
  {"featureType":"road.local","elementType":"labels.text.fill","stylers":[{"color":"#9e9e9e"}]},
  {"featureType":"transit","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#cfe3f2"}]}
]
''';
}
