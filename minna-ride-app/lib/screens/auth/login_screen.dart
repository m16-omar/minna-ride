import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  bool _loading = false;

  Future<void> _continue() async {
    final phone = AuthService.normalizePhone(_phone.text);
    if (phone == null) {
      showSnack(context, 'Enter a valid Nigerian number, e.g. 0803 123 4567');
      return;
    }
    setState(() => _loading = true);
    final app = context.read<AppState>();
    try {
      final challenge = await app.auth.sendCode(phone, backendOnline: app.backendOnline);
      if (mounted) Navigator.pushNamed(context, Routes.otp, arguments: challenge);
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = context.watch<AppState>().backendOnline;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MinnaLogo(size: 56, onGreen: false, showText: false),
              const SizedBox(height: 32),
              const Text('Enter your phone number', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text("We'll send you a 6-digit code to verify it's you.",
                  style: TextStyle(fontSize: 15.5, color: AppColors.grey600)),
              const SizedBox(height: 32),
              Row(
                children: [
                  Container(
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(14)),
                    child: const Row(children: [
                      Text('🇳🇬', style: TextStyle(fontSize: 22)),
                      SizedBox(width: 8),
                      Text('+234', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phone,
                      autofocus: true,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1),
                      decoration: const InputDecoration(hintText: '803 123 4567'),
                      onSubmitted: (_) => _continue(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              PrimaryButton(label: 'Continue', loading: _loading, onPressed: _continue),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Icon(online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, color: AppColors.greenDark),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        online
                            ? 'Connected to Minna Ride server. Demo code: 123456'
                            : 'Demo mode (no server). Use any number and code 123456.',
                        style: const TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'By continuing you agree to Minna Ride\'s Terms of Service and Privacy Policy.',
                style: TextStyle(fontSize: 12.5, color: AppColors.grey400),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
