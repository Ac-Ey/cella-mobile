import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main_navigation_screen.dart';
import '../services/auth_deep_link.dart';
import '../services/campus_identity.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import 'login_screen.dart';
import 'onboarding_welcome_screen.dart';

/// Registration screen. Creates a Supabase Auth user, then writes the
/// profile row (name, student or staff ID, and role) for that user.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.role = 'student'});

  /// Account role chosen before this form, `student` or `staff`.
  final String role;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _campusIdController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _isLoading = false;
  late String _role;

  static final RegExp _passwordLetter = RegExp(r'[A-Za-z]');
  static final RegExp _passwordNumber = RegExp(r'[0-9]');
  static final RegExp _passwordSpecial = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=]');

  @override
  void initState() {
    super.initState();
    _role = widget.role == 'staff' ? 'staff' : 'student';
    _passwordController.addListener(_onPasswordChanged);
    _emailController.addListener(_onEmailChanged);
  }

  bool get _isStaff => _role == 'staff';

  void _onEmailChanged() {
    final email = _emailController.text.trim();
    final String? next = isStudentCampusEmail(email)
        ? 'student'
        : isStaffCampusEmail(email)
        ? 'staff'
        : null;
    if (next == null || next == _role || !mounted) return;
    setState(() => _role = next);
  }

  void _onPasswordChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _emailController.removeListener(_onEmailChanged);
    _fullNameController.dispose();
    _campusIdController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _passwordRequirementMessage(String password) {
    if (password.length < 8) return 'Use at least 8 characters.';
    if (!_passwordLetter.hasMatch(password)) {
      return 'Include at least one letter.';
    }
    if (!_passwordNumber.hasMatch(password)) {
      return 'Include at least one number.';
    }
    if (!_passwordSpecial.hasMatch(password)) {
      return 'Include at least one special character.';
    }
    return null;
  }

  Future<void> _register() async {
    if (_isLoading) return;

    final fullName = _fullNameController.text.trim();
    final campusId = _campusIdController.text.trim();
    final isStaff = _isStaff;
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (!_formKey.currentState!.validate()) return;

    final passwordError = _passwordRequirementMessage(password);
    if (passwordError != null) return;

    if (fullName.isEmpty ||
        campusId.isEmpty ||
        phone.isEmpty ||
        email.isEmpty ||
        password.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Please fill in every field.')),
        );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final AuthResponse res = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: kAuthRedirectUrl,
        data: {
          'full_name': fullName,
          'student_id': isStaff ? '' : campusId,
          'staff_id': isStaff ? campusId : '',
          'phone_number': phone,
          'role': _role,
        },
      );

      if (res.user != null) {
        try {
          await _saveProfile(
            userId: res.user!.id,
            fullName: fullName,
            campusId: campusId,
            phone: phone,
          );
        } catch (e) {
          if (res.session != null) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            final isDuplicateId = e is PostgrestException && e.code == '23505';
            final idLabel = isStaff ? 'Staff ID' : 'Student ID';
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  backgroundColor: isDuplicateId ? Colors.red : null,
                  content: Text(
                    isDuplicateId
                        ? 'This $idLabel is already registered to another account.'
                        : 'Failed to save profile.',
                  ),
                ),
              );
            return;
          }
        }
      }

      if (res.session == null) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Check Your Email'),
              content: Text(
                'We sent a confirmation link to $email. Open it on this phone and Cella will verify your account.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _fullNameController.clear();
                    _campusIdController.clear();
                    _phoneController.clear();
                    _emailController.clear();
                    _passwordController.clear();
                    Navigator.of(dialogContext).pop();
                    if (!context.mounted) return;
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => const LoginScreen(),
                        ),
                      );
                    }
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
        return;
      }

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Account created successfully!')),
        );

      final hasSeenOnboarding = await currentUserHasSeenOnboarding();
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (context) => hasSeenOnboarding
              ? const MainNavigationScreen()
              : const OnboardingWelcomeScreen(),
        ),
        (Route<dynamic> route) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _saveProfile({
    required String userId,
    required String fullName,
    required String campusId,
    required String phone,
  }) async {
    final isStaff = _isStaff;
    final row = <String, dynamic>{
      'id': userId,
      'full_name': fullName,
      'phone_number': phone,
      'role': _role,
      'student_id': isStaff ? null : campusId,
      'staff_id': isStaff ? campusId : null,
    };
    try {
      await Supabase.instance.client.from('profiles').upsert(row);
    } on PostgrestException catch (error) {
      if (!error.message.toLowerCase().contains('staff_id')) rethrow;
      row.remove('staff_id');
      if (isStaff) row['student_id'] = campusId;
      await Supabase.instance.client.from('profiles').upsert(row);
    }
  }

  String? _validateCampusEmail(String? value) {
    final email = value?.trim().toLowerCase() ?? '';
    if (_isStaff) {
      if (!isStaffCampusEmail(email)) {
        return 'Enter a staff email ending with @uitm.edu.my.';
      }
      return null;
    }
    if (!isStudentCampusEmail(email)) {
      return 'Enter a student email ending with @student.uitm.edu.my.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = _isStaff;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SignupHeader(
              title: isStaff
                  ? 'Create Staff Account'
                  : 'Create Student Account',
              onBack: () => Navigator.of(context).pop(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _FieldLabel('I am a'),
                    const SizedBox(height: 8),
                    _RoleToggle(
                      role: _role,
                      onChanged: (role) => setState(() => _role = role),
                    ),
                    const SizedBox(height: 20),
                    const _FieldLabel('Full Name'),
                    const SizedBox(height: 8),
                    _FieldShell(
                      child: TextField(
                        controller: _fullNameController,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'e.g., Marco Polo',
                          hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                    const SizedBox(height: 20),
                    _FieldLabel(isStaff ? 'Staff ID' : 'Student ID'),
                    const SizedBox(height: 8),
                    _FieldShell(
                      child: TextField(
                        key: ValueKey(_role),
                        controller: _campusIdController,
                        keyboardType: isStaff
                            ? TextInputType.text
                            : TextInputType.number,
                        style: const TextStyle(fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: isStaff
                              ? 'e.g., 123456'
                              : 'e.g., 2026123456',
                          hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                    const SizedBox(height: 20),
                    const _FieldLabel('Phone Number'),
                    const SizedBox(height: 8),
                    _FieldShell(
                      child: TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(fontSize: 14.5),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Phone number is required.';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          hintText: 'e.g., 0123456789',
                          hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                    const SizedBox(height: 20),
                    _FieldLabel(isStaff ? 'Staff Email' : 'Student Email'),
                    const SizedBox(height: 8),
                    _FieldShell(
                      child: TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        style: const TextStyle(fontSize: 14.5),
                        validator: _validateCampusEmail,
                        decoration: InputDecoration(
                          hintText: isStaff
                              ? 'yourname@uitm.edu.my'
                              : 'yourname@student.uitm.edu.my',
                          hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                    const SizedBox(height: 20),
                    const _FieldLabel('Password'),
                    const SizedBox(height: 8),
                    _FieldShell(
                      child: TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: const TextStyle(fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'Letters, numbers, and a symbol',
                          hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PasswordStrength(
                      password: _passwordController.text,
                      hasLetter: _passwordLetter.hasMatch(
                        _passwordController.text,
                      ),
                      hasNumber: _passwordNumber.hasMatch(
                        _passwordController.text,
                      ),
                      hasSpecial: _passwordSpecial.hasMatch(
                        _passwordController.text,
                      ),
                      message: _passwordRequirementMessage(
                        _passwordController.text,
                      ),
                    ),
                    const SizedBox(height: 28),
                    _GradientButton(
                      label: 'Register',
                      isLoading: _isLoading,
                      onPressed:
                          _isLoading ||
                              _passwordRequirementMessage(
                                    _passwordController.text,
                                  ) !=
                                  null
                          ? null
                          : _register,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                      child: const Text(
                        'Already have an account? Sign In',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gradient banner shared with the login screen, with a back button since
/// this screen is always reached by pushing on top of the login screen.
class _SignupHeader extends StatelessWidget {
  const _SignupHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final ink = headerForeground(context);
    return Container(
      width: double.infinity,
      decoration: headerDecoration(context),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kTitanium.withValues(alpha: 0.12),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: Icon(Icons.arrow_back_rounded, color: ink),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      title,
                      style: TextStyle(
                        color: ink,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Join the campus safety network in a few steps.',
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.75),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared form + button primitives (kept local to auth screens).
// ---------------------------------------------------------------------------

class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({
    required this.password,
    required this.hasLetter,
    required this.hasNumber,
    required this.hasSpecial,
    required this.message,
  });

  final String password;
  final bool hasLetter;
  final bool hasNumber;
  final bool hasSpecial;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final longEnough = password.length >= 8;
    final score = [
      longEnough,
      hasLetter,
      hasNumber,
      hasSpecial,
    ].where((met) => met).length;
    final color = switch (score) {
      1 => const Color(0xFFEF4444),
      2 => const Color(0xFFF59E0B),
      3 => const Color(0xFF14B8A6),
      4 => const Color(0xFF10B981),
      _ => Theme.of(context).colorScheme.outlineVariant,
    };
    final label = switch (score) {
      1 => 'Weak',
      2 => 'Fair',
      3 => 'Good',
      4 => 'Strong',
      _ => 'Weak',
    };
    final track = Theme.of(context).dividerColor;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  for (var segment = 0; segment < 4; segment++) ...[
                    if (segment > 0) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        height: 6,
                        decoration: BoxDecoration(
                          color: segment < score ? color : track,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 280),
              style: TextStyle(
                color: score == 0 ? muted : color,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
              child: Text(label),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _RequirementChip(label: '8+ chars', met: longEnough),
            _RequirementChip(label: 'Letters', met: hasLetter),
            _RequirementChip(label: 'Numbers', met: hasNumber),
            _RequirementChip(label: 'Special char', met: hasSpecial),
          ],
        ),
        if (message != null && password.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            message!,
            style: const TextStyle(
              color: Color(0xFFEF4444),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _RequirementChip extends StatelessWidget {
  const _RequirementChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF10B981);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: met ? emerald.withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: met ? emerald : Theme.of(context).dividerColor,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              met ? Icons.check_rounded : Icons.circle_outlined,
              key: ValueKey(met),
              size: 14,
              color: met ? emerald : muted,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: met ? const Color(0xFF059669) : muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleToggle extends StatelessWidget {
  const _RoleToggle({required this.role, required this.onChanged});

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
          _segment(context, value: 'student', label: 'Student'),
          const SizedBox(width: 4),
          _segment(context, value: 'staff', label: 'Staff'),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required String value,
    required String label,
  }) {
    final selected = role == value;
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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

/// Full-width button filled with the brand gradient, with an inline loading
/// spinner so the user knows the auth request is in flight.
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null && !isLoading;
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Material(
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
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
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
      ),
    );
  }
}
