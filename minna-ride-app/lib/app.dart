import 'package:flutter/material.dart';

import 'config/theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/otp_screen.dart';
import 'screens/auth/profile_setup_screen.dart';
import 'screens/driver/driver_earnings_screen.dart';
import 'screens/driver/driver_home_screen.dart';
import 'screens/history/trip_history_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/wallet_screen.dart';
import 'screens/safety/safety_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/support/help_screen.dart';
import 'screens/support/report_problem_screen.dart';
import 'services/auth_service.dart';

class Routes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const otp = '/otp';
  static const profileSetup = '/profile-setup';
  static const home = '/home';
  static const history = '/history';
  static const wallet = '/wallet';
  static const profile = '/profile';
  static const driver = '/driver';
  static const earnings = '/earnings';
  static const safety = '/safety';
  static const help = '/help';
  static const report = '/report';
}

class MinnaRideApp extends StatelessWidget {
  const MinnaRideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Minna Ride',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: Routes.splash,
      onGenerateRoute: (s) {
        final Widget page = switch (s.name) {
          Routes.onboarding => const OnboardingScreen(),
          Routes.login => const LoginScreen(),
          Routes.otp => OtpScreen(challenge: s.arguments as OtpChallenge),
          Routes.profileSetup => const ProfileSetupScreen(),
          Routes.home => const HomeScreen(),
          Routes.history => const TripHistoryScreen(),
          Routes.wallet => const WalletScreen(),
          Routes.profile => const ProfileScreen(),
          Routes.driver => const DriverHomeScreen(),
          Routes.earnings => const DriverEarningsScreen(),
          Routes.safety => const SafetyScreen(),
          Routes.help => const HelpScreen(),
          Routes.report => ReportProblemScreen(args: s.arguments as ReportArgs? ?? const ReportArgs()),
          _ => const SplashScreen(),
        };
        return PageRouteBuilder(
          settings: s,
          transitionDuration: const Duration(milliseconds: 320),
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (_, anim, _, child) {
            final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}
