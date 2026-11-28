import 'dart:math' as math;
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main_navigation_screen.dart';
import '../services/notification_service.dart';

class _WelcomePage {
  const _WelcomePage({required this.title, required this.body});

  final String title;
  final String body;
}

const List<_WelcomePage> _kPages = [
  _WelcomePage(
    title: 'Your sanctuary goes with you',
    body: 'Cella is a quiet companion for campus. Hold help close, know the ground around you, and move without looking over your shoulder.',
  ),
  _WelcomePage(
    title: 'Hold to call for help',
    body: 'Press the SOS button for two seconds. Campus security receives your live location, and you can choose a siren if you want to be heard.',
  ),
  _WelcomePage(
    title: 'See the campus as you walk',
    body: 'The map marks monitored zones as you enter them. If you stop moving inside one, Cella checks that you are safe.',
  ),
  _WelcomePage(
    title: 'Stay reachable',
    body: 'Location and notifications let Cella warn you at a zone boundary and reach you when help is on the way.',
  ),
];

const Color _kNavy = Color(0xFF1E293B);
const Color _kRoyal = Color(0xFF2563EB);
const Color _kCrimson = Color(0xFFDC2626);

/// Four-page welcome shown once after the first sign-in.
///
/// [isPreview] opens the same screens from the profile tab without saving
/// onboarding progress or replacing the signed-in session.
class OnboardingWelcomeScreen extends StatefulWidget {
  const OnboardingWelcomeScreen({super.key, this.isPreview = false});

  final bool isPreview;

  @override
  State<OnboardingWelcomeScreen> createState() =>
      _OnboardingWelcomeScreenState();
}

class _OnboardingWelcomeScreenState extends State<OnboardingWelcomeScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _motion;
  double _page = 0;
  bool _entering = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _pageController.addListener(() {
      final next = _pageController.page ?? 0;
      if (next == _page) return;
      setState(() => _page = next);
    });
  }

  @override
  void dispose() {
    _motion.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _skipToLastPage() {
    if (widget.isPreview) {
      Navigator.of(context).pop();
      return;
    }
    _pageController.animateToPage(
      _kPages.length - 1,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _enterCella() async {
    if (_entering) return;
    if (widget.isPreview) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _entering = true);
    try {
      await Geolocator.requestPermission();
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (_) {}
    try {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {}

    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser!.id;
      await supabase
          .from('profiles')
          .update({'has_seen_onboarding': true})
          .eq('id', userId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _entering = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save your welcome progress.'),
          ),
        );
      return;
    }
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const MainNavigationScreen(isFirstTimeBoot: true),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : const Color(0xFF2D3748);
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Positioned(
            left: -size.width * 0.25 - (_page * 42),
            top: -40 + (_page * 14),
            child: Transform.rotate(
              angle: -_page * 0.045,
              child: Opacity(
                opacity: 0.06,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
                  child: Image.asset(
                    'assets/starry_outlines.png',
                    width: size.width * 1.7,
                    height: size.height * 1.25,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
          PageView.builder(
            controller: _pageController,
            itemCount: _kPages.length,
            onPageChanged: (_) => HapticFeedback.lightImpact(),
            itemBuilder: (context, index) {
              final page = _kPages[index];
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 72),
                  child: Column(
                    children: [
                      const SizedBox(height: 44),
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            child: SizedBox(
                              width: 280,
                              height: 250,
                              child: _heroFor(index, isDark),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: ink.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  page.title,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 28,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  page.body,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 15,
                                    height: 1.55,
                                    fontWeight: FontWeight.w400,
                                    color: isDark
                                        ? Colors.white70
                                        : const Color(0xFF4A5568),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (index == _kPages.length - 1) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: _entering ? null : _enterCella,
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: isDark
                                  ? Colors.white
                                  : const Color(0xFF2D3748),
                              foregroundColor: isDark
                                  ? const Color(0xFF2D3748)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Text(
                              _entering ? 'One moment' : 'Enter Cella',
                              style: GoogleFonts.montserrat(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          if (_page < 2.98)
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: IgnorePointer(
                  ignoring: _page > 2.4,
                  child: Opacity(
                    opacity: (3 - _page).clamp(0.0, 1.0),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12, top: 4),
                      child: TextButton(
                        onPressed: _skipToLastPage,
                        child: Text(
                          'Skip',
                          style: GoogleFonts.montserrat(
                            color: isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF334155),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Center(
                  child: SmoothPageIndicator(
                    controller: _pageController,
                    count: _kPages.length,
                    effect: ExpandingDotsEffect(
                      expansionFactor: 3,
                      dotHeight: 8,
                      dotWidth: 8,
                      spacing: 8,
                      activeDotColor: ink,
                      dotColor: Colors.grey.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroFor(int index, bool isDark) {
    switch (index) {
      case 0:
        return _SanctuaryHero(motion: _motion);
      case 1:
        return _SosHoldHero(motion: _motion);
      case 2:
        return _CampusWalkHero(isDark: isDark);
      default:
        return _ReachableHero(isDark: isDark);
    }
  }
}

class _SanctuaryHero extends StatelessWidget {
  const _SanctuaryHero({required this.motion});

  final Animation<double> motion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: (context, _) {
        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(280, 250),
              painter: _SonarPainter(motion.value),
            ),
            Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kNavy,
                border: Border.all(color: _kRoyal, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: _kRoyal.withValues(alpha: 0.38),
                    blurRadius: 32,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: Colors.white,
                size: 58,
              ),
            ),
            const Positioned(
              top: 22,
              right: 6,
              child: _MicroBadge(
                icon: Icons.location_on_outlined,
                label: 'Campus',
              ),
            ),
            const Positioned(
              left: 0,
              bottom: 42,
              child: _MicroBadge(icon: Icons.shield_outlined, label: 'Safe'),
            ),
          ],
        );
      },
    );
  }
}

class _SonarPainter extends CustomPainter {
  const _SonarPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final fill = Paint()..color = _kRoyal.withValues(alpha: 0.06);
    canvas.drawCircle(center, 108, fill);
    for (var i = 0; i < 4; i++) {
      final phase = (t + i / 4) % 1;
      final radius = 46 + phase * 78;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _kRoyal.withValues(alpha: (1 - phase) * 0.5);
      canvas.drawCircle(center, radius, ring);
    }
  }

  @override
  bool shouldRepaint(covariant _SonarPainter oldDelegate) => oldDelegate.t != t;
}

class _MicroBadge extends StatelessWidget {
  const _MicroBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _kNavy,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kRoyal.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF93C5FD)),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.montserrat(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SosHoldHero extends StatelessWidget {
  const _SosHoldHero({required this.motion});

  final Animation<double> motion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: (context, _) {
        final progress = 0.7 + 0.14 * math.sin(motion.value * math.pi * 2);
        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(280, 250),
              painter: _SirenWavePainter(motion.value),
            ),
            SizedBox(
              width: 188,
              height: 188,
              child: CustomPaint(painter: _HoldRingPainter(progress)),
            ),
            Container(
              width: 112,
              height: 112,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_kCrimson, Color(0xFF7F1D1D), _kNavy],
                ),
                boxShadow: [
                  BoxShadow(
                    color: _kCrimson.withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Text(
                'SOS',
                style: GoogleFonts.montserrat(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _kNavy,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  'Hold 2s',
                  style: GoogleFonts.montserrat(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  const _HoldRingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = _kNavy.withValues(alpha: 0.16),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      progress * math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..color = _kCrimson,
    );
  }

  @override
  bool shouldRepaint(covariant _HoldRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _SirenWavePainter extends CustomPainter {
  const _SirenWavePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 6);
    for (var i = 0; i < 3; i++) {
      final pulse = math.sin((t + i * 0.18) * math.pi * 2);
      final radius = 78 + i * 16 + pulse * 4;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = _kRoyal.withValues(alpha: 0.28 - i * 0.07);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        math.pi * 0.7,
        math.pi * 0.6,
        false,
        paint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi * 0.3,
        math.pi * 0.6,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SirenWavePainter oldDelegate) =>
      oldDelegate.t != t;
}

class _CampusWalkHero extends StatelessWidget {
  const _CampusWalkHero({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 236,
        height: 196,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _kNavy.withValues(alpha: isDark ? 0.5 : 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: _kNavy.withValues(alpha: 0.16),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              CustomPaint(
                size: const Size(236, 196),
                painter: _CampusMapPainter(isDark: isDark),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _kRoyal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _kRoyal.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    'Zone Monitored',
                    style: GoogleFonts.montserrat(
                      color: _kRoyal,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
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

class _CampusMapPainter extends CustomPainter {
  const _CampusMapPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = (isDark ? Colors.white : _kNavy).withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var x = 18.0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 18.0; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final center = Offset(size.width * 0.58, size.height * 0.52);
    canvas.drawCircle(
      center,
      48,
      Paint()..color = _kRoyal.withValues(alpha: 0.16),
    );
    canvas.drawCircle(
      center,
      48,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _kRoyal.withValues(alpha: 0.75),
    );

    final path = Path()
      ..moveTo(26, size.height - 30)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.78,
        center.dx,
        center.dy,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = _kRoyal,
    );
    canvas.drawCircle(
      center,
      13,
      Paint()..color = _kRoyal.withValues(alpha: 0.28),
    );
    canvas.drawCircle(center, 6, Paint()..color = _kRoyal);
    canvas.drawCircle(center, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CampusMapPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _ReachableHero extends StatelessWidget {
  const _ReachableHero({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 132,
          height: 132,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _kNavy,
            border: Border.all(color: _kRoyal.withValues(alpha: 0.7), width: 3),
            boxShadow: [
              BoxShadow(
                color: _kRoyal.withValues(alpha: 0.32),
                blurRadius: 28,
                spreadRadius: 1,
              ),
            ],
          ),
          child: const Icon(
            Icons.verified_user_rounded,
            color: Colors.white,
            size: 58,
          ),
        ),
        Positioned(
          top: 18,
          left: 0,
          child: _GlassPill(
            isDark: isDark,
            icon: Icons.my_location,
            label: 'Live Location Active',
          ),
        ),
        Positioned(
          right: 0,
          bottom: 22,
          child: _GlassPill(
            isDark: isDark,
            icon: Icons.notifications_active_outlined,
            label: 'Zone Boundary Alert',
          ),
        ),
      ],
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({
    required this.isDark,
    required this.icon,
    required this.label,
  });

  final bool isDark;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.9),
            ),
            boxShadow: [
              BoxShadow(
                color: _kNavy.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: _kRoyal),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.montserrat(
                  color: isDark ? Colors.white : _kNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
