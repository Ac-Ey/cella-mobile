import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Explains how Cella handles reports, location, and anonymity.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Data')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: const [
          _PrivacyBlock(
            title: 'End-to-End Encryption',
            body:
                'Incident reports are encrypted and stripped of IP addresses.',
          ),
          SizedBox(height: 16),
          _PrivacyBlock(
            title: 'Location Context',
            body: 'Location is only shared actively during an SOS or Safe Walk session.',
          ),
          SizedBox(height: 16),
          _PrivacyBlock(
            title: 'Anonymity',
            body: 'Users can toggle default anonymity for all reports.',
          ),
        ],
      ),
    );
  }
}

class _PrivacyBlock extends StatelessWidget {
  const _PrivacyBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white24 : Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.montserrat(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: GoogleFonts.montserrat(
              fontSize: 14,
              height: 1.5,
              fontWeight: FontWeight.w400,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
