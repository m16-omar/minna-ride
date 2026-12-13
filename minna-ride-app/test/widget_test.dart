import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:minna_ride/data/dummy_data.dart';
import 'package:minna_ride/models/support.dart';
import 'package:minna_ride/models/user.dart';
import 'package:minna_ride/services/auth_service.dart';
import 'package:minna_ride/services/pricing.dart';
import 'package:minna_ride/services/route_service.dart';

void main() {
  const pricing = PricingConfig();
  final keke = DummyData.vehicleTypes.firstWhere((v) => v.code == 'keke');
  final sedan = DummyData.vehicleTypes.firstWhere((v) => v.code == 'sedan');

  test('fares match the API formula', () {
    expect(Pricing.fare(pricing, keke, 4), 1500); // 500 + 250 x 4
    expect(Pricing.fare(pricing, sedan, 4), 2300); // (500 + 350 x 4) x 1.2 -> 2280 -> 2300
    expect(Pricing.fare(pricing, keke, 0.5), 700); // minimum fare
    const surge = PricingConfig(surgeEnabled: true, surgeMultiplier: 1.5);
    expect(Pricing.fare(surge, keke, 4), 2250);
  });

  test('phone numbers normalise to +234', () {
    expect(AuthService.normalizePhone('0803 123 4567'), '+2348031234567');
    expect(AuthService.normalizePhone('+234 803 123 4567'), '+2348031234567');
    expect(AuthService.normalizePhone('8031234567'), '+2348031234567');
    expect(AuthService.normalizePhone('12345'), isNull);
  });

  test('approximate route starts and ends at the right points', () async {
    const a = LatLng(9.6010, 6.5390), b = LatLng(9.6530, 6.5190);
    final route = await RouteService.route(a, b);
    expect(route.first, a);
    expect(route.last.latitude, closeTo(b.latitude, 1e-9));
    final (mid, _) = RouteService.pointAt(route, 0.5);
    expect(mid.latitude, inInclusiveRange(9.59, 9.66));
    expect(RouteService.pointAt(route, 1).$1.longitude, closeTo(b.longitude, 1e-9));
  });

  test('polyline decoder handles Google sample', () {
    final pts = RouteService.decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(pts.length, 3);
    expect(pts.first.latitude, closeTo(38.5, 1e-5));
    expect(pts.last.longitude, closeTo(-126.453, 1e-5));
  });

  test('API user without a name still needs profile setup', () {
    final u = AppUser.fromJson({'id': 1, 'phone': '+2348031234567', 'name': '+2348031234567', 'first_name': '', 'last_name': ''});
    expect(u.hasProfile, isFalse);
    final named = AppUser.fromJson({'phone': 'x', 'name': 'x', 'first_name': 'Amina', 'last_name': 'Usman'});
    expect(named.name, 'Amina Usman');
    expect(AppUser.fromJson({'phone': 'x', 'name': 'Saved Local'}).name, 'Saved Local');
  });

  test('rider rating comes from the API and survives saving', () {
    final fresh = AppUser.fromJson({'phone': '+2348031112222', 'first_name': 'Amina', 'rating': null, 'rating_count': 0});
    expect(fresh.rating, isNull);
    final rated = AppUser.fromJson({'phone': '+2348031112222', 'first_name': 'Amina', 'rating': 4.67, 'rating_count': 3});
    expect(rated.rating, 4.67);
    expect(rated.ratingCount, 3);
    final saved = AppUser.fromJson(rated.toJson());
    expect((saved.rating, saved.ratingCount), (4.67, 3));
    expect(rated.copyWith(name: 'Amina U').rating, 4.67);
  });

  test('support tickets and contacts read the API shape', () {
    final t = SupportTicket.fromJson({
      'id': 7, 'ride': 12, 'ride_summary': '#12 Tunga → Bosso', 'category': 'lost_item',
      'message': 'Left my bag', 'status': 'resolved', 'reply': 'Driver has it', 'created_at': '2026-12-08T10:00:00Z',
    });
    expect(t.categoryLabel, 'Lost item');
    expect(t.isOpen, isFalse);
    expect(SupportTicket.fromJson(t.toJson()).reply, 'Driver has it');
    expect(SupportTicket.fromJson({'category': 'nope', 'message': 'x'}).categoryLabel, 'Something else');
    final c = EmergencyContact.fromJson({'id': 3, 'name': 'Mum', 'phone': '+2348032223333'});
    expect(EmergencyContact.fromJson(c.toJson()).phone, '+2348032223333');
  });
}
