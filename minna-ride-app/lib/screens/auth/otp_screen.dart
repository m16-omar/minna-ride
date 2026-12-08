import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../config/theme.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.challenge});
  final OtpChallenge challenge;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  late OtpChallenge _challenge = widget.challenge;
  bool _loading = false;
  int _resendIn = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _resendIn = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendIn == 0) return t.cancel();
      setState(() => _resendIn--);
    });
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) return;
    setState(() => _loading = true);
    final app = context.read<AppState>();
    try {
      final result = await app.auth.verify(_challenge, _code.text);
      await app.signIn(result);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, result.user.hasProfile ? Routes.home : Routes.profileSetup, (_) => false);
    } catch (e) {
      if (mounted) {
        showSnack(context, '$e');
        _code.clear();
        setState(() {});
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    final app = context.read<AppState>();
    try {
      _challenge = await app.auth.sendCode(_challenge.phone, backendOnline: app.backendOnline);
      _startTimer();
      if (mounted) showSnack(context, 'New code sent');
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Verify your number', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                const TextSpan(text: 'Enter the 6-digit code sent to '),
                TextSpan(text: _challenge.phone, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.black)),
              ]), style: const TextStyle(fontSize: 15.5, color: AppColors.grey600)),
              const SizedBox(height: 32),
              GestureDetector(
                onTap: () => _focus.requestFocus(),
                child: Stack(
                  children: [
                    // Hidden field that receives the digits; boxes just display them.
                    Opacity(
                      opacity: 0,
                      child: TextField(
                        controller: _code,
                        focusNode: _focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                        onChanged: (v) {
                          setState(() {});
                          if (v.length == 6) _verify();
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (i) {
                        final text = _code.text;
                        final filled = i < text.length;
                        final active = i == text.length;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 48,
                          height: 58,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: filled ? AppColors.greenLight : AppColors.grey100,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: active ? AppColors.green : Colors.transparent, width: 2),
                          ),
                          child: Text(filled ? text[i] : '', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        );
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_challenge.demoCode != null)
                Text('Demo code: ${_challenge.demoCode}',
                    style: const TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _resendIn > 0
                  ? Text('Resend code in 0:${_resendIn.toString().padLeft(2, '0')}', style: const TextStyle(color: AppColors.grey600))
                  : TextButton(
                      onPressed: _resend,
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('Resend code', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w800)),
                    ),
              const Spacer(),
              PrimaryButton(label: 'Verify', loading: _loading, onPressed: _code.text.length == 6 ? _verify : null),
            ],
          ),
        ),
      ),
    );
  }
}
