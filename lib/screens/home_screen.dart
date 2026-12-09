import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_update_service.dart';
import '../widgets/feedback_sheet.dart';
import '../services/profile_service.dart';
import '../theme.dart';
import 'report_history_screen.dart';

part '../widgets/home/quick_actions.dart';
part '../widgets/home/campus_status_card.dart';
part '../widgets/home/dispatch_tracker_card.dart';
part '../widgets/report/sos_hold_button.dart';
part '../widgets/session/safe_walk_sheet.dart';

/// Student dashboard, kept in sync with the Command Center.
///
/// Subscribes to `system_status` where `id = 1` and to `patrol_units`
/// so the campus badge and active-patrol count update without a refresh.
/// The report tile streams `incidents` for `user_id` = `auth.uid()`.
/// cellasafe.dev writes `status` and `assigned_unit` on those rows.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.sosKey,
    this.quickActionsKey,
    this.systemStatusKey,
    this.notificationsKey,
    this.onOpenReport,
  });

  final Key? sosKey;
  final Key? quickActionsKey;
  final Key? systemStatusKey;
  final Key? notificationsKey;
  final VoidCallback? onOpenReport;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isConnected = true;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _systemStatusSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _patrolUnitsSubscription;
  bool _patrolUnitsReady = false;
  int _dispatchedUnits = 0;
  int? _statusPatrolCount;
  String? _campusStatus;

  @override
  void initState() {
    super.initState();
    _checkInitialConnectivity();
    _listenDispatchFeeds();
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      List<ConnectivityResult> results,
    ) {
      if (!mounted) return;
      setState(() {
        _isConnected = !results.contains(ConnectivityResult.none);
      });
    }, onError: (_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppUpdateService.checkOnStartup(context);
    });
  }

  /// Live campus badge and patrol count from `system_status` id 1 and
  /// every row in `patrol_units`.
  void _listenDispatchFeeds() {
    try {
      final client = Supabase.instance.client;
      _systemStatusSubscription = client
          .from('system_status')
          .stream(primaryKey: ['id'])
          .eq('id', 1)
          .listen(_onSystemStatus, onError: (_) {});
      _patrolUnitsSubscription = client
          .from('patrol_units')
          .stream(primaryKey: ['id'])
          .listen(_onPatrolUnits, onError: (_) {});
    } catch (_) {}
  }

  void _onSystemStatus(List<Map<String, dynamic>> rows) {
    if (!mounted) return;
    Map<String, dynamic>? row;
    for (final candidate in rows) {
      if ('${candidate['id']}' == '1') {
        row = candidate;
        break;
      }
    }
    row ??= rows.isEmpty ? null : rows.first;
    setState(() {
      final status = row?['campus_status']?.toString().trim();
      _campusStatus = (status == null || status.isEmpty) ? null : status;
      _statusPatrolCount = _asInt(
        row?['active_patrols'] ?? row?['patrol_units'],
      );
    });
  }

  void _onPatrolUnits(List<Map<String, dynamic>> rows) {
    if (!mounted) return;
    var dispatched = 0;
    for (final row in rows) {
      final status = row['status']?.toString().trim().toLowerCase() ?? '';
      if (status == 'dispatched' || status == 'en route') dispatched++;
    }
    setState(() {
      _patrolUnitsReady = true;
      _dispatchedUnits = dispatched;
    });
  }

  int get _activePatrols {
    if (_patrolUnitsReady) return _dispatchedUnits;
    return _statusPatrolCount ?? 12;
  }

  String get _campusLabel {
    if (_patrolUnitsReady) {
      return _dispatchedUnits > 0 ? 'PATROL EN ROUTE' : 'CAMPUS SECURE';
    }
    final status = _campusStatus?.toUpperCase();
    if (status != null && status.isNotEmpty) return status;
    return 'CAMPUS SECURE';
  }

  int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse('$value');
  }

  Future<void> _checkInitialConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      if (!mounted) return;
      setState(() {
        _isConnected = !results.contains(ConnectivityResult.none);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _systemStatusSubscription?.cancel();
    _patrolUnitsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 140),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeaderBanner(sosKey: widget.sosKey, campusStatus: _campusLabel),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeyedSubtree(
                    key: widget.quickActionsKey,
                    child: const _QuickActionsRow(),
                  ),
                  const SizedBox(height: 28),
                  KeyedSubtree(
                    key: widget.systemStatusKey,
                    child: _SystemStatusSection(
                      isConnected: _isConnected,
                      onOpenReport: widget.onOpenReport,
                      activePatrols: _activePatrols,
                    ),
                  ),
                  const CompletedJourneyPrompt(),
                  const SizedBox(height: 28),
                  KeyedSubtree(
                    key: widget.notificationsKey,
                    child: const _RecentAlertsSection(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top gradient banner with campus status, greeting, and the emergency
/// SOS trigger.
class _HeaderBanner extends StatefulWidget {
  const _HeaderBanner({this.sosKey, required this.campusStatus});

  final Key? sosKey;
  final String campusStatus;

  @override
  State<_HeaderBanner> createState() => _HeaderBannerState();
}

class _HeaderBannerState extends State<_HeaderBanner> {
  DateTime _currentTime = DateTime.now();
  Timer? _clockTimer;
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      setState(() {
        _currentTime = DateTime.now();
      });
    });
    _fetchUserName();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  /// Morning before noon, afternoon before 5pm, otherwise evening.
  String getGreeting() {
    final hour = _currentTime.hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _greetingLine {
    final name = _userName.trim();
    if (name.isEmpty) return getGreeting();
    return '${getGreeting()}, ${name.split(' ').first}';
  }

  Future<void> _fetchUserName() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      var name = user.userMetadata?['full_name']?.toString().trim() ?? '';
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('full_name')
          .eq('id', user.id)
          .maybeSingle();
      final profileName = profile?['full_name']?.toString().trim();
      if (profileName != null && profileName.isNotEmpty) name = profileName;
      if (!mounted) return;
      setState(() => _userName = name);
    } catch (_) {
      return;
    }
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
          // Subtle decorative glow orbs for depth.
          Positioned(
            top: -40,
            right: -30,
            child: _GlowOrb(size: 180, opacity: 0.10),
          ),
          Positioned(
            bottom: 10,
            left: -50,
            child: _GlowOrb(size: 140, opacity: 0.08),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ColorFiltered(
                        colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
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
                          textStyle: TextStyle(
                            color: ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, MMM d · hh:mm a')
                              .format(_currentTime),
                          style: TextStyle(
                            color: ink.withValues(alpha: 0.75),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      _StatusBadge(label: widget.campusStatus),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _greetingLine,
                    style: TextStyle(
                      color: ink,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Universiti Teknologi MARA (UiTM) Perlis Branch',
                    style: TextStyle(
                      color: ink.withValues(alpha: 0.75),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Center(child: _SosButton(key: widget.sosKey)),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'HOLD 2 SECONDS · EMERGENCY ONLY',
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.65),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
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

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).colorScheme.onSurface
            .withValues(alpha: opacity),
      ),
    );
  }
}

/// Pill badge for the live campus status from `system_status`.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final secure = label.toUpperCase().contains('SECURE');
    final dot = secure ? const Color(0xFF4ADE80) : const Color(0xFF2563EB);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: kTitanium.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: headerForeground(context),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

const String _kDismissedAlertsKey = 'dismissed_recent_alert_ids';

/// Alert ids this student has removed. Shared by the home list and See all
/// so a dismissal survives reload without deleting the global row.
class _DismissedAlerts {
  _DismissedAlerts._();

  static final ValueNotifier<Set<String>> ids = ValueNotifier(<String>{});
  static Future<void>? _loading;

  static Future<void> ensureLoaded() {
    return _loading ??= _read();
  }

  static Future<void> _read() async {
    final prefs = await SharedPreferences.getInstance();
    ids.value = (prefs.getStringList(_kDismissedAlertsKey) ?? []).toSet();
  }

  static Future<void> _write(Set<String> next) async {
    ids.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kDismissedAlertsKey, next.toList());
  }

  static Future<void> dismiss(String id) {
    return _write({...ids.value, id});
  }

  static Future<void> restore(String id) {
    return _write({...ids.value}..remove(id));
  }
}

/// List of the most recent campus-wide alerts and notices.
class _RecentAlertsSection extends StatefulWidget {
  const _RecentAlertsSection({this.fullPage = false});

  /// When true, the list fills a pushed screen instead of the home column.
  final bool fullPage;

  @override
  State<_RecentAlertsSection> createState() => _RecentAlertsSectionState();
}

class _RecentAlertsSectionState extends State<_RecentAlertsSection> {
  final List<Map<String, dynamic>> _alerts = [];
  List<Map<String, dynamic>> _latestRows = [];
  StreamSubscription<List<Map<String, dynamic>>>? _alertsSubscription;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _DismissedAlerts.ids.addListener(_onDismissedChanged);
    _start();
  }

  Future<void> _start() async {
    try {
      await _DismissedAlerts.ensureLoaded();
    } catch (_) {}
    if (!mounted) return;
    final stream = _recentAlertsStream();
    if (stream == null) {
      setState(() => _isLoading = false);
      return;
    }
    _alertsSubscription = stream.listen(
      (rows) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _latestRows = rows;
          _applyFilter();
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isLoading = false);
      },
    );
  }

  void _onDismissedChanged() {
    if (!mounted) return;
    setState(_applyFilter);
  }

  void _applyFilter() {
    final hidden = _DismissedAlerts.ids.value;
    _alerts
      ..clear()
      ..addAll(
        _latestRows.where((row) {
          final id = row['id']?.toString();
          return id == null || !hidden.contains(id);
        }),
      );
  }

  @override
  void dispose() {
    _DismissedAlerts.ids.removeListener(_onDismissedChanged);
    _alertsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _removeAlert(Map<String, dynamic> alert) async {
    final alertId = alert['id']?.toString();
    if (alertId == null || alertId.isEmpty) return;
    try {
      await _DismissedAlerts.dismiss(alertId);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _DismissedAlerts.ids.value = {..._DismissedAlerts.ids.value, alertId};
        _applyFilter();
      });
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Alert removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              _DismissedAlerts.restore(alertId);
            },
          ),
        ),
      );
  }

  /// The live `recent_alerts` stream (newest first), or `null` if Supabase
  /// hasn't been initialized (e.g. in a test environment) so the UI can
  /// fall back to an empty list instead of crashing.
  Stream<List<Map<String, dynamic>>>? _recentAlertsStream() {
    try {
      return Supabase.instance.client
          .from('recent_alerts')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false);
    } catch (_) {
      return null;
    }
  }

  /// Maps a database `alert_type` to the icon + colors used by the pill
  /// on the left of each alert tile.
  ({IconData icon, Color iconColor}) _styleForAlertType(String? alertType) {
    switch (alertType) {
      case 'success':
        return (icon: Icons.shield_rounded, iconColor: const Color(0xFF16A34A));
      case 'warning':
        return (
          icon: Icons.notifications_rounded,
          iconColor: const Color(0xFFD97706),
        );
      case 'info':
      default:
        return (icon: Icons.info_rounded, iconColor: const Color(0xFF0284C7));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _alertsBody(context);
    if (widget.fullPage) {
      return SingleChildScrollView(child: list);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Alerts',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const _AllAlertsScreen(),
                  ),
                );
              },
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'See all',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        list,
      ],
    );
  }

  Widget _alertsBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_alerts.isEmpty)
          Text(
            'No recent alerts.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < _alerts.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (context) {
                    final alert = _alerts[i];
                    final alertId = alert['id']?.toString() ?? 'alert-$i';
                    final style = _styleForAlertType(
                      alert['alert_type'] as String?,
                    );
                    return Dismissible(
                      key: Key(alertId),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                        ),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) => _removeAlert(alert),
                      child: _AlertTile(
                        icon: style.icon,
                        iconColor: style.iconColor,
                        title: (alert['title'] as String?) ?? '',
                        subtitle: (alert['subtitle'] as String?) ?? '',
                        onDelete: () => _removeAlert(alert),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _AllAlertsScreen extends StatelessWidget {
  const _AllAlertsScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recent Alerts')),
      body: const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: _RecentAlertsSection(fullPage: true),
        ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onDelete,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove alert',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
              style: IconButton.styleFrom(
                foregroundColor: const Color(0xFF94A3B8),
                highlightColor: Colors.redAccent.withValues(alpha: 0.16),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}
