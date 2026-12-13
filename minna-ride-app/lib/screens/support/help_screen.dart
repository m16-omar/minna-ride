import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app.dart';
import '../../config/app_config.dart';
import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/support.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';
import '../ride/ride_actions.dart';
import 'report_problem_screen.dart';

/// Help & Support: ways to reach the team, the rider's reports and replies, and FAQs.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = [
    ('How are fares worked out?',
        'Every fare is a base fare plus a rate per kilometre, adjusted for the ride type, and rounded up to the nearest ₦50. '
            'You see the full price before you book, and that is what you pay. At very busy times surge pricing may apply; '
            'the app always shows it before you confirm.'),
    ('What is the difference between Keke and the car options?',
        'Keke is the cheapest and seats up to 3, great for short trips around town. Mini Car is an affordable 4-seater, '
            'Sedan is more comfortable, and SUV fits 6 people or extra luggage.'),
    ('How can I pay?',
        'Cash, bank transfer, card or your Minna Ride wallet. Choose before you book, or change it on the payment screen at the end of the trip.'),
    ('How do I add money to my wallet?',
        'Open the menu, tap Wallet, then Add money. Pick an amount and pay by card or bank transfer.'),
    ('Can I cancel a ride?',
        'Yes, any time before the trip starts: tap Cancel ride while you are waiting for or meeting your driver.'),
    ('I left something in the car. What do I do?',
        'Report it here as a Lost item and pick the trip. We will contact the driver and help you get it back.'),
    ('How does SOS work?',
        'During a trip, tap the red SOS button. You can call 112, alert your emergency contacts with your live location, '
            'and our safety team is notified at once. Add contacts under Menu → Safety.'),
    ('How do I drive with Minna Ride?',
        'Open the menu and tap Drive with Minna Ride to see the driver app. Contact us to register your Keke or car.'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: RefreshIndicator(
        onRefresh: app.refreshTickets,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const Text('How can we help?', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Our team is available 6am – 11pm, every day.', style: TextStyle(color: AppColors.grey600)),
            const SizedBox(height: 18),
            Row(
              children: [
                _ContactButton(icon: Icons.call_rounded, label: 'Call', onTap: () => callNumber(context, AppConfig.supportPhone)),
                const SizedBox(width: 10),
                _ContactButton(
                  icon: Icons.chat_rounded,
                  label: 'WhatsApp',
                  onTap: () => _open(context, Uri.parse('https://wa.me/${AppConfig.supportWhatsApp}')),
                ),
                const SizedBox(width: 10),
                _ContactButton(
                  icon: Icons.mail_rounded,
                  label: 'Email',
                  onTap: () => _open(context, Uri(scheme: 'mailto', path: AppConfig.supportEmail, query: 'subject=Minna%20Ride%20help')),
                ),
              ],
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Report a problem',
              icon: Icons.flag_rounded,
              onPressed: () => Navigator.pushNamed(context, Routes.report, arguments: const ReportArgs()),
            ),
            if (app.tickets.isNotEmpty) ...[
              const SizedBox(height: 28),
              const SectionTitle('Your reports'),
              for (final t in app.tickets) _TicketCard(ticket: t),
            ],
            const SizedBox(height: 28),
            const SectionTitle('Common questions'),
            Container(
              decoration: BoxDecoration(border: Border.all(color: AppColors.grey200), borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, (q, a)) in _faqs.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ExpansionTile(
                      title: Text(q, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      iconColor: AppColors.green,
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedAlignment: Alignment.topLeft,
                      children: [Text(a, style: const TextStyle(color: AppColors.grey900, height: 1.45))],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _open(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, 'Could not open that on this phone.');
  }
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: AppColors.grey100,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Icon(icon, color: AppColors.greenDark),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});
  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(border: Border.all(color: AppColors.grey200), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(t.categoryLabel, style: const TextStyle(fontWeight: FontWeight.w800))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.isOpen ? const Color(0xFFFFF4D6) : AppColors.greenLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(t.isOpen ? Icons.schedule_rounded : Icons.check_circle_rounded,
                      size: 14, color: t.isOpen ? const Color(0xFF9A6700) : AppColors.greenDark),
                  const SizedBox(width: 4),
                  Text(t.isOpen ? 'Open' : (t.reply.isNotEmpty ? 'Replied' : 'Resolved'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: t.isOpen ? const Color(0xFF9A6700) : AppColors.greenDark,
                      )),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text([shortDate(t.createdAt), if (t.rideSummary.isNotEmpty) t.rideSummary].join(' · '),
              style: const TextStyle(color: AppColors.grey600, fontSize: 12.5)),
          const SizedBox(height: 8),
          Text(t.message, style: const TextStyle(height: 1.4)),
          if (t.reply.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Minna Ride support', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.greenDark, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Text(t.reply, style: const TextStyle(height: 1.4)),
                ],
              ),
            ),
          ] else if (t.isOpen) ...[
            const SizedBox(height: 8),
            const Text("We'll reply here, usually within a few hours.", style: TextStyle(color: AppColors.grey600, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }
}
