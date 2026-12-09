import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../services/profile_service.dart';
import '../theme.dart';

part '../widgets/report/incident_form.dart';

/// The 3 stages of the anonymous incident report flow.
enum _ReportStep { category, details, success }

class _IncidentCategory {
  const _IncidentCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.iconColor,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color iconColor;
}

const List<_IncidentCategory> _kCategories = [
  _IncidentCategory(
    id: 'harassment',
    label: 'Harassment',
    icon: Icons.person_rounded,
    iconColor: Color(0xFFFF37A6),
  ),
  _IncidentCategory(
    id: 'theft',
    label: 'Theft',
    icon: Icons.inventory_2_rounded,
    iconColor: Color(0xFFFFCC00),
  ),
  _IncidentCategory(
    id: 'suspicious',
    label: 'Suspicious',
    icon: Icons.visibility_rounded,
    iconColor: Color(0xFF5E5CE6),
  ),
  _IncidentCategory(
    id: 'assault',
    label: 'Assault',
    icon: Icons.notifications_active_rounded,
    iconColor: Color(0xFFFF2D55),
  ),
  _IncidentCategory(
    id: 'safety_hazard',
    label: 'Safety Hazard',
    icon: Icons.shield_rounded,
    iconColor: Color(0xFF00FF66),
  ),
  _IncidentCategory(
    id: 'other',
    label: 'Other',
    icon: Icons.help_outline_rounded,
    iconColor: Color(0xFF32ADE6),
  ),
];

/// Incident report form.
///
/// Inserts one `incidents` row for `user_id` = `auth.uid()` with status
/// `pending`, the chosen category, and the device fix when GPS succeeds.
/// The Command Center at cellasafe.dev picks the row up on its
/// `incidents` stream.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    this.onExitToHome,
    this.categoriesKey,
    this.anonymityKey,
    this.onRegisterReveal,
  });

  /// Used when this screen is a root tab and there is no route to pop.
  /// Switches the dashboard back to Home instead of leaving a blank screen.
  final VoidCallback? onExitToHome;

  final Key? categoriesKey;
  final Key? anonymityKey;

  /// Receives a callback that opens the submission step for the HUD tour.
  final void Function(VoidCallback reveal)? onRegisterReveal;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  _ReportStep _step = _ReportStep.category;
  String? _selectedCategoryId;
  bool _isAnonymous = false;
  bool _isLoading = false;
  String _loadingLabel = '';
  String _generatedRefId = '';
  double? _latitude;
  double? _longitude;

  final TextEditingController _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.onRegisterReveal?.call(_revealSubmission);
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  /// Opens the anonymity toggle and submit button for the HUD tour.
  void _revealSubmission() {
    if (_step == _ReportStep.details) return;
    setState(() {
      _selectedCategoryId ??= _kCategories.first.id;
      _step = _ReportStep.details;
    });
  }

  _IncidentCategory? get _selectedCategory {
    if (_selectedCategoryId == null) return null;
    return _kCategories.firstWhere((c) => c.id == _selectedCategoryId);
  }

  void _selectCategory(String id) {
    setState(() => _selectedCategoryId = id);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (!mounted ||
          _selectedCategoryId != id ||
          _step != _ReportStep.category) {
        return;
      }
      setState(() => _step = _ReportStep.details);
    });
  }

  void _goBackToCategory() {
    setState(() => _step = _ReportStep.category);
  }

  String _generateReferenceId() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
    final rand = math.Random();
    final code = List.generate(
      6,
      (_) => chars[rand.nextInt(chars.length)],
    ).join();
    return 'RPT-$code';
  }

  Future<void> _submitReport() async {
    final category = _selectedCategory;
    if (category == null || _isLoading) return;

    if (!locationNotifier.value) {
      var enabled = false;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Location Required'),
            content: const Text(
              'Location services are required to tag this incident on the map.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  locationNotifier.value = true;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('location_services', true);
                  enabled = true;
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                },
                child: const Text('Enable'),
              ),
            ],
          );
        },
      );
      if (!enabled || !mounted) return;
    }

    setState(() {
      _isLoading = true;
      _loadingLabel = 'Acquiring secure location...';
      _generatedRefId = _generateReferenceId();
    });

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Acquiring secure location...'),
          duration: Duration(seconds: 8),
        ),
      );

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required for safety reports.');
      }

      try {
        final Position position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 5),
          ),
        );
        _latitude = position.latitude;
        _longitude = position.longitude;
      } on TimeoutException {
        _latitude = null;
        _longitude = null;
      }

      if (!mounted) return;
      setState(() => _loadingLabel = 'Submitting report...');

      await ensureCurrentUserProfile();
      final reporter = _isAnonymous
          ? const <String, dynamic>{}
          : await currentIncidentReporterFields();
      await Supabase.instance.client
          .from('incidents')
          .insert({
            'reference_id': _generatedRefId,
            'user_id': Supabase.instance.client.auth.currentUser?.id,
            'category': category.label,
            'location_zone': 'UiTM Perlis Campus',
            'description': _descriptionController.text.trim().isEmpty
                ? 'Anonymous report submitted via mobile app.'
                : _descriptionController.text.trim(),
            'is_anonymous': _isAnonymous,
            'status': 'pending',
            'latitude': _latitude,
            'longitude': _longitude,
            ...reporter,
          })
          .timeout(const Duration(seconds: 5));

      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      setState(() {
        _isLoading = false;
        _loadingLabel = '';
        _step = _ReportStep.success;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadingLabel = '';
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  void _leaveReport() {
    if (widget.onExitToHome != null) {
      widget.onExitToHome!();
      return;
    }
    Navigator.maybePop(context);
  }

  void _submitAnother() {
    setState(() {
      _step = _ReportStep.category;
      _selectedCategoryId = null;
      _isAnonymous = false;
      _isLoading = false;
      _loadingLabel = '';
      _descriptionController.clear();
      _generatedRefId = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 140),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ReportHeader(
              showProgress: _step != _ReportStep.success,
              stepIndex: _step == _ReportStep.category ? 0 : 1,
              onBack: _leaveReport,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: switch (_step) {
                  _ReportStep.category => _CategoryStep(
                    key: widget.categoriesKey ?? const ValueKey('category'),
                    selectedId: _selectedCategoryId,
                    onSelect: _selectCategory,
                  ),
                  _ReportStep.details => _DetailsStep(
                    key: const ValueKey('details'),
                    category: _selectedCategory!,
                    descriptionController: _descriptionController,
                    isAnonymous: _isAnonymous,
                    onAnonymousChanged: (v) => setState(() => _isAnonymous = v),
                    isLoading: _isLoading,
                    loadingLabel: _loadingLabel,
                    onBack: _goBackToCategory,
                    onSubmit: _submitReport,
                    anonymityKey: widget.anonymityKey,
                  ),
                  _ReportStep.success => _SuccessStep(
                    key: const ValueKey('success'),
                    referenceId: _generatedRefId,
                    onSubmitAnother: _submitAnother,
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.onExitToHome != null) return scaffold;
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.maybePop(context);
      },
      child: scaffold,
    );
  }
}
