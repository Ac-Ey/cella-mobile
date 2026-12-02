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

  /// Same stage rules as [IncidentProgress.fromReport]: resolved or closed
  /// is stage 3, a dispatch status, unit, or `dispatched_at` is stage 2.
  static _UserReportView fromReport(Map<String, dynamic> report) {
    final progress = IncidentProgress.fromReport(report);
    return switch (progress.stage) {
      IncidentLifecycle.resolved => _UserReportView(
        phase: _UserReportPhase.resolved,
        icon: Icons.check_circle_outline,
        pill: progress.pill,
        color: progress.color,
        value: 'Resolved',
        pulse: false,
      ),
      IncidentLifecycle.dispatched => _UserReportView(
        phase: _UserReportPhase.dispatched,
        icon: Icons.radar,
        pill: progress.pill,
        color: progress.color,
        value: 'En Route',
        pulse: true,
      ),
      IncidentLifecycle.received => _UserReportView(
        phase: _UserReportPhase.reviewing,
        icon: Icons.schedule,
        pill: progress.pill,
        color: progress.color,
        value: 'Submitted',
        pulse: true,
      ),
    };
  }
}

/// Live status of the signed-in user's incident.
///
/// Streams `incidents` for `user_id` = `auth.uid()`. A Dispatch update
/// from cellasafe.dev moves the card from Received to Patrol En Route,
/// including `assigned_unit`, without a reload.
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

  /// The signed-in user's incidents. Realtime `UPDATE`s from Dispatch and
  /// resolve, including `assigned_unit`, arrive on this stream.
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
      final phase = _UserReportView.fromReport(row).phase;
      if (phase != _UserReportPhase.resolved) return row;
    }
    return sorted.first;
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
                  : _UserReportView.fromReport(latest));
        final shown = view ?? _UserReportView.clear;
        return _StatusTile(
          icon: view?.icon ?? Icons.shield_outlined,
          pillLabel: view?.pill ?? 'STATUS',
          pillColor: view?.color ?? const Color(0xFF64748B),
          pulse: view?.pulse ?? false,
          value: shown.phase == _UserReportPhase.dispatched
              ? 'En Route'
              : (view?.value ?? '…'),
          label: 'Report Status',
          onTap: _openHistory,
        );
      },
    );
  }
}
