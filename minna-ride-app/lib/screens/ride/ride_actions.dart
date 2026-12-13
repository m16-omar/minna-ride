import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../config/app_config.dart';
import '../../config/theme.dart';
import '../../models/driver.dart';
import '../../models/place.dart';
import '../../services/location_service.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

Future<void> callNumber(BuildContext context, String phone) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
  if (!ok && context.mounted) showSnack(context, 'Could not start a call to $phone');
}

Future<void> shareTrip({required Driver? driver, required Place? pickup, required Place dropoff, required String riderName}) {
  final d = driver;
  final pos = d?.latLng;
  final text = StringBuffer('🚖 $riderName is on a Minna Ride trip to ${dropoff.name}.\n');
  if (d != null) text.write('Driver: ${d.name} · ${d.carColor} ${d.carModel} · ${d.plate}\n');
  if (pos != null) text.write('Live location: https://maps.google.com/?q=${pos.latitude},${pos.longitude}\n');
  text.write('Minna Ride – Your City, Your Ride');
  return SharePlus.instance.share(ShareParams(text: text.toString(), subject: 'My Minna Ride trip'));
}

/// Opens the phone's messaging app with [body] addressed to [phones].
Future<bool> textNumbers(List<String> phones, String body) {
  final to = phones.join(',');
  final uri = Platform.isIOS
      ? Uri.parse('sms:/open?addresses=$to&body=${Uri.encodeComponent(body)}')
      : Uri(scheme: 'sms', path: to, queryParameters: {'body': body});
  return launchUrl(uri);
}

/// SOS: tells the Minna Ride safety team (when online) and texts the rider's
/// emergency contacts their location and trip details.
Future<void> alertEmergencyContacts(BuildContext context, {int? rideId, Driver? driver, String? destination}) async {
  final app = context.read<AppState>();
  if (app.contacts.isEmpty) {
    showSnack(context, 'Add an emergency contact first, so we know who to alert.');
    Navigator.pushNamed(context, Routes.safety);
    return;
  }
  final pos = driver?.latLng ?? await LocationService.currentLatLng();
  final reached = await app.sendSos(rideId: rideId, lat: pos?.latitude, lng: pos?.longitude);
  final text = StringBuffer('🚨 SOS from ${app.user?.name.isNotEmpty == true ? app.user!.name : 'your contact'} on Minna Ride. '
      'I may need help.\n');
  if (destination != null) text.write('Trip to $destination.\n');
  if (driver != null) text.write('Driver: ${driver.name} · ${driver.carColor} ${driver.carModel} · ${driver.plate}\n');
  if (pos != null) text.write('My location: https://maps.google.com/?q=${pos.latitude},${pos.longitude}\n');
  text.write('If you can\'t reach me, call ${AppConfig.emergencyNumber}.');
  final opened = await textNumbers(app.contacts.map((c) => c.phone).toList(), text.toString());
  if (!context.mounted) return;
  showSnack(
    context,
    [
      if (reached) 'Minna Ride safety team alerted.',
      opened ? 'Send the message to your contacts.' : 'Could not open messages on this phone.',
    ].join(' '),
  );
}

Future<void> showSosSheet(BuildContext context, {required VoidCallback onShare, int? rideId, Driver? driver, String? destination}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(color: Color(0xFFFDECEA), shape: BoxShape.circle),
              child: const Icon(Icons.sos_rounded, color: AppColors.red, size: 40),
            ),
            const SizedBox(height: 14),
            const Text('Emergency assistance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('If you are in danger, call emergency services now. You can also alert your emergency contacts with your location.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.grey600, height: 1.4)),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Call ${AppConfig.emergencyNumber}',
              icon: Icons.call_rounded,
              color: AppColors.red,
              onPressed: () => callNumber(ctx, AppConfig.emergencyNumber),
            ),
            const SizedBox(height: 10),
            Consumer<AppState>(
              builder: (_, app, _) => OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  alertEmergencyContacts(context, rideId: rideId, driver: driver, destination: destination);
                },
                icon: const Icon(Icons.campaign_rounded),
                label: Text(app.contacts.isEmpty
                    ? 'Alert my emergency contacts'
                    : 'Alert ${app.contacts.length == 1 ? app.contacts.first.name : '${app.contacts.length} emergency contacts'}'),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                onShare();
              },
              icon: const Icon(Icons.share_location_rounded),
              label: const Text('Share trip details'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => callNumber(ctx, AppConfig.supportPhone),
              child: const Text('Call Minna Ride safety line', style: TextStyle(color: AppColors.black, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Simple in-app chat with the driver. Demo drivers send canned replies.
Future<void> showChatSheet(BuildContext context, Driver driver) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ChatSheet(driver: driver),
  );
}

class _ChatSheet extends StatefulWidget {
  const _ChatSheet({required this.driver});
  final Driver driver;

  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final _ctl = TextEditingController();
  late final List<(bool, String)> _messages = [(false, 'Hello! I\'m on my way to you 🚗')];
  static const _quick = ["I'm at the pickup point", 'Please hurry', 'Where are you now?', "I'll be there in 2 mins"];
  static const _replies = ['Okay, no problem 👍', "I'm almost there", 'I can see you on the map', 'Alright, coming now'];
  Timer? _reply;

  void _send(String text) {
    if (text.trim().isEmpty) return;
    setState(() => _messages.add((true, text.trim())));
    _ctl.clear();
    _reply?.cancel();
    _reply = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _messages.add((false, _replies[_messages.length % _replies.length])));
    });
  }

  @override
  void dispose() {
    _reply?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          children: [
            ListTile(
              leading: Avatar(name: widget.driver.name, url: widget.driver.photoUrl, radius: 22),
              title: Text(widget.driver.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${widget.driver.carModel} · ${widget.driver.plate}'),
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (_, i) {
                  final (mine, text) = _messages[i];
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: const BoxConstraints(maxWidth: 260),
                      decoration: BoxDecoration(
                        color: mine ? AppColors.green : AppColors.grey100,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(text, style: TextStyle(color: mine ? Colors.white : AppColors.black, fontWeight: FontWeight.w500)),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final q in _quick)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(label: Text(q), onPressed: () => _send(q), backgroundColor: AppColors.greenLight, side: BorderSide.none),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctl,
                        decoration: const InputDecoration(hintText: 'Message your driver', isDense: true),
                        onSubmitted: _send,
                      ),
                    ),
                    const SizedBox(width: 8),
                    MapFab(icon: Icons.send_rounded, color: AppColors.green, iconColor: Colors.white, onTap: () => _send(_ctl.text)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
