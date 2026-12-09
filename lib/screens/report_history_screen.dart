import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/incident_report.dart';
import '../widgets/feedback_sheet.dart';
import 'report_screen.dart';

enum _HistoryFilter { all, active, resolved }

/// Submitted, then dispatched, then resolved. The index is the active step.
enum IncidentLifecycle { received, dispatched, resolved }

/// Shared reading of an `incidents` row for the history stepper and the
/// home report tile. `assigned_unit` moves a report to Dispatched even
/// when the status text has not changed yet.
class IncidentProgress {
  const IncidentProgress({
    required this.stage,
    required this.pill,
    required this.color,
    required this.pulse,
  });

  final IncidentLifecycle stage;
  final String pill;
  final Color color;
  final bool pulse;

  int get index => stage.index;

  bool get isResolved => stage == IncidentLifecycle.resolved;

  /// Stage 3, then stage 2, otherwise stage 1.
  static IncidentProgress fromReport(Map<String, dynamic> report) {
    final incident = IncidentReport.fromMap(report);
    final rawStatus = (incident.status ?? '').trim().toLowerCase();
    final hasUnit = (incident.assignedUnit ?? '').trim().isNotEmpty;
    final hasDispatchedAt = incident.dispatchedAt != null;
    if (rawStatus == 'resolved' || rawStatus == 'closed') {
      return const IncidentProgress(
        stage: IncidentLifecycle.resolved,
        pill: 'RESOLVED',
        color: Color(0xFF10B981),
        pulse: false,
      );
    }
    if (rawStatus == 'dispatched' ||
        rawStatus == 'assigned' ||
        rawStatus == 'en_route' ||
        rawStatus == 'in_progress' ||
        hasUnit ||
        hasDispatchedAt) {
      return const IncidentProgress(
        stage: IncidentLifecycle.dispatched,
        pill: 'UNIT DISPATCHED',
        color: Color(0xFF2563EB),
        pulse: true,
      );
    }
    return const IncidentProgress(
      stage: IncidentLifecycle.received,
      pill: 'RECEIVED',
      color: Color(0xFFD97706),
      pulse: true,
    );
  }
}

enum _ReportStage { received, dispatched, resolved }

class _ReportStageView {
  const _ReportStageView({
    required this.stage,
    required this.pill,
    required this.color,
    required this.label,
    required this.pulse,
  });

  final _ReportStage stage;
  final String pill;
  final Color color;
  final String label;
  final bool pulse;

  int get index => stage.index;

  bool get isResolved => stage == _ReportStage.resolved;

  static _ReportStageView fromReport(Map<String, dynamic> report) {
    final progress = IncidentProgress.fromReport(report);
    return _ReportStageView(
      stage: switch (progress.stage) {
        IncidentLifecycle.received => _ReportStage.received,
        IncidentLifecycle.dispatched => _ReportStage.dispatched,
        IncidentLifecycle.resolved => _ReportStage.resolved,
      },
      pill: progress.pill,
      color: progress.color,
      label: switch (progress.stage) {
        IncidentLifecycle.received => 'Submitted',
        IncidentLifecycle.dispatched => 'Dispatched',
        IncidentLifecycle.resolved => 'Resolved',
      },
      pulse: progress.pulse,
    );
  }
}

/// History of the signed-in user's reports.
///
/// Streams `incidents` where `user_id` = `auth.uid()`, newest first.
/// An update from cellasafe.dev, including Dispatch, moves the stepper
/// from Submitted to Dispatched without a reload. `resolved` fills all
/// three steps.
class ReportHistoryScreen extends StatefulWidget {
  const ReportHistoryScreen({super.key, this.onSubmitReport});

  /// Switches the shell to the Report tab after this screen is closed.
  final VoidCallback? onSubmitReport;

  @override
  State<ReportHistoryScreen> createState() => _ReportHistoryScreenState();
}

class _ReportHistoryScreenState extends State<ReportHistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;
  final ValueNotifier<List<Map<String, dynamic>>> _liveRows = ValueNotifier(
    const [],
  );
  StreamSubscription<List<Map<String, dynamic>>>? _reportsSubscription;
  Timer? _pollTimer;
  bool _loading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    final stream = _reportStream();
    if (stream == null) {
      _loading = false;
    } else {
      _reportsSubscription = stream.listen(
        (rows) => _applyRows(rows, fromPoll: false),
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _hasError = _liveRows.value.isEmpty;
          });
        },
      );
    }
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _refreshFromDatabase();
    });
    _refreshFromDatabase();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _reportsSubscription?.cancel();
    _liveRows.dispose();
    super.dispose();
  }

  /// Live `incidents` rows for this student, newest first.
  Stream<List<Map<String, dynamic>>>? _reportStream() {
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

  /// Reads the same rows directly so a dropped Realtime socket still
  /// refreshes the cards within 3 seconds.
  Future<void> _refreshFromDatabase() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;
      final data = await Supabase.instance.client
          .from('incidents')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      final rows = (data as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      _applyRows(rows, fromPoll: true);
    } catch (_) {}
  }

  void _applyRows(List<Map<String, dynamic>> rows, {required bool fromPoll}) {
    if (!mounted) return;
    final next = fromPoll ? rows : _mergeStreamRows(rows);
    for (final row in next) {
      final status = (row['status'] ?? '').toString().trim().toLowerCase();
      final unit = (row['assigned_unit'] ?? '').toString().trim();
      debugPrint('Incident status=$status assigned_unit=$unit');
    }
    _liveRows.value = next;
    setState(() {
      _loading = false;
      _hasError = false;
    });
  }

  /// A stale Realtime snapshot must not move a dispatched row back to
  /// Received. A database poll replaces the list outright.
  List<Map<String, dynamic>> _mergeStreamRows(
    List<Map<String, dynamic>> incoming,
  ) {
    final current = {for (final row in _liveRows.value) '${row['id']}': row};
    return [
      for (final row in incoming) _keepAdvanced(current['${row['id']}'], row),
    ];
  }

  Map<String, dynamic> _keepAdvanced(
    Map<String, dynamic>? previous,
    Map<String, dynamic> incoming,
  ) {
    if (previous == null) return incoming;
    final previousStage = IncidentProgress.fromReport(previous).index;
    final incomingStage = IncidentProgress.fromReport(incoming).index;
    return incomingStage >= previousStage ? incoming : previous;
  }

  List<Map<String, dynamic>> _sorted(List<Map<String, dynamic>> rows) {
    final sorted = [...rows]
      ..sort((a, b) {
        final aTime = _createdAt(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = _createdAt(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
    return sorted.where((row) {
      final stage = _ReportStageView.fromReport(row);
      return switch (_filter) {
        _HistoryFilter.all => true,
        _HistoryFilter.active => !stage.isResolved,
        _HistoryFilter.resolved => stage.isResolved,
      };
    }).toList();
  }

  void _submitReport() {
    final openReport = widget.onSubmitReport;
    if (openReport != null) {
      Navigator.of(context).pop();
      openReport();
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ReportScreen()));
  }

  void _openDetail(Map<String, dynamic> report) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ReportDetailSheet(report: report, liveRows: _liveRows),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Report History')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          _FilterPills(
            selected: _filter,
            onSelected: (filter) => setState(() => _filter = filter),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildBody(colorScheme)),
        ],
      ),
    );
  }

  Widget _buildBody(ColorScheme colorScheme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_hasError && _liveRows.value.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Campus reports could not be loaded. Pull back and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    final all = _liveRows.value;
    if (all.isEmpty) {
      return _HistoryEmptyState(onSubmitReport: _submitReport);
    }
    final reports = _sorted(all);
    if (reports.isEmpty) {
      return Center(
        child: Text(
          _filter == _HistoryFilter.resolved
              ? 'No resolved reports yet.'
              : 'No active reports right now.',
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      itemCount: reports.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final report = reports[index];
        return _ReportHistoryCard(
          report: report,
          onTap: () => _openDetail(report),
        );
      },
    );
  }
}

class _FilterPills extends StatelessWidget {
  const _FilterPills({required this.selected, required this.onSelected});

  final _HistoryFilter selected;
  final ValueChanged<_HistoryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final filter in _HistoryFilter.values) ...[
            _FilterPill(
              label: switch (filter) {
                _HistoryFilter.all => 'All',
                _HistoryFilter.active => 'Active',
                _HistoryFilter.resolved => 'Resolved',
              },
              selected: filter == selected,
              onTap: () => onSelected(filter),
            ),
            if (filter != _HistoryFilter.resolved) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? const Color(0xFF2563EB)
          : (isDark ? const Color(0xFF18181B) : Colors.white),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? const Color(0xFF2563EB)
                  : (isDark ? Colors.white24 : const Color(0xFFE4E0EA)),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportHistoryCard extends StatelessWidget {
  const _ReportHistoryCard({required this.report, required this.onTap});

  final Map<String, dynamic> report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final stage = _ReportStageView.fromReport(report);
    final style = _categoryStyle(report['category']?.toString());
    final title = _categoryTitle(report['category']?.toString());
    final created = _createdAt(report);
    final cardColor = isDark ? const Color(0xFF18181B) : Colors.white;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xFFE8E4EF),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: style.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(style.icon, color: style.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _relativeTime(created),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(view: stage),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _locationLine(report),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _descriptionPreview(report['description']?.toString()),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                _ResponseStepper(view: stage),
                if (_dispatchCaption(report) != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _dispatchCaption(report)!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: stage.color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.color, required this.pulse});

  final Color color;
  final bool pulse;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.pulse) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.pulse) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    if (!widget.pulse) return dot;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1).animate(_controller),
      child: dot,
    );
  }
}

class _LiveStepDot extends StatefulWidget {
  const _LiveStepDot({
    required this.filled,
    required this.current,
    required this.pulse,
    required this.color,
    required this.idle,
  });

  final bool filled;
  final bool current;
  final bool pulse;
  final Color color;
  final Color idle;

  @override
  State<_LiveStepDot> createState() => _LiveStepDotState();
}

class _LiveStepDotState extends State<_LiveStepDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.pulse) _controller.repeat();
  }

  @override
  void didUpdateWidget(_LiveStepDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.pulse) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.current ? 14.0 : 10.0;
    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.filled ? widget.color : Colors.transparent,
        border: Border.all(
          color: widget.filled ? widget.color : widget.idle,
          width: 2,
        ),
      ),
    );
    if (!widget.pulse) return dot;
    return SizedBox(
      width: 20,
      height: 20,
      child: Stack(
        alignment: Alignment.center,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.55, end: 0).animate(_controller),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.7, end: 1.35).animate(_controller),
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.color, width: 2),
                ),
              ),
            ),
          ),
          dot,
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.view});

  final _ReportStageView view;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: view.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LiveDot(color: view.color, pulse: view.pulse),
          const SizedBox(width: 5),
          Text(
            view.pill,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: view.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResponseStepper extends StatelessWidget {
  const _ResponseStepper({required this.view});

  final _ReportStageView view;

  static const _labels = ['Submitted', 'Dispatched', 'Resolved'];

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final fill = view.color;
    final idleLine = muted.withValues(alpha: 0.25);
    return Column(
      children: [
        SizedBox(
          height: 20,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 420),
                          height: 2,
                          color: i == 0
                              ? Colors.transparent
                              : (i <= view.index ? fill : idleLine),
                        ),
                      ),
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Center(
                          child: _LiveStepDot(
                            filled: i <= view.index,
                            current: i == view.index,
                            pulse: view.pulse && i == view.index,
                            color: fill,
                            idle: muted.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 420),
                          height: 2,
                          color: i == _labels.length - 1
                              ? Colors.transparent
                              : (i < view.index ? fill : idleLine),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < _labels.length; i++)
              Expanded(
                child: Text(
                  _labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i <= view.index
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: i <= view.index ? fill : muted,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReportDetailSheet extends StatelessWidget {
  const _ReportDetailSheet({required this.report, this.liveRows});

  final Map<String, dynamic> report;
  final ValueNotifier<List<Map<String, dynamic>>>? liveRows;

  @override
  Widget build(BuildContext context) {
    final live = liveRows;
    if (live == null) return _body(context, report);
    return ValueListenableBuilder<List<Map<String, dynamic>>>(
      valueListenable: live,
      builder: (context, rows, _) {
        var current = report;
        for (final row in rows) {
          if ('${row['id']}' == '${report['id']}') {
            current = row;
            break;
          }
        }
        return _body(context, current);
      },
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> report) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final stage = _ReportStageView.fromReport(report);
    final created = _createdAt(report);
    final imageUrl = _imageUrl(report);
    final description = report['description']?.toString().trim();
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _categoryTitle(report['category']?.toString()),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _StatusPill(view: stage),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              stage.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: stage.color,
              ),
            ),
            const SizedBox(height: 18),
            _DetailRow(label: 'Report ID', value: _reportId(report)),
            _DetailRow(
              label: 'Submitted',
              value: created == null
                  ? 'Just now'
                  : DateFormat('d MMM yyyy, h:mm a').format(created.toLocal()),
            ),
            _DetailRow(label: 'Location', value: _locationLine(report)),
            _DetailRow(
              label: 'Patrol Unit',
              value: stage.index >= _ReportStage.dispatched.index
                  ? 'Dispatched'
                  : 'Awaiting dispatch',
            ),
            _DetailRow(
              label: 'Dispatched',
              value:
                  _formatStamp(IncidentReport.fromMap(report).dispatchedAt) ??
                  'Not yet',
            ),
            if (stage.isResolved)
              _DetailRow(
                label: 'Resolved',
                value: _formatStamp(report['resolved_at']) ?? 'Resolved',
              ),
            if (stage.isResolved) const RateExperienceBanner(),
            const SizedBox(height: 8),
            Text(
              'Description',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              (description == null || description.isEmpty)
                  ? 'No additional notes were added.'
                  : description,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
            if (imageUrl != null) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  imageUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryEmptyState extends StatelessWidget {
  const _HistoryEmptyState({required this.onSubmitReport});

  final VoidCallback onSubmitReport;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 52,
            color: const Color(0xFF16A34A).withValues(alpha: 0.9),
          ),
          const SizedBox(height: 16),
          Text(
            'No Reports Submitted',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Your campus report history will appear here with live patrol tracking.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: onSubmitReport,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Submit a Report',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

({IconData icon, Color color}) _categoryStyle(String? category) {
  final value = (category ?? '').toLowerCase();
  if (value.contains('sos')) {
    return (icon: Icons.emergency_rounded, color: const Color(0xFFE11D48));
  }
  if (value.contains('suspicious')) {
    return (icon: Icons.visibility_rounded, color: const Color(0xFF5E5CE6));
  }
  if (value.contains('hazard') || value.contains('facility')) {
    return (icon: Icons.report_rounded, color: const Color(0xFF059669));
  }
  if (value.contains('harass')) {
    return (icon: Icons.person_rounded, color: const Color(0xFFFF37A6));
  }
  if (value.contains('theft')) {
    return (icon: Icons.inventory_2_rounded, color: const Color(0xFFD97706));
  }
  if (value.contains('assault')) {
    return (
      icon: Icons.notifications_active_rounded,
      color: const Color(0xFFFF2D55),
    );
  }
  return (icon: Icons.shield_rounded, color: const Color(0xFF2563EB));
}

String? _formatStamp(Object? value) {
  if (value == null) return null;
  final parsed = value is DateTime ? value : DateTime.tryParse('$value');
  if (parsed == null) return null;
  return DateFormat('d MMM yyyy, h:mm a').format(parsed.toLocal());
}

String? _dispatchCaption(Map<String, dynamic> report) {
  final when = _formatStamp(IncidentReport.fromMap(report).dispatchedAt);
  if (when == null) return null;
  return 'Dispatched · $when';
}

String _categoryTitle(String? category) {
  final title = category?.trim();
  if (title == null || title.isEmpty) return 'Incident';
  return title;
}

DateTime? _createdAt(Map<String, dynamic> report) {
  return DateTime.tryParse('${report['created_at']}');
}

String _relativeTime(DateTime? created) {
  if (created == null) return 'Just now';
  final elapsed = DateTime.now().difference(created.toLocal());
  if (elapsed.inSeconds < 45) return 'Just now';
  if (elapsed.inMinutes < 60) {
    final minutes = elapsed.inMinutes;
    return minutes == 1 ? '1 min ago' : '$minutes mins ago';
  }
  if (elapsed.inHours < 24) {
    final hours = elapsed.inHours;
    return hours == 1 ? '1 hour ago' : '$hours hours ago';
  }
  return DateFormat('d MMM, h:mm a').format(created.toLocal());
}

String _locationLine(Map<String, dynamic> report) {
  final zone = report['location_zone']?.toString().trim();
  final lat = _asDouble(report['latitude'] ?? report['lat']);
  final lng = _asDouble(report['longitude'] ?? report['lng']);
  final coords = (lat != null && lng != null)
      ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
      : null;
  if (zone != null && zone.isNotEmpty && coords != null) {
    return '$zone · $coords';
  }
  if (zone != null && zone.isNotEmpty) return zone;
  if (coords != null) return coords;
  return 'UiTM Perlis Campus';
}

String _descriptionPreview(String? description) {
  final text = description?.trim();
  if (text == null || text.isEmpty) return 'No additional notes.';
  return text;
}

String _reportId(Map<String, dynamic> report) {
  final reference = report['reference_id']?.toString().trim();
  if (reference != null && reference.isNotEmpty) return reference;
  final id = report['id']?.toString().trim();
  if (id != null && id.isNotEmpty) return id;
  return 'Pending';
}

String? _imageUrl(Map<String, dynamic> report) {
  for (final key in const [
    'image_url',
    'photo_url',
    'attachment_url',
    'image',
    'photo',
    'media_url',
  ]) {
    final value = report[key]?.toString().trim();
    if (value != null &&
        (value.startsWith('http://') || value.startsWith('https://'))) {
      return value;
    }
  }
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

/// Count of this user's incidents that are still being handled.
int activeReportCount(List<Map<String, dynamic>> rows) {
  return rows
      .where((row) => !_ReportStageView.fromReport(row).isResolved)
      .length;
}

/// Live incident stream for the signed-in user, newest first.
Stream<List<Map<String, dynamic>>>? currentUserIncidentStream() {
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
