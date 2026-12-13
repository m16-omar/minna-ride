import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../config/app_config.dart';
import '../../config/theme.dart';
import '../../models/support.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';
import '../ride/ride_actions.dart';
import '../support/report_problem_screen.dart';

/// Safety centre: emergency calls, trusted contacts for SOS, and safety tips.
class SafetyScreen extends StatelessWidget {
  const SafetyScreen({super.key});

  static const _tips = [
    (Icons.directions_car_filled_rounded, 'Check before you get in', 'Match the plate number, car and driver photo in the app before you get in.'),
    (Icons.event_seat_rounded, 'Sit in the back', 'It gives you and the driver personal space, and lets you leave from either side.'),
    (Icons.share_location_rounded, 'Share your trip', 'During a ride, tap Share to send your route and driver details to someone you trust.'),
    (Icons.lock_outline_rounded, 'Keep your details private', 'Calls and chat go through the app. Never share your PIN or card details with a driver.'),
    (Icons.psychology_alt_rounded, 'Trust your instincts', 'If something feels wrong, ask the driver to stop in a busy, well-lit place and press SOS.'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Safety')),
      body: RefreshIndicator(
        onRefresh: app.refreshContacts,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(20)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.sos_rounded, color: AppColors.red, size: 28),
                    SizedBox(width: 8),
                    Text('In an emergency', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 6),
                  const Text('Call emergency services first. During a trip, the red SOS button also alerts your contacts and our safety team.',
                      style: TextStyle(color: AppColors.grey900, height: 1.4)),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'Call ${AppConfig.emergencyNumber}',
                    icon: Icons.call_rounded,
                    color: AppColors.red,
                    onPressed: () => callNumber(context, AppConfig.emergencyNumber),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => callNumber(context, AppConfig.supportPhone),
                      icon: const Icon(Icons.support_agent_rounded, color: AppColors.black),
                      label: const Text('Call Minna Ride safety line',
                          style: TextStyle(color: AppColors.black, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SectionTitle(
              'Emergency contacts',
              trailing: Text('${app.contacts.length}/${AppState.maxContacts}',
                  style: const TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w700)),
            ),
            const Text('When you press SOS we text them your location and trip details.',
                style: TextStyle(color: AppColors.grey600)),
            const SizedBox(height: 12),
            for (final c in app.contacts) _ContactTile(contact: c),
            if (app.contacts.length < AppState.maxContacts)
              OutlinedButton.icon(
                onPressed: () => _addContact(context),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(app.contacts.isEmpty ? 'Add your first contact' : 'Add another contact'),
              ),
            const SizedBox(height: 28),
            const SectionTitle('Riding safely'),
            for (final (icon, title, body) in _tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(12)),
                      child: Icon(icon, color: AppColors.greenDark, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(body, style: const TextStyle(color: AppColors.grey600, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            ListTile(
              tileColor: AppColors.grey100,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              leading: const Icon(Icons.report_gmailerrorred_rounded, color: AppColors.black),
              title: const Text('Report a safety concern', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Tell our team about something that happened'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pushNamed(context, Routes.report, arguments: const ReportArgs(category: 'safety')),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _addContact(BuildContext context) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _AddContactSheet(),
      );
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.contact});
  final EmergencyContact contact;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(border: Border.all(color: AppColors.grey200), borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          leading: Avatar(name: contact.name, radius: 20),
          title: Text(contact.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(contact.phone),
          trailing: IconButton(
            tooltip: 'Remove ${contact.name}',
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.grey600),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Remove ${contact.name}?'),
                  content: const Text('They will no longer be alerted when you press SOS.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Remove', style: TextStyle(color: AppColors.red)),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) return;
              try {
                await context.read<AppState>().removeContact(contact);
              } catch (e) {
                if (context.mounted) showSnack(context, '$e');
              }
            },
          ),
        ),
      );
}

class _AddContactSheet extends StatefulWidget {
  const _AddContactSheet();

  @override
  State<_AddContactSheet> createState() => _AddContactSheetState();
}

class _AddContactSheetState extends State<_AddContactSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final phone = AuthService.normalizePhone(_phone.text);
    if (name.length < 2) return showSnack(context, "Enter the contact's name");
    if (phone == null) return showSnack(context, 'Enter a valid Nigerian number, e.g. 0803 123 4567');
    setState(() => _saving = true);
    try {
      await context.read<AppState>().addContact(name, phone);
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, '$name added to your emergency contacts');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Add emergency contact', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Mum'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number', hintText: '0803 123 4567'),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Save contact', loading: _saving, onPressed: _save),
          ],
        ),
      );
}
