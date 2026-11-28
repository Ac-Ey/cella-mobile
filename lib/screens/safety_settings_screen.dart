import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SOS alert preferences for the signed-in student.
class SafetySettingsScreen extends StatefulWidget {
  const SafetySettingsScreen({super.key});

  @override
  State<SafetySettingsScreen> createState() => _SafetySettingsScreenState();
}

class _SafetySettingsScreenState extends State<SafetySettingsScreen> {
  static const String _kPlaySiren = 'play_siren';
  static const String _kVibrateOnGeofence = 'vibrate_on_geofence';
  static const Color _kCyan = Color(0xFF00E5FF);

  bool _playSiren = true;
  bool _vibrateOnGeofence = true;

  @override
  void initState() {
    super.initState();
    _enforceSafetyDefaults();
  }

  Future<void> _enforceSafetyDefaults() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPlaySiren, true);
    await prefs.setBool(_kVibrateOnGeofence, true);
    if (!mounted) return;
    setState(() {
      _playSiren = true;
      _vibrateOnGeofence = true;
    });
  }

  void _rejectSafetyToggle() {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Required for campus safety compliance')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white24 : Colors.black12;
    return Scaffold(
      appBar: AppBar(title: const Text('Safety Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(
            'SOS Trigger Preferences',
            style: GoogleFonts.montserrat(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                ListTile(
                  title: Text(
                    'Play loud siren on SOS',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  trailing: Switch(
                    value: _playSiren,
                    activeThumbColor: _kCyan,
                    activeTrackColor: _kCyan.withValues(alpha: 0.3),
                    onChanged: (_) => _rejectSafetyToggle(),
                  ),
                ),
                Divider(height: 1, color: borderColor),
                ListTile(
                  title: Text(
                    'Vibrate on Geofence Entry',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  trailing: Switch(
                    value: _vibrateOnGeofence,
                    activeThumbColor: _kCyan,
                    activeTrackColor: _kCyan.withValues(alpha: 0.3),
                    onChanged: (_) => _rejectSafetyToggle(),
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
