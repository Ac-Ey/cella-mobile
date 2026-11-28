import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'register_screen.dart';

/// Role gate shown after Create Account. Continue stays quiet until a
/// card is chosen, then opens registration with that role.
class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String? _selectedRole;

  void _continue() {
    final role = _selectedRole;
    if (role == null) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => RegisterScreen(role: role)));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final sideBySide = width >= 700;
    final hasSelection = _selectedRole != null;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              const SizedBox(height: 12),
              Text(
                'Select Your Role',
                style: GoogleFonts.montserrat(
                  fontSize: width < 360 ? 28 : 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: const Color(0xFFF4F7FB),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select your campus role to verify your UiTM email.',
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: const Color(0xFF9A9A9A),
                ),
              ),
              const SizedBox(height: 28),
              if (sideBySide)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _studentCard()),
                      const SizedBox(width: 16),
                      Expanded(child: _staffCard()),
                    ],
                  ),
                )
              else ...[
                _studentCard(),
                const SizedBox(height: 14),
                _staffCard(),
                const Spacer(),
              ],
              if (sideBySide) const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: hasSelection ? _continue : null,
                  style: ElevatedButton.styleFrom(
                    elevation: hasSelection ? 2 : 0,
                    shadowColor: Colors.black,
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: const Color(0xFF2E2E2E),
                    disabledForegroundColor: const Color(0xFF8D8D8D),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'Continue',
                    style: GoogleFonts.montserrat(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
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

  Widget _studentCard() {
    return _RoleCard(
      role: 'student',
      selectedRole: _selectedRole,
      icon: Icons.school,
      title: 'Student',
      subtitle: 'Report emergencies and access campus safety tools.',
      domain: '@student.uitm.edu.my',
      onTap: () => setState(() => _selectedRole = 'student'),
    );
  }

  Widget _staffCard() {
    return _RoleCard(
      role: 'staff',
      selectedRole: _selectedRole,
      icon: Icons.work_outline,
      title: 'Staff & Faculty',
      subtitle: 'Report emergencies and access campus safety tools.',
      domain: '@uitm.edu.my',
      onTap: () => setState(() => _selectedRole = 'staff'),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.selectedRole,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.domain,
    required this.onTap,
  });

  final String role;
  final String? selectedRole;
  final IconData icon;
  final String title;
  final String subtitle;
  final String domain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = selectedRole == role;
    final faded = selectedRole != null && !selected;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: faded ? 0.45 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF2A2A2A) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? const Color(0xFF7EB6FF)
                : Colors.white.withValues(alpha: 0.08),
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF7EB6FF).withValues(alpha: 0.28),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF7EB6FF).withValues(alpha: 0.14)
                          : const Color(0xFF242424),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      icon,
                      color: selected
                          ? const Color(0xFF7EB6FF)
                          : const Color(0xFFE8E8E8),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.montserrat(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF4F7FB),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: GoogleFonts.montserrat(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                            color: const Color(0xFFB0B0B0),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          domain,
                          style: GoogleFonts.montserrat(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                            color: const Color(0xFF8A8A8A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
