part of '../../screens/home_screen.dart';

enum _UserReportPhase { clear, reviewing, dispatched, resolved }

class _UserReportView {
  const _UserReportView({
    required this.phase,
    required this.icon,
    required this.pill,
    required this.color,
    required this.value,
    required this.pulse,
  });

  final _UserReportPhase phase;
  final IconData icon;
  final String pill;
  final Color color;
  final String value;
  final bool pulse;

  static const clear = _UserReportView(
    phase: _UserReportPhase.clear,
    icon: Icons.verified_user_outlined,
    pill: 'CLEAR',
    color: Color(0xFF16A34A),
    value: 'No Reports',
    pulse: false,
  );

  static _UserReportView fromStatus(String? status) {
    final value = (status ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');
    if (value.contains('resolv') ||
        value.contains('clos') ||
        value == 'completed' ||
        value == 'done') {
      return const _UserReportView(
        phase: _UserReportPhase.resolved,
        icon: Icons.check_circle_outline,
        pill: 'CLOSED',
        color: Color(0xFF059669),
        value: 'Resolved',
        pulse: false,
      );
    }
    if (value.contains('dispatch') ||
        value.contains('en route') ||
        value.contains('in progress') ||
        value.contains('assigned') ||
        value.contains('respond')) {
      return const _UserReportView(
        phase: _UserReportPhase.dispatched,
        icon: Icons.radar,
        pill: 'EN ROUTE',
        color: Color(0xFF2563EB),
        value: 'En Route',
        pulse: false,
      );
    }
    return const _UserReportView(
      phase: _UserReportPhase.reviewing,
      icon: Icons.schedule,
      pill: 'REVIEWING',
      color: Color(0xFFD97706),
      value: 'Pending',
      pulse: true,
    );
  }
}

/// Live status of the signed-in user's incident.
///
/// Streams `incidents` for `user_id` = `auth.uid()`. `dispatched` shows
/// En Route and `assigned_unit`. `resolved` shows Closed. The Command
/// Center writes those columns; this card only reads them.
class _ReportStatusCard extends StatefulWidget {
  const _ReportStatusCard({this.onSubmitReport});

  final VoidCallback? onSubmitReport;

  @override
  State<_ReportStatusCard> createState() => _ReportStatusCardState();
}

class _ReportStatusCardState extends State<_ReportStatusCard> {
  Stream<List<Map<String, dynamic>>>? _reports;

  @override
  void initState() {
    super.initState();
    _reports = _latestReportStream();
  }

  /// The signed-in user's incidents. Realtime pushes status changes such as
  /// `dispatched` and `resolved`, including `assigned_unit`.
  Stream<List<Map<String, dynamic>>>? _latestReportStream() {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return null;
      return Supabase.instance.client
          .from('incidents')
          .stream(primaryKey: ['id'])
          .eq('user_id', userId)
          .order('created_at', ascending: false);
    } catch (_) {
      return null;
    }
  }

  /// Newest open incident, or the newest row once every report is closed.
  Map<String, dynamic>? _trackedReport(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return null;
    final sorted = [...rows]
      ..sort((a, b) {
        final aTime =
            DateTime.tryParse('${a['created_at']}') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            DateTime.tryParse('${b['created_at']}') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
    for (final row in sorted) {
      final phase = _UserReportView.fromStatus(row['status']?.toString()).phase;
      if (phase != _UserReportPhase.resolved) return row;
    }
    return sorted.first;
  }

  String _reportLabel(_UserReportView view, Map<String, dynamic>? report) {
    if (view.phase != _UserReportPhase.dispatched) return 'Report Status';
    final unit = report?['assigned_unit']?.toString().trim();
    if (unit == null || unit.isEmpty) return 'En Route';
    return unit;
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReportHistoryScreen(onSubmitReport: widget.onSubmitReport),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _reports;
    if (stream == null) {
      return _StatusTile(
        icon: _UserReportView.clear.icon,
        pillLabel: _UserReportView.clear.pill,
        pillColor: _UserReportView.clear.color,
        value: _UserReportView.clear.value,
        label: 'Report Status',
        onTap: _openHistory,
      );
    }

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final waiting =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final latest = waiting
            ? null
            : _trackedReport(snapshot.data ?? const []);
        final view = waiting
            ? null
            : (latest == null
                  ? _UserReportView.clear
                  : _UserReportView.fromStatus(latest['status']?.toString()));
        final shown = view ?? _UserReportView.clear;
        return _StatusTile(
          icon: view?.icon ?? Icons.shield_outlined,
          pillLabel: view?.pill ?? 'STATUS',
          pillColor: view?.color ?? const Color(0xFF64748B),
          pulse: view?.pulse ?? false,
          value: shown.phase == _UserReportPhase.dispatched
              ? 'En Route'
              : (view?.value ?? '…'),
          label: view == null ? 'Report Status' : _reportLabel(shown, latest),
          onTap: _openHistory,
        );
      },
    );
  }
}
