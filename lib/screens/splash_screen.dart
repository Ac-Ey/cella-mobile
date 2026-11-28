import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main_navigation_screen.dart';
import '../services/auth_deep_link.dart';
import '../services/profile_service.dart';
import 'onboarding_welcome_screen.dart';
import 'welcome_screen.dart';

/// Opening screen for Cella. Fades the mark and quote in, then continues
/// into the landing page, or into onboarding versus the tab shell for a
/// saved session.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isVisible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      setState(() => _isVisible = true);
    });
    Future.wait([
      Future.delayed(const Duration(seconds: 3)),
      AuthDeepLink.ready.timeout(const Duration(seconds: 8), onTimeout: () {}),
    ]).then((_) async {
      if (!mounted) return;
      final next = await _nextScreen();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => next),
      );
    });
  }

  /// Signed-out launches open the landing page. A restored session follows
  /// the account flag on `profiles.has_seen_onboarding`.
  Future<Widget> _nextScreen() async {
    try {
      if (Supabase.instance.client.auth.currentSession == null) {
        return const WelcomeScreen();
      }
      final hasSeen = await currentUserHasSeenOnboarding();
      return hasSeen
          ? const MainNavigationScreen()
          : const OnboardingWelcomeScreen();
    } catch (_) {
      if (Supabase.instance.client.auth.currentSession != null) {
        return const OnboardingWelcomeScreen();
      }
      return const WelcomeScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 1500),
          opacity: _isVisible ? 1 : 0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ColorFiltered(
                colorFilter: ColorFilter.mode(
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black,
                  BlendMode.srcIn,
                ),
                child: Image.asset('assets/modern.png', height: 140),
              ),
              const SizedBox(height: 24),
              Text(
                'Cella',
                style: GoogleFonts.montserrat(
                  textStyle: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w300,
                    color: colorScheme.onSurface,
                    letterSpacing: 10.0,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '"Walk fearlessly.\nYour sanctuary goes with you."',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  textStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: colorScheme.onSurface,
                    letterSpacing: 1.5,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
