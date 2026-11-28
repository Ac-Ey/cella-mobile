import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

/// FAQs and a direct line to campus IT.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _faqs = [
    (
      question: 'How does the SOS work?',
      answer: 'Holding the SOS button for 2 seconds immediately alerts UiTM Perlis Auxiliary Police with your live location.',
    ),
    (
      question: 'What is a restricted zone?',
      answer: 'Areas marked by campus security as off-limits or hazardous after certain hours.',
    ),
  ];

  final List<bool> _open = [false, false];

  Future<void> _emailCampusIt() async {
    final uri = Uri.parse('mailto:it.perlis@uitm.edu.my');
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        _showFailure('Could not open the mail app.');
      }
    } catch (e) {
      if (!mounted) return;
      _showFailure('Could not open the mail app.');
    }
  }

  void _showFailure(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white24 : Colors.black12;
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Material(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: ExpansionPanelList(
                elevation: 0,
                expandedHeaderPadding: EdgeInsets.zero,
                expansionCallback: (index, isExpanded) {
                  setState(() => _open[index] = isExpanded);
                },
                children: [
                  for (var i = 0; i < _faqs.length; i++)
                    ExpansionPanel(
                      backgroundColor: colorScheme.surface,
                      canTapOnHeader: true,
                      isExpanded: _open[i],
                      headerBuilder: (context, isExpanded) {
                        return ListTile(
                          title: Text(
                            _faqs[i].question,
                            style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        );
                      },
                      body: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          _faqs[i].answer,
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            height: 1.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contact Campus IT',
                  style: GoogleFonts.montserrat(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Questions about your account or the campus network can go straight to UiTM Perlis IT.',
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    height: 1.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _emailCampusIt,
                    child: Text(
                      'Email it.perlis@uitm.edu.my',
                      style: GoogleFonts.montserrat(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
