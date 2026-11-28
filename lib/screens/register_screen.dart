import 'package:flutter/material.dart';

import 'signup_screen.dart';

/// Registration form opened with the role chosen on [RoleSelectionScreen].
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key, required this.role});

  /// `student` or `staff`.
  final String role;

  @override
  Widget build(BuildContext context) {
    return SignupScreen(role: role);
  }
}
