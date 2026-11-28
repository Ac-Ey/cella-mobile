import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/report_screen.dart';
import 'screens/session_screen.dart';
import 'theme.dart';

/// Hosts the 4 main tabs of the app behind a custom floating,
/// rounded bottom navigation bar.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key, this.isFirstTimeBoot = false});

  /// True only when this shell was opened by finishing the welcome flow.
  final bool isFirstTimeBoot;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;
  int _tourGeneration = 0;
  TutorialCoachMark? _activeTour;

  final GlobalKey keySOSButton = GlobalKey();
  final GlobalKey keyQuickActions = GlobalKey();
  final GlobalKey keySystemStatus = GlobalKey();
  final GlobalKey keyNotifications = GlobalKey();
  final GlobalKey keyMapGeofence = GlobalKey();
  final GlobalKey keyReportGrid = GlobalKey();
  final GlobalKey keyReportAnonymity = GlobalKey();
  final GlobalKey keyPreferences = GlobalKey();
  VoidCallback? _revealReportSubmission;

  static const int _kLastTourStep = 7;
  static const EdgeInsets _kTopBriefingPadding = EdgeInsets.symmetric(
    horizontal: 20,
    vertical: 10,
  );

  late final List<Widget> _screens = [
    HomeScreen(
      sosKey: keySOSButton,
      quickActionsKey: keyQuickActions,
      systemStatusKey: keySystemStatus,
      notificationsKey: keyNotifications,
      onOpenReport: () => _onTabSelected(2),
    ),
    MapScreen(geofenceKey: keyMapGeofence),
    ReportScreen(
      categoriesKey: keyReportGrid,
      anonymityKey: keyReportAnonymity,
      onExitToHome: () => _onTabSelected(0),
      onRegisterReveal: (reveal) => _revealReportSubmission = reveal,
    ),
    SessionScreen(
      preferencesKey: keyPreferences,
      onReplayTour: initializeHudTour,
      onOpenReport: () => _onTabSelected(2),
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (!widget.isFirstTimeBoot) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      initializeHudTour();
    });
  }

  Future<void> _scrollTargetIntoView(int step) async {
    final targetContext = _keyForStep(step).currentContext;
    if (targetContext == null) return;
    try {
      await Scrollable.ensureVisible(
        targetContext,
        alignment: _scrollAlignment(step),
        duration: const Duration(milliseconds: 250),
      );
    } catch (_) {}
  }

  /// Dashboard, then Map, Report, and Session.
  void initializeHudTour() {
    _tourGeneration++;
    _activeTour?.finish();
    _activeTour = null;
    _showTourStep(0, _tourGeneration);
  }

  int _tabForStep(int step) {
    return switch (step) {
      0 || 1 || 2 || 3 => 0,
      4 => 1,
      5 || 6 => 2,
      _ => 3,
    };
  }

  GlobalKey _keyForStep(int step) {
    return switch (step) {
      0 => keySOSButton,
      1 => keyQuickActions,
      2 => keySystemStatus,
      3 => keyNotifications,
      4 => keyMapGeofence,
      5 => keyReportGrid,
      6 => keyReportAnonymity,
      _ => keyPreferences,
    };
  }

  double _scrollAlignment(int step) {
    return switch (step) {
      0 => 0.05,
      1 => 0.12,
      2 => 0.35,
      3 => 0.5,
      6 => 0.45,
      7 => 0.5,
      _ => 0.2,
    };
  }

  void _showTourStep(int step, int generation) {
    if (!mounted || generation != _tourGeneration) return;
    setState(() => _currentIndex = _tabForStep(step));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted || generation != _tourGeneration) return;
      await _presentTourStep(step, generation);
    });
  }

  Future<void> _presentTourStep(int step, int generation) async {
    if (step == 6) {
      _revealReportSubmission?.call();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || generation != _tourGeneration) return;
    }
    await _scrollTargetIntoView(step);
    if (!mounted || generation != _tourGeneration) return;

    var advancing = false;

    Future<void> advance() async {
      if (advancing ||
          step >= _kLastTourStep ||
          generation != _tourGeneration) {
        return;
      }
      advancing = true;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted || generation != _tourGeneration) return;
      setState(() => _currentIndex = _tabForStep(step + 1));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || generation != _tourGeneration) return;
      await _presentTourStep(step + 1, generation);
    }

    final mark = TutorialCoachMark(
      targets: [_tourTarget(step)],
      colorShadow: Colors.black,
      opacityShadow: 0.92,
      hideSkip: false,
      textSkip: 'CLOSE',
      alignSkip: Alignment.topRight,
      textStyleSkip: GoogleFonts.rajdhani(
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
      pulseEnable: true,
      unFocusAnimationDuration: const Duration(milliseconds: 200),
      onClickTarget: (_) => advance(),
      onClickOverlay: (_) => advance(),
      onFinish: advance,
      onSkip: () {
        _tourGeneration++;
        return true;
      },
    );
    _activeTour = mark;
    mark.show(context: context);
  }

  TargetFocus _tourTarget(int step) {
    return switch (step) {
      0 => _focus(
        identify: 'sos',
        key: keySOSButton,
        accent: Colors.greenAccent,
        align: ContentAlign.bottom,
        header: 'COMMAND CONTROLS // IMMEDIATE DISPATCH',
        body: 'Use Quick Call, Safe Walk, or Hold the trigger to alert patrols instantly.',
      ),
      1 => _focus(
        identify: 'quick_actions',
        key: keyQuickActions,
        accent: Colors.blueAccent,
        align: ContentAlign.bottom,
        header: 'QUICK DEPLOYMENT // TACTICAL COMM',
        body: 'Tap to instantly bridge communication with Campus Security, request a Safe Walk escort, or access Peer Help.',
      ),
      2 => _focus(
        identify: 'system_status',
        key: keySystemStatus,
        accent: Colors.amberAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'LIVE TELEMETRY // CAMPUS NETWORK',
        body: 'Monitor active patrol units, open reports, and real-time security alerts across the campus grid.',
      ),
      3 => _focus(
        identify: 'notifications',
        key: keyNotifications,
        accent: Colors.orangeAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'CAMPUS COMM-LINK // LIVE NOTIFICATIONS',
        body: 'Receive real-time security broadcasts, maintenance updates, and active threat alerts directly from the Command Center.',
      ),
      4 => _focus(
        identify: 'geofence',
        key: keyMapGeofence,
        accent: Colors.cyanAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'PROXIMITY MAP // SPATIAL TRACKING',
        body: 'You are within the active UiTM Perlis geofence. Use this module to drop spatial pins for physical hazards.',
      ),
      5 => _focus(
        identify: 'report',
        key: keyReportGrid,
        accent: Colors.redAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'REPORT DISPATCH // ANONYMOUS ALERTS',
        body: 'Tap to flag a specific threat. End-to-end encryption masks your digital signature.',
      ),
      6 => _focus(
        identify: 'anonymity',
        key: keyReportAnonymity,
        accent: Colors.deepPurpleAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'ENCRYPTION PROTOCOL // IDENTITY MASKING',
        body: 'Toggle anonymity to scrub your student ID and IP address from the payload before dispatching the report.',
      ),
      _ => _focus(
        identify: 'preferences',
        key: keyPreferences,
        accent: Colors.amberAccent,
        align: ContentAlign.top,
        contentPadding: _kTopBriefingPadding,
        header: 'SYSTEM CALIBRATION // PREFERENCES',
        body: 'Adjust Dark Mode and Location Services to fine-tune active campus tracking.',
      ),
    };
  }

  TargetFocus _focus({
    required String identify,
    required GlobalKey key,
    required Color accent,
    required ContentAlign align,
    required String header,
    required String body,
    EdgeInsets? contentPadding,
  }) {
    final tooltipPadding =
        contentPadding ??
        const EdgeInsets.symmetric(horizontal: 24, vertical: 12);
    return TargetFocus(
      identify: identify,
      keyTarget: key,
      shape: ShapeLightFocus.RRect,
      radius: 20,
      borderSide: BorderSide(color: accent.withValues(alpha: 0.5), width: 2.5),
      enableOverlayTab: true,
      enableTargetTab: true,
      paddingFocus: 8,
      contents: [
        TargetContent(
          align: align,
          padding: EdgeInsets.zero,
          builder: (context, controller) {
            return Padding(
              padding: tooltipPadding,
              child: GestureDetector(
                onTap: controller.next,
                child: _HudReadout(header: header, body: body, accent: accent),
              ),
            );
          },
        ),
      ],
    );
  }

  void _onTabSelected(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex != 2,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _currentIndex != 2) return;
        _onTabSelected(0);
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(index: _currentIndex, children: _screens),
        bottomNavigationBar: FloatingNavBar(
          currentIndex: _currentIndex,
          onTap: _onTabSelected,
        ),
      ),
    );
  }
}

/// A rounded, floating bottom navigation bar with a dark navy background.
///
/// It hovers slightly above the bottom edge of the screen, similar to
/// modern floating tab bar patterns.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<_NavItemData> _items = [
    _NavItemData(icon: Icons.home_rounded, label: 'Home'),
    _NavItemData(icon: Icons.map_rounded, label: 'Map'),
    _NavItemData(
      icon: Icons.warning_amber_rounded,
      label: 'Report',
      showBadge: true,
    ),
    _NavItemData(icon: Icons.shield_rounded, label: 'Session'),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.navBar),
            border: Border.all(color: kTitanium.withValues(alpha: 0.45)),
            boxShadow: [
              BoxShadow(
                color: kTitanium.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (int i = 0; i < _items.length; i++)
                _NavBarItem(
                  data: _items[i],
                  selected: i == currentIndex,
                  onTap: () => onTap(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudReadout extends StatelessWidget {
  const _HudReadout({
    required this.header,
    required this.body,
    required this.accent,
  });

  final String header;
  final String body;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  border: Border.all(color: Colors.white30, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      header,
                      style: GoogleFonts.rajdhani(
                        textStyle: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      body,
                      style: GoogleFonts.rajdhani(
                        textStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(top: 0, left: 0, child: _HudCrosshair(accent: accent)),
        Positioned(top: 0, right: 0, child: _HudCrosshair(accent: accent)),
        Positioned(bottom: 0, left: 0, child: _HudCrosshair(accent: accent)),
        Positioned(bottom: 0, right: 0, child: _HudCrosshair(accent: accent)),
      ],
    );
  }
}

class _HudCrosshair extends StatelessWidget {
  const _HudCrosshair({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Text(
      '+',
      style: GoogleFonts.rajdhani(
        textStyle: TextStyle(
          color: accent,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.icon,
    required this.label,
    this.showBadge = false,
  });

  final IconData icon;
  final String label;
  final bool showBadge;
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.data,
    required this.selected,
    required this.onTap,
  });

  final _NavItemData data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.navBar),
        splashColor: Colors.white.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? kTitanium.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Icon(
                    data.icon,
                    color: selected ? kTitanium : AppColors.navUnselected,
                    size: 22,
                  ),
                  if (selected)
                    const Positioned(
                      bottom: -4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: kTitanium,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox(width: 5, height: 5),
                      ),
                    ),
                  if (data.showBadge)
                    Positioned(
                      top: -2,
                      right: -6,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.accentRed,
                          shape: BoxShape.circle,
                          border: Border.all(color: kTitanium, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                data.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected
                      ? Theme.of(context).colorScheme.onSurface
                      : AppColors.navUnselected,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
