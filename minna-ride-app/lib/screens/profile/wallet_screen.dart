import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/formatters.dart';
import '../../config/theme.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: RefreshIndicator(
        color: AppColors.green,
        onRefresh: app.refreshWallet,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.green, AppColors.greenDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: AppColors.green.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 12))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.account_balance_wallet_rounded, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Minna Ride Wallet', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 18),
                  const Text('Available balance', style: TextStyle(color: Colors.white70)),
                  Text(naira(app.walletBalance), style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: -1)),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.black, minimumSize: const Size.fromHeight(50)),
                      onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const _TopUpSheet()),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add money'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            const SectionTitle('Transaction history'),
            if (app.transactions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No transactions yet', style: TextStyle(color: AppColors.grey600))),
              ),
            for (final t in app.transactions) _TxnTile(txn: t),
          ],
        ),
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  const _TxnTile({required this.txn});
  final WalletTxn txn;

  @override
  Widget build(BuildContext context) {
    final inflow = txn.amount >= 0;
    final icon = switch (txn.kind) {
      'topup' => Icons.add_card_rounded,
      'ride' => Icons.local_taxi_rounded,
      'tip' => Icons.volunteer_activism_rounded,
      'earning' => Icons.payments_rounded,
      _ => Icons.swap_horiz_rounded,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: inflow ? AppColors.greenLight : AppColors.grey100,
          child: Icon(icon, color: inflow ? AppColors.green : AppColors.black, size: 20),
        ),
        title: Text(txn.description, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(shortDate(txn.createdAt)),
        trailing: Text(
          '${inflow ? '+' : '−'}${naira(txn.amount.abs())}',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: inflow ? AppColors.green : AppColors.black),
        ),
      ),
    );
  }
}

class _TopUpSheet extends StatefulWidget {
  const _TopUpSheet();

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  final _amount = TextEditingController(text: '2000');
  String _method = 'card';
  bool _loading = false;
  static const _presets = [1000, 2000, 5000, 10000];

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text) ?? 0;
    if (amount < 100) return showSnack(context, 'Minimum top up is ₦100');
    setState(() => _loading = true);
    try {
      await context.read<AppState>().topUp(amount, _method);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, '${naira(amount)} added to your wallet');
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Add money', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            decoration: const InputDecoration(prefixText: '₦ ', prefixStyle: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.black)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: _presets
                .map((p) => ChoiceChip(
                      label: Text(naira(p)),
                      selected: _amount.text == '$p',
                      selectedColor: AppColors.greenLight,
                      onSelected: (_) => setState(() => _amount.text = '$p'),
                    ))
                .toList(),
          ),
          const SizedBox(height: 18),
          const Text('Pay with', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _methodTile('card', Icons.credit_card_rounded, 'Debit card', 'Visa, Mastercard, Verve'),
          _methodTile('transfer', Icons.account_balance_rounded, 'Bank transfer', 'Instant via virtual account'),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Add money', loading: _loading, onPressed: _submit),
          const SizedBox(height: 8),
          const Center(child: Text('Demo: no real money is charged', style: TextStyle(color: AppColors.grey400, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _methodTile(String value, IconData icon, String title, String sub) {
    final sel = _method == value;
    return GestureDetector(
      onTap: () => setState(() => _method = value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? AppColors.green : AppColors.grey200, width: sel ? 2 : 1.2),
          color: sel ? AppColors.greenLight : Colors.white,
        ),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(sub, style: const TextStyle(color: AppColors.grey600, fontSize: 12.5)),
              ]),
            ),
            Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: sel ? AppColors.green : AppColors.grey400),
          ],
        ),
      ),
    );
  }
}
