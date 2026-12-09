import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../main_navigation_screen.dart';
import '../services/campus_identity.dart';
import '../theme.dart';

/// The 4 stages of the onboarding/sign-up flow.
enum _OnboardingStep { reciprocity, customization, signUp, permissions }

const List<String> _kZones = [
  'Main Quad',
  'North Hall',
  'Library',
  'Parking Lot C',
  'Science Block',
  'Student Union',
  'Athletics Complex',
  'Dorm Row',
];

/// A 4-step onboarding and sign-up flow built around behavioral UX
/// principles: reciprocity (deliver value before asking for anything),
/// the IKEA effect (light customization builds investment), the goal
/// gradient effect (a visibly filling progress bar accelerates
/// completion), and loss aversion (framing permissions around what's
/// lost by skipping them).
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  _OnboardingStep _step = _OnboardingStep.reciprocity;

  String _selectedZone = 'Main Quad';
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _contactController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _goTo(_OnboardingStep step) => setState(() => _step = step);

  void _finishOnboarding() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainNavigationScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _step == _OnboardingStep.reciprocity
          ? AppColors.navBar
          : null,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            _OnboardingStep.reciprocity => _ReciprocityView(
              onSignIn: () => _goTo(_OnboardingStep.customization),
              onContinueAnonymously: _finishOnboarding,
            ),
            _OnboardingStep.customization => _CustomizationView(
              selectedZone: _selectedZone,
              onZoneChanged: (zone) => setState(() => _selectedZone = zone),
              contactController: _contactController,
              onNext: () => _goTo(_OnboardingStep.signUp),
            ),
            _OnboardingStep.signUp => _SignUpView(
              emailController: _emailController,
              passwordController: _passwordController,
              obscurePassword: _obscurePassword,
              onToggleObscure: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              onNext: () => _goTo(_OnboardingStep.permissions),
            ),
            _OnboardingStep.permissions => _PermissionsView(
              onEnable: _finishOnboarding,
              onSkip: _finishOnboarding,
            ),
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// View 1 — Reciprocity: show the value of the network before asking anything.
// ---------------------------------------------------------------------------

class _ReciprocityView extends StatelessWidget {
  const _ReciprocityView({
    required this.onSignIn,
    required this.onContinueAnonymously,
  });

  final VoidCallback onSignIn;
  final VoidCallback onContinueAnonymously;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const _BlurredCampusMap(),
        Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: 0.44,
            widthFactor: 1,
            child: _ReciprocitySheet(
              onSignIn: onSignIn,
              onContinueAnonymously: onContinueAnonymously,
            ),
          ),
        ),
      ],
    );
  }
}

/// Stylized, out-of-focus preview of the live campus map — the "value"
/// being reciprocated before the user commits to signing in.
class _BlurredCampusMap extends StatelessWidget {
  const _BlurredCampusMap();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: AppColors.navBar),
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _GridPainter()),
              Positioned(
                top: 90,
                left: 40,
                child: _ZoneGlow(color: const Color(0xFF22C55E), size: 160),
              ),
              Positioned(
                top: 220,
                right: 30,
                child: _ZoneGlow(color: const Color(0xFF22C55E), size: 130),
              ),
              Positioned(
                bottom: 260,
                left: 90,
                child: _ZoneGlow(
                  color: Theme.of(context).colorScheme.primary,
                  size: 120,
                ),
              ),
              Positioned(
                bottom: 200,
                right: 70,
                child: _ZoneGlow(color: AppColors.accentRed, size: 100),
              ),
            ],
          ),
        ),
        // Brand-colored scrim ties the background into the app's identity.
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                kTitanium.withValues(alpha: 0.28),
                const Color(0xFF1A202C).withValues(alpha: 0.2),
                AppColors.navBar.withValues(alpha: 0.55),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Row(
              children: [
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'assets/modern.png',
                    width: 24,
                    height: 24,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Cella',
                  style: GoogleFonts.montserrat(
                    textStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoneGlow extends StatelessWidget {
  const _ZoneGlow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    const spacing = 34.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReciprocitySheet extends StatelessWidget {
  const _ReciprocitySheet({
    required this.onSignIn,
    required this.onContinueAnonymously,
  });

  final VoidCallback onSignIn;
  final VoidCallback onContinueAnonymously;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 30, spreadRadius: 4),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, color: Color(0xFF16A34A), size: 7),
                    SizedBox(width: 6),
                    Text(
                      'LIVE NOW',
                      style: TextStyle(
                        color: Color(0xFF16A34A),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Cella Network Active',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Live monitoring and anonymous reporting are ready.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            _GradientButton(
              label: 'Sign in to activate SOS features',
              onPressed: onSignIn,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: onContinueAnonymously,
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
              ),
              child: const Text(
                'Continue Anonymously',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared chrome for steps 2-4: gradient header + progress bar + scrollable
// body + footer actions.
// ---------------------------------------------------------------------------

class _OnboardingStepScaffold extends StatelessWidget {
  const _OnboardingStepScaffold({
    required this.progress,
    required this.title,
    this.subtitle,
    required this.body,
    required this.footer,
  });

  final double progress;
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: headerDecoration(context),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AnimatedProgressBar(progress: progress),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: TextStyle(
                      color: headerForeground(context),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: headerForeground(context)
                            .withValues(alpha: 0.75),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [body, const SizedBox(height: 28), footer],
            ),
          ),
        ),
      ],
    );
  }
}

/// A progress bar that smoothly animates towards [progress] whenever it
/// changes, giving the goal-gradient "almost there" momentum cue.
class _AnimatedProgressBar extends StatefulWidget {
  const _AnimatedProgressBar({required this.progress});

  final double progress;

  @override
  State<_AnimatedProgressBar> createState() => _AnimatedProgressBarState();
}

class _AnimatedProgressBarState extends State<_AnimatedProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _animation = Tween<double>(
      begin: 0,
      end: widget.progress,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant _AnimatedProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _animation = Tween<double>(begin: _animation.value, end: widget.progress)
          .animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
          );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedBuilder(
          animation: _animation,
          builder: (context, _) {
            return Stack(
              children: [
                Container(
                  height: 6,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: kTitanium.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Container(
                  height: 6,
                  width: constraints.maxWidth * _animation.value.clamp(0, 1),
                  decoration: BoxDecoration(
                    color: kTitanium,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// View 2 — IKEA effect: light customization builds investment in the plan.
// ---------------------------------------------------------------------------

class _CustomizationView extends StatelessWidget {
  const _CustomizationView({
    required this.selectedZone,
    required this.onZoneChanged,
    required this.contactController,
    required this.onNext,
  });

  final String selectedZone;
  final ValueChanged<String> onZoneChanged;
  final TextEditingController contactController;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return _OnboardingStepScaffold(
      progress: 0.3,
      title: 'Customize Your Safety Plan',
      subtitle: 'A few quick details help us tailor your alerts.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FieldLabel('Primary Campus Zone'),
          const SizedBox(height: 8),
          _FieldShell(
            child: DropdownButtonHideUnderline(
              child: DropdownButtonFormField<String>(
                initialValue: selectedZone,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 14),
                ),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                items: [
                  for (final zone in _kZones)
                    DropdownMenuItem(value: zone, child: Text(zone)),
                ],
                onChanged: (value) {
                  if (value != null) onZoneChanged(value);
                },
              ),
            ),
          ),
          const SizedBox(height: 22),
          const _FieldLabel('Emergency Contact Name'),
          const SizedBox(height: 8),
          _FieldShell(
            child: TextField(
              controller: contactController,
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: 'e.g., Roommate or Parent',
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14.5,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ],
      ),
      footer: _GradientButton(label: 'Next Step', onPressed: onNext),
    );
  }
}

// ---------------------------------------------------------------------------
// View 3 — Goal gradient sign-up: the bar is visibly close to full.
// ---------------------------------------------------------------------------

class _SignUpView extends StatefulWidget {
  const _SignUpView({
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.onNext,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final VoidCallback onNext;

  @override
  State<_SignUpView> createState() => _SignUpViewState();
}

class _SignUpViewState extends State<_SignUpView> {
  final TextEditingController _campusIdController = TextEditingController();
  String _role = 'student';

  bool get _isStaff => _role == 'staff';

  @override
  void initState() {
    super.initState();
    widget.emailController.addListener(_syncRoleFromEmail);
  }

  @override
  void dispose() {
    widget.emailController.removeListener(_syncRoleFromEmail);
    _campusIdController.dispose();
    super.dispose();
  }

  void _syncRoleFromEmail() {
    final email = widget.emailController.text.trim();
    final String? next = isStudentCampusEmail(email)
        ? 'student'
        : isStaffCampusEmail(email)
        ? 'staff'
        : null;
    if (next == null || next == _role || !mounted) return;
    setState(() => _role = next);
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = _isStaff;
    return _OnboardingStepScaffold(
      progress: 0.7,
      title: 'Secure Your Account',
      subtitle: "You're almost done setting up your safety plan.",
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FieldLabel('I am a'),
          const SizedBox(height: 8),
          _OnboardingRoleToggle(
            role: _role,
            onChanged: (role) => setState(() => _role = role),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              _FieldLabel(isStaff ? 'Staff Email' : 'Student Email'),
              const SizedBox(width: 6),
              Text(
                isStaff ? '(@uitm.edu.my)' : '(@student.uitm.edu.my)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _FieldShell(
            child: TextField(
              controller: widget.emailController,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: isStaff
                    ? 'yourname@uitm.edu.my'
                    : 'yourname@student.uitm.edu.my',
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          _FieldLabel(isStaff ? 'Staff ID' : 'Student ID'),
          const SizedBox(height: 8),
          _FieldShell(
            child: TextField(
              key: ValueKey(_role),
              controller: _campusIdController,
              keyboardType: isStaff ? TextInputType.text : TextInputType.number,
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: isStaff ? 'e.g., 123456' : 'e.g., 2026123456',
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const _FieldLabel('Password'),
          const SizedBox(height: 8),
          _FieldShell(
            child: TextField(
              controller: widget.passwordController,
              obscureText: widget.obscurePassword,
              style: const TextStyle(fontSize: 14.5),
              decoration: InputDecoration(
                hintText: 'At least 8 characters',
                hintStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                suffixIcon: IconButton(
                  onPressed: widget.onToggleObscure,
                  icon: Icon(
                    widget.obscurePassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      footer: _GradientButton(
        label: 'Save My Safety Plan',
        onPressed: widget.onNext,
      ),
    );
  }
}

class _OnboardingRoleToggle extends StatelessWidget {
  const _OnboardingRoleToggle({required this.role, required this.onChanged});

  final String role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          for (final entry in const {
            'student': 'Student',
            'staff': 'Staff',
          }.entries) ...[
            if (entry.key == 'staff') const SizedBox(width: 4),
            Expanded(
              child: Material(
                color: role == entry.key
                    ? AppColors.primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => onChanged(entry.key),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: role == entry.key
                            ? Colors.white
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// View 4 — Loss aversion: frame permissions around what's lost by skipping.
// ---------------------------------------------------------------------------

class _PermissionsView extends StatelessWidget {
  const _PermissionsView({required this.onEnable, required this.onSkip});

  final VoidCallback onEnable;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return _OnboardingStepScaffold(
      progress: 0.9,
      title: "Don't miss critical campus lockdowns.",
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 108,
              height: 108,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accentRed.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentRed.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.accentRed,
                  size: 36,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Without location access and push notifications, campus '
            "security won't know where to find you in an emergency, and "
            'you will miss live hazard alerts.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PrimaryButton(
            label: 'Enable Critical Alerts',
            color: kTitanium,
            onPressed: onEnable,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            child: const Text(
              'I accept the risks, skip for now',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared form + button primitives.
// ---------------------------------------------------------------------------

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
    );
  }
}

class _FieldShell extends StatelessWidget {
  const _FieldShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: child,
    );
  }
}

/// Solid full-width action button.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: kTitanium, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width button filled with the brand gradient, used for the primary
/// call-to-action on each onboarding step.
class _GradientButton extends StatelessWidget {
  const _GradientButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: kTitanium,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: kTitanium, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: kTitanium.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
