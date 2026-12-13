import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _edit(BuildContext context) async {
    final app = context.read<AppState>();
    final name = TextEditingController(text: app.user?.name);
    final email = TextEditingController(text: app.user?.email);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Edit profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 12),
            TextField(controller: email, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Save',
              onPressed: () async {
                await app.updateProfile(name: name.text.trim(), email: email.text.trim());
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), actions: [
        IconButton(onPressed: () => _edit(context), icon: const Icon(Icons.edit_rounded)),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: Avatar(name: u?.name ?? '', radius: 46)),
          const SizedBox(height: 12),
          Text(u?.name ?? '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          Text(u?.phone ?? '', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey600)),
          if ((u?.email ?? '').isNotEmpty)
            Text(u!.email, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey600)),
          const SizedBox(height: 24),
          InkWell(
            onTap: () => Navigator.pushNamed(context, Routes.wallet),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.black, AppColors.grey900]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Wallet balance', style: TextStyle(color: Colors.white60, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(naira(app.walletBalance), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(14)),
                    child: const Row(children: [
                      Icon(Icons.add_rounded, color: Colors.white, size: 20),
                      Text(' Add money', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _tile(Icons.history_rounded, 'Trip History', '${app.history.length} trips', () => Navigator.pushNamed(context, Routes.history)),
          _tile(Icons.receipt_long_rounded, 'Transactions', '${app.transactions.length} records', () => Navigator.pushNamed(context, Routes.wallet)),
          _tile(Icons.drive_eta_rounded, app.driverMode ? 'Switch to Rider mode' : 'Switch to Driver mode', 'Demo driver app', () async {
            final toDriver = !app.driverMode;
            await app.setDriverMode(toDriver);
            if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, toDriver ? Routes.driver : Routes.home, (_) => false);
          }),
          _tile(
            Icons.shield_outlined,
            'Safety',
            app.contacts.isEmpty
                ? 'Add emergency contacts for SOS'
                : '${app.contacts.length} emergency ${app.contacts.length == 1 ? 'contact' : 'contacts'}',
            () => Navigator.pushNamed(context, Routes.safety),
          ),
          _tile(
            Icons.support_agent_rounded,
            'Help & Support',
            app.tickets.any((t) => t.isOpen) ? '${app.tickets.where((t) => t.isOpen).length} open report(s)' : 'FAQs and report a problem',
            () => Navigator.pushNamed(context, Routes.help),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout_rounded, color: AppColors.red),
            label: const Text('Log out', style: TextStyle(color: AppColors.red)),
            onPressed: () async {
              await app.signOut();
              if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, Routes.login, (_) => false);
            },
          ),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          leading: Icon(icon, color: AppColors.black),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}
