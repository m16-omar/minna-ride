import 'package:flutter/material.dart';

import '../config/formatters.dart';
import '../config/theme.dart';
import '../models/ride.dart';

IconData paymentIcon(PaymentMethod m) => switch (m) {
      PaymentMethod.cash => Icons.payments_rounded,
      PaymentMethod.transfer => Icons.account_balance_rounded,
      PaymentMethod.card => Icons.credit_card_rounded,
      PaymentMethod.wallet => Icons.account_balance_wallet_rounded,
    };

class PaymentSelector extends StatelessWidget {
  const PaymentSelector({super.key, required this.value, required this.onChanged, this.walletBalance});

  final PaymentMethod value;
  final ValueChanged<PaymentMethod> onChanged;
  final double? walletBalance;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: PaymentMethod.values.map((m) {
          final sel = m == value;
          final label = m == PaymentMethod.wallet && walletBalance != null ? 'Wallet · ${naira(walletBalance!)}' : m.label;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onChanged(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: sel ? AppColors.black : AppColors.grey100,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    Icon(paymentIcon(m), size: 18, color: sel ? Colors.white : AppColors.black),
                    const SizedBox(width: 6),
                    Text(label, style: TextStyle(color: sel ? Colors.white : AppColors.black, fontWeight: FontWeight.w700, fontSize: 13.5)),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
