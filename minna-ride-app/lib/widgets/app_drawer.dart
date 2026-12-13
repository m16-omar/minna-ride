import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../config/formatters.dart';
import '../config/theme.dart';
import '../state/app_state.dart';
import 'common.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, this.driver = false});
  final bool driver;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.user;
    void go(String route) {
      Navigator.pop(context);
      Navigator.pushNamed(context, route);
    }

    return Drawer(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => go(Routes.profile),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Row(
                  children: [
                    Avatar(name: u?.name ?? 'Minna Rider', radius: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u?.name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          Text(u?.phone ?? '', style: const TextStyle(color: AppColors.grey600)),
                          const SizedBox(height: 2),
                          Row(children: [
                            const Icon(Icons.star_rounded, size: 16, color: AppColors.amber),
                            Text(
                              u?.rating == null ? ' New rider' : ' ${u!.rating!.toStringAsFixed(2)}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (u?.rating != null)
                              Text(' · ${u!.ratingCount} ${u.ratingCount == 1 ? 'rating' : 'ratings'}',
                                  style: const TextStyle(color: AppColors.grey600, fontSize: 12.5)),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.green, AppColors.greenDark]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  const Text('Wallet', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(naira(app.walletBalance), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (!driver) ...[
              _item(Icons.history_rounded, 'Trip History', () => go(Routes.history)),
              _item(Icons.account_balance_wallet_outlined, 'Wallet', () => go(Routes.wallet)),
            ] else
              _item(Icons.bar_chart_rounded, 'Earnings', () => go(Routes.earnings)),
            _item(Icons.person_outline_rounded, 'Profile', () => go(Routes.profile)),
            _item(Icons.shield_outlined, 'Safety', () => go(Routes.safety)),
            _item(Icons.support_agent_rounded, 'Help & Support', () => go(Routes.help)),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                icon: Icon(driver ? Icons.person_rounded : Icons.drive_eta_rounded),
                label: Text(driver ? 'Switch to Rider' : 'Drive with Minna Ride'),
                onPressed: () async {
                  await app.setDriverMode(!driver);
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(context, driver ? Routes.home : Routes.driver, (_) => false);
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                app.backendOnline ? 'Connected to server' : 'Demo mode · offline data',
                style: const TextStyle(color: AppColors.grey400, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String label, VoidCallback onTap) => ListTile(
        leading: Icon(icon, color: AppColors.black),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      );
}
