import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../theme.dart';
import 'onboarding_welcome_screen.dart';
import 'welcome_screen.dart';
import 'privacy_screen.dart';
import 'report_history_screen.dart';
import 'safety_settings_screen.dart';
import 'support_screen.dart';

/// Profile tab for the signed-in student or staff member.
///
/// Reads `profiles` and counts `incidents` plus completed `safe_walks`
/// for `user_id` = `auth.uid()`. Switches stay in SharedPreferences.
/// Sign-out ends the Supabase session the Command Center relies on.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    this.onReplayTour,
    this.onOpenReport,
    this.preferencesKey,
  });

  final VoidCallback? onReplayTour;
  final VoidCallback? onOpenReport;
  final Key? preferencesKey;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  bool _darkMode = false;
  bool _anonymousDefault = true;
  bool _locationServices = true;

  String _name = 'Loading...';
  String _studentId = '...';
  String _email = '...';
  String? _avatarUrl;

  int _reportsFiled = 0;
  int _safeWalks = 0;
  String _memberSince = '...';
  bool _isLoadingStats = true;
  StreamSubscription<AuthState>? _authSubscription;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const String _kDarkMode = 'dark_mode';
  static const String _kAnonymousDefault = 'anonymous_default';
  static const String _kLocationServices = 'location_services';

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _fetchUserProfile();
    _fetchUserStats();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      data,
    ) {
      if (data.session == null) return;
      _fetchUserProfile();
      _fetchUserStats();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Loads report count, safe-walk count, and the profile join date.
  Future<void> _fetchUserStats() async {
    try {
      // Yield so a missing session cannot call setState during initState.
      await Future<void>.value();
      if (!mounted) return;

      final userId = Supabase.instance.client.auth.currentUser!.id;
      final reports = await Supabase.instance.client
          .from('incidents')
          .select('id')
          .eq('user_id', userId);
      final walks = await Supabase.instance.client
          .from('safe_walks')
          .select('id')
          .eq('user_id', userId)
          .eq('status', 'completed');
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('created_at')
          .eq('id', userId)
          .maybeSingle();

      var joined = 'Not Set';
      if (profile != null && profile['created_at'] != null) {
        final date = DateTime.parse(profile['created_at'].toString());
        final year = (date.year % 100).toString().padLeft(2, '0');
        joined = "${_months[date.month - 1]} '$year";
      }

      if (!mounted) return;
      setState(() {
        _reportsFiled = reports.length;
        _safeWalks = walks.length;
        _memberSince = joined;
        _isLoadingStats = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingStats = false);
    }
  }

  Future<void> _fetchUserProfile() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final userId = user?.id;
      final email = user?.email ?? 'No email';
      if (userId == null) {
        if (!mounted) return;
        setState(() {
          _name = 'Student';
          _studentId = 'Not Set';
          _email = email;
        });
        return;
      }

      final data = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (!mounted) return;
      final name = data?['full_name']?.toString().trim();
      final studentId = data?['student_id']?.toString().trim();
      setState(() {
        _email = email;
        _name = (name == null || name.isEmpty) ? 'Student' : name;
        _studentId = (studentId == null || studentId.isEmpty)
            ? 'Not Set'
            : studentId;
        final avatar = data?['avatar_url'];
        _avatarUrl = avatar?.toString();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _name = 'Student';
        _studentId = 'Not Set';
        _email = Supabase.instance.client.auth.currentUser?.email ?? 'No email';
      });
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;

      final bytes = await image.readAsBytes();
      final filePath =
          '${Supabase.instance.client.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage
          .from('avatars')
          .uploadBinary(
            filePath,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      final imageUrl = Supabase.instance.client.storage
          .from('avatars')
          .getPublicUrl(filePath);
      await Supabase.instance.client
          .from('profiles')
          .update({'avatar_url': imageUrl})
          .eq('id', Supabase.instance.client.auth.currentUser!.id);
      if (!mounted) return;
      setState(() {
        _avatarUrl = imageUrl;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Failed to update avatar: $e')));
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _darkMode = prefs.getBool(_kDarkMode) ?? _darkMode;
      _anonymousDefault =
          prefs.getBool(_kAnonymousDefault) ?? _anonymousDefault;
      _locationServices =
          prefs.getBool(_kLocationServices) ?? _locationServices;
    });
  }

  Future<void> _savePreference(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (key == _kDarkMode) {
      themeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;
    }
    if (key == _kLocationServices) {
      locationNotifier.value = value;
    }
    if (!mounted) return;
    setState(() {
      switch (key) {
        case _kDarkMode:
          _darkMode = value;
        case _kAnonymousDefault:
          _anonymousDefault = value;
        case _kLocationServices:
          _locationServices = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _fetchUserStats,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 140),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  _ProfileHeader(
                    name: _name,
                    studentId: _studentId,
                    email: _email,
                    avatarUrl: _avatarUrl,
                    onAvatarTap: _pickAvatar,
                  ),
                  Positioned(
                    bottom: -34,
                    left: 20,
                    right: 20,
                    child: _QuickStatsCard(
                      reportsFiled: _reportsFiled,
                      safeWalks: _safeWalks,
                      memberSince: _memberSince,
                      isLoadingStats: _isLoadingStats,
                    ),
                  ),
                ],
              ),
              // Reserves blank space for the stats card's overflow above, so
              // the section below never paints over/behind it.
              const SizedBox(height: 34),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionHeader('PREFERENCES'),
                    const SizedBox(height: 10),
                    KeyedSubtree(
                      key: widget.preferencesKey,
                      child: _SettingsCard(
                        children: [
                          _ToggleTile(
                            icon: Icons.nightlight_round,
                            iconColor: const Color(0xFF5E5CE6),
                            title: 'Dark Mode',
                            subtitle: 'Switch app appearance',
                            value: _darkMode,
                            onChanged: (v) => _savePreference(_kDarkMode, v),
                          ),
                          _ToggleTile(
                            icon: Icons.visibility_off_rounded,
                            iconColor: const Color(0xFFBF5AF2),
                            title: 'Anonymous by Default',
                            subtitle: 'Hides ID on all reports',
                            value: _anonymousDefault,
                            onChanged: (value) async {
                              setState(() => _anonymousDefault = value);
                              await _savePreference(_kAnonymousDefault, value);
                              await Supabase.instance.client
                                  .from('profiles')
                                  .update({'is_anonymous': value})
                                  .eq(
                                    'id',
                                    Supabase
                                        .instance
                                        .client
                                        .auth
                                        .currentUser!
                                        .id,
                                  );
                            },
                          ),
                          _ToggleTile(
                            icon: Icons.shield_rounded,
                            iconColor: const Color(0xFF34C759),
                            title: 'Location Services',
                            subtitle: 'Used for map & SOS only',
                            value: _locationServices,
                            isLast: true,
                            onChanged: (v) =>
                                _savePreference(_kLocationServices, v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: widget.onReplayTour,
                      icon: const Icon(Icons.radar),
                      label: const Text('Initialize HUD Calibration'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                        side: BorderSide(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white24
                              : Colors.black12,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: GoogleFonts.montserrat(
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const _SectionHeader('ACCOUNT'),
                    const SizedBox(height: 10),
                    _SettingsCard(
                      children: [
                        _ReportHistoryTile(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ReportHistoryScreen(
                                  onSubmitReport: widget.onOpenReport,
                                ),
                              ),
                            );
                          },
                        ),
                        _ChevronTile(
                          icon: Icons.lock_rounded,
                          iconColor: const Color(0xFFFF9500),
                          title: 'Privacy & Data',
                          subtitle: 'Manage what you share',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PrivacyScreen(),
                              ),
                            );
                          },
                        ),
                        _ChevronTile(
                          icon: Icons.shield_rounded,
                          iconColor: const Color(0xFF34C759),
                          title: 'Safety Settings',
                          subtitle: 'SOS alerts',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SafetySettingsScreen(),
                              ),
                            );
                          },
                        ),
                        _ChevronTile(
                          icon: Icons.star_rounded,
                          iconColor: const Color(0xFFFFD60A),
                          title: 'Rate the App',
                          subtitle: 'Leave feedback on the store',
                          onTap: () => _rateApp(context),
                        ),
                        _ChevronTile(
                          icon: Icons.help_rounded,
                          iconColor: const Color(0xFFFF37A6),
                          title: 'Help & Support',
                          subtitle: 'FAQs, contact campus IT',
                          isLast: true,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SupportScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // TODO: Remove temporary demo button after FYP presentation
                    const _PreviewWelcomeButton(),
                    const SizedBox(height: 12),
                    const _SignOutButton(),
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        'Cella · v1.0.0',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gradient header with the user's avatar, name, and identity details.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.studentId,
    required this.email,
    required this.onAvatarTap,
    this.avatarUrl,
  });

  final String name;
  final String studentId;
  final String email;
  final String? avatarUrl;
  final VoidCallback onAvatarTap;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final letters = parts.where((p) => p.isNotEmpty).map((p) => p[0]);
    return letters.take(2).join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final ink = headerForeground(context);
    return Container(
      width: double.infinity,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -30,
            right: -40,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kTitanium.withValues(alpha: 0.12),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 56),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: onAvatarTap,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: kDarkHeaderGradient,
                              image: avatarUrl != null
                                  ? DecorationImage(
                                      image: NetworkImage(avatarUrl!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: avatarUrl != null
                                ? null
                                : Text(
                                    _initials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.primary
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                size: 15,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Student · ID #$studentId',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.75),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.6),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted glass card of quick stats, floating over the boundary between
/// the gradient header and the light page background.
class _QuickStatsCard extends StatelessWidget {
  const _QuickStatsCard({
    required this.reportsFiled,
    required this.safeWalks,
    required this.memberSince,
    required this.isLoadingStats,
  });

  final int reportsFiled;
  final int safeWalks;
  final String memberSince;
  final bool isLoadingStats;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: kTitanium.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _StatMetric(
                  value: '$reportsFiled',
                  label: 'Reports Filed',
                  isLoading: isLoadingStats,
                ),
              ),
              const _StatDivider(),
              Expanded(
                child: _StatMetric(
                  value: '$safeWalks',
                  label: 'Safe Walks',
                  isLoading: isLoadingStats,
                ),
              ),
              const _StatDivider(),
              Expanded(
                child: _StatMetric(
                  value: memberSince,
                  label: 'Member Since',
                  isLoading: isLoadingStats,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      color: kTitanium.withValues(alpha: 0.35),
    );
  }
}

class _StatMetric extends StatelessWidget {
  const _StatMetric({
    required this.value,
    required this.label,
    this.isLoading = false,
  });

  final String value;
  final String label;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (isLoading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          )
        else
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.7),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Rounded surface container hosting a group of settings list tiles,
/// separated by hairline dividers.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white24
              : Colors.black12,
        ),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsTileShell extends StatelessWidget {
  const _SettingsTileShell({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.iconColor,
    this.isLast = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final Color? iconColor;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.vertical(
          top: Radius.zero,
          bottom: isLast ? Radius.circular(AppRadii.card) : Radius.zero,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: iconColor ?? colorScheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing,
                ],
              ),
            ),
            if (!isLast) Divider(height: 1, color: theme.dividerColor),
          ],
        ),
      ),
    );
  }
}

/// Preference row with a leading icon and a trailing toggle switch.
class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.isLast = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return _SettingsTileShell(
      icon: icon,
      iconColor: iconColor,
      title: title,
      subtitle: subtitle,
      isLast: isLast,
      onTap: () => onChanged(!value),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Theme.of(context).colorScheme.primary,
        activeTrackColor: Theme.of(context).colorScheme.primary
            .withValues(alpha: 0.45),
      ),
    );
  }
}

/// Profile entry to the live report history, with a count of open cases.
class _ReportHistoryTile extends StatelessWidget {
  const _ReportHistoryTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stream = currentUserIncidentStream();
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final count = activeReportCount(snapshot.data ?? const []);
        return _SettingsTileShell(
          icon: Icons.history_rounded,
          iconColor: const Color(0xFF2563EB),
          title: 'My Report History',
          subtitle: 'Live patrol updates on your reports',
          onTap: onTap,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActiveReportBadge(count: count),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActiveReportBadge extends StatelessWidget {
  const _ActiveReportBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final hasActive = count > 0;
    final color = hasActive ? const Color(0xFFD97706) : const Color(0xFF64748B);
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// Account action row with a leading icon and a trailing chevron.
class _ChevronTile extends StatelessWidget {
  const _ChevronTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isLast = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return _SettingsTileShell(
      icon: icon,
      iconColor: iconColor,
      title: title,
      subtitle: subtitle,
      isLast: isLast,
      onTap: onTap,
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

Future<void> _rateApp(BuildContext context) async {
  final uri = Uri.parse(
    'https://play.google.com/store/apps/details?id=com.uitm.cella',
  );
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open the store listing.')),
        );
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Could not open the store listing.')),
      );
  }
}

Future<void> _confirmSignOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (dialogContext) {
      final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
      final ink = isDark ? Colors.white : Colors.black;
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF2D55).withValues(alpha: 0.14),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF2D55).withValues(alpha: 0.55),
                        blurRadius: 28,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.logout,
                    color: Color(0xFFFF2D55),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Sign Out',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Are you sure you want to end your active session?',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 15,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.transparent,
                      foregroundColor: ink,
                      side: BorderSide(
                        color: Colors.grey.withValues(alpha: 0.45),
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.montserrat(
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: const Color(0xFFFF2D55),
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Sign Out',
                      style: GoogleFonts.montserrat(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId != null) {
    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'fcm_token': null})
          .eq('id', userId);
    } catch (_) {}
  }
  await Supabase.instance.client.auth.signOut();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
    (route) => false,
  );
}

// TODO: Remove temporary demo button after FYP presentation
class _PreviewWelcomeButton extends StatelessWidget {
  const _PreviewWelcomeButton();

  @override
  Widget build(BuildContext context) {
    const slate = Color(0xFF64748B);
    return OutlinedButton.icon(
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const OnboardingWelcomeScreen(isPreview: true),
          ),
        );
      },
      icon: const Icon(Icons.visibility_outlined, size: 18),
      label: const Text('Preview Welcome Screen (Demo)'),
      style: OutlinedButton.styleFrom(
        foregroundColor: slate,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: slate),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        textStyle: GoogleFonts.montserrat(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: () => _confirmSignOut(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: colorScheme.error.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, color: colorScheme.error, size: 18),
              const SizedBox(width: 8),
              Text(
                'Sign Out',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: colorScheme.error,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
