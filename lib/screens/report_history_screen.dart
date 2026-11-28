import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'report_screen.dart';

enum _HistoryFilter { all, active, resolved }

enum _ReportStage { reviewing, dispatched, resolved }

class _ReportStageView {
  const _ReportStageView({
    required this.stage,
    required this.pill,
    required this.color,
    required this.label,
  });

  final _ReportStage stage;
  final String pill;
  final Color color;
  final String label;

  int get index => stage.index;

  bool get isResolved => stage == _ReportStage.resolved;

  static _ReportStageView fromStatus(String? status) {
    final value = (status ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');
    if (value.contains('resolv') ||
        value.contains('clos') ||
        value == 'completed' ||
        value == 'done') {
      return const _ReportStageView(
        stage: _ReportStage.resolved,
        pill: 'CLOSED',
        color: Color(0xFF059669),
        label: 'Resolved',
      );
    }
    if (value.contains('dispatch') ||
        value.contains('en route') ||
        value.contains('in progress') ||
        value.contains('assigned') ||
        value.contains('respond')) {
      return const _ReportStageView(
        stage: _ReportStage.dispatched,
        pill: 'EN ROUTE',
        color: Color(0xFF2563EB),
        label: 'Dispatched',
      );
    }
    return const _ReportStageView(
      stage: _ReportStage.reviewing,
      pill: 'REVIEWING',
      color: Color(0xFFD97706),
      label: 'Pending',
    );
  }
}

/// History of the signed-in user's reports.
///
/// Streams `incidents` where `user_id` = `auth.uid()`, newest first.
/// A `dispatched` update from cellasafe.dev shows the assigned patrol
/// and `dispatched_at`. `resolved` closes the stepper.
class ReportHistoryScreen extends StatefulWidget {
  const ReportHistoryScreen({super.key, this.onSubmitReport});

  /// Switches the shell to the Report tab after this screen is closed.
  final VoidCallback? onSubmitReport;

  @override
  State<ReportHistoryScreen> createState() => _ReportHistoryScreenState();
}

class _ReportHistoryScreenState extends State<ReportHistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;
  Stream<List<Map<String, dynamic>>>? _reports;

  @override
  void initState() {
    super.initState();
    _reports = _reportStream();
  }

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

  List<Map<String, dynamic>> _sorted(List<Map<String, dynamic>> rows) {
    final sorted = [...rows]
      ..sort((a, b) {
        final aTime = _createdAt(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = _createdAt(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
    return sorted.where((row) {
      final stage = _ReportStageView.fromStatus(row['status']?.toString());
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
      builder: (_) => _ReportDetailSheet(report: report, reports: _reports),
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
    final stream = _reports;
    if (stream == null) {
      return _HistoryEmptyState(onSubmitReport: _submitReport);
    }
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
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
        final waiting =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        if (waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data ?? const <Map<String, dynamic>>[];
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
    final stage = _ReportStageView.fromStatus(report['status']?.toString());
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
                _ResponseStepper(view: stage, unitName: _assignedUnit(report)),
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
      child: Text(
        view.pill,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: view.color,
        ),
      ),
    );
  }
}

class _ResponseStepper extends StatelessWidget {
  const _ResponseStepper({required this.view, this.unitName});

  final _ReportStageView view;
  final String? unitName;

  static const _labels = ['Submitted', 'Dispatched', 'Resolved'];

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final fill = view.isResolved
        ? const Color(0xFF059669)
        : const Color(0xFF2563EB);
    return Row(
      children: [
        for (var i = 0; i < _labels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == 0
                            ? Colors.transparent
                            : (i <= view.index
                                  ? fill
                                  : muted.withValues(alpha: 0.25)),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      width: i == view.index ? 14 : 10,
                      height: i == view.index ? 14 : 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= view.index ? fill : Colors.transparent,
                        border: Border.all(
                          color: i <= view.index
                              ? fill
                              : muted.withValues(alpha: 0.4),
                          width: 2,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == _labels.length - 1
                            ? Colors.transparent
                            : (i < view.index
                                  ? fill
                                  : muted.withValues(alpha: 0.25)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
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
                if (i == 1 && unitName != null && i <= view.index) ...[
                  const SizedBox(height: 2),
                  Text(
                    unitName!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: fill,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReportDetailSheet extends StatelessWidget {
  const _ReportDetailSheet({required this.report, this.reports});

  final Map<String, dynamic> report;
  final Stream<List<Map<String, dynamic>>>? reports;

  @override
  Widget build(BuildContext context) {
    final stream = reports;
    if (stream == null) return _body(context, report);
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        var current = report;
        for (final row in snapshot.data ?? const <Map<String, dynamic>>[]) {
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
    final stage = _ReportStageView.fromStatus(report['status']?.toString());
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
              value: _assignedUnit(report) ?? 'Awaiting dispatch',
            ),
            _DetailRow(
              label: 'Dispatched',
              value: _formatStamp(report['dispatched_at']) ?? 'Not yet',
            ),
            if (stage.isResolved)
              _DetailRow(
                label: 'Resolved',
                value: _formatStamp(report['resolved_at']) ?? 'Closed',
              ),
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

String? _assignedUnit(Map<String, dynamic> report) {
  final unit = report['assigned_unit']?.toString().trim();
  if (unit == null || unit.isEmpty || unit == 'null') return null;
  return unit;
}

String? _formatStamp(Object? value) {
  final parsed = DateTime.tryParse('$value');
  if (parsed == null) return null;
  return DateFormat('d MMM yyyy, h:mm a').format(parsed.toLocal());
}

String? _dispatchCaption(Map<String, dynamic> report) {
  final unit = _assignedUnit(report);
  final when = _formatStamp(report['dispatched_at']);
  if (unit == null && when == null) return null;
  if (unit != null && when != null) return '$unit · $when';
  return unit ?? when;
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
      .where(
        (row) =>
            !_ReportStageView.fromStatus(row['status']?.toString()).isResolved,
      )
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
