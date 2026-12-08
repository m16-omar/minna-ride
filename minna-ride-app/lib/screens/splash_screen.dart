import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../config/theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/map_assets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..forward();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final app = context.read<AppState>();
    await Future.wait([
      app.bootstrap(),
      MapAssets.load(),
      Future.delayed(const Duration(milliseconds: 2200)),
    ]);
    if (!mounted) return;
    final next = !app.seenOnboarding
        ? Routes.onboarding
        : !app.isLoggedIn
            ? Routes.login
            : !app.user!.hasProfile
                ? Routes.profileSetup
                : app.driverMode
                    ? Routes.driver
                    : Routes.home;
    Navigator.pushReplacementNamed(context, next);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
    final fade = CurvedAnimation(parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOut));
    return Scaffold(
      backgroundColor: AppColors.green,
      body: Stack(
        children: [
          Positioned(top: -80, right: -60, child: _blob(220)),
          Positioned(bottom: -100, left: -70, child: _blob(260)),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(scale: scale, child: const MinnaLogo(size: 96)),
                const SizedBox(height: 10),
                FadeTransition(
                  opacity: fade,
                  child: const Text(
                    'Your City, Your Ride',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.4),
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Center(
              child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07)),
      );
}
