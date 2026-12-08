import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../config/theme.dart';
import '../state/app_state.dart';

class _Slide {
  const _Slide(this.icon, this.badge, this.title, this.body);
  final IconData icon;
  final IconData badge;
  final String title;
  final String body;
}

const _slides = [
  _Slide(Icons.local_taxi_rounded, Icons.timer_rounded, 'Book in Minutes',
      'Keke, Mini Car, Sedan or SUV: pick a ride anywhere in Minna and see the fare upfront.'),
  _Slide(Icons.map_rounded, Icons.navigation_rounded, 'Track Your Driver Live',
      'Watch your driver arrive on the map, share your trip, and ride with peace of mind.'),
  _Slide(Icons.account_balance_wallet_rounded, Icons.check_circle_rounded, 'Pay Easily',
      'Cash, transfer, card or your Minna Ride wallet. Always in Naira, no surprises.'),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;

  Future<void> _finish() async {
    await context.read<AppState>().completeOnboarding();
    if (mounted) Navigator.pushReplacementNamed(context, Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finish,
                child: const Text('Skip', style: TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w700)),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _page,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 28 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active ? AppColors.green : AppColors.grey200,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: ElevatedButton(
                onPressed: last
                    ? _finish
                    : () => _page.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic),
                child: Text(last ? 'Get Started' : 'Next'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: SizedBox(
              width: 260,
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 260,
                    height: 260,
                    decoration: const BoxDecoration(color: AppColors.greenLight, shape: BoxShape.circle),
                  ),
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: AppColors.green.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 14))],
                    ),
                    child: Icon(slide.icon, size: 92, color: Colors.white),
                  ),
                  Positioned(
                    right: 28,
                    top: 36,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.black,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child: Icon(slide.badge, color: Colors.white, size: 26),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 48),
          Text(slide.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
          const SizedBox(height: 14),
          Text(slide.body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.5, color: AppColors.grey600)),
        ],
      ),
    );
  }
}
