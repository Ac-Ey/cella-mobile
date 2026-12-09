import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/campus_identity.dart';
import '../theme.dart';

/// Hides the post-journey prompt for the rest of this app session.
class FeedbackPromptGate {
  FeedbackPromptGate._();

  static final ValueNotifier<bool> dismissed = ValueNotifier(false);

  static void dismiss() {
    if (!dismissed.value) dismissed.value = true;
  }
}

const List<String> _kFeedbackTags = [
  'Fast SOS Alert',
  'Accurate Campus Map',
  'Easy to Use',
  'Clean Design',
  'Safe Walk Helpful',
  'Found a Bug',
];

class _Sentiment {
  const _Sentiment(this.label, this.color);

  final String label;
  final Color color;
}

_Sentiment _sentimentFor(int stars) {
  return switch (stars) {
    1 => const _Sentiment('Needs Urgent Improvement', Color(0xFFEF4444)),
    2 => const _Sentiment('Below Expectations', Color(0xFFF97316)),
    3 => const _Sentiment('Okay, Could Be Better', Color(0xFFF59E0B)),
    4 => const _Sentiment('Great Experience', Color(0xFF14B8A6)),
    5 => const _Sentiment(
      'Love Cella! Feel Safer on Campus',
      Color(0xFF10B981),
    ),
    _ => const _Sentiment(
      'Tap a star to rate your experience',
      Color(0xFF94A3B8),
    ),
  };
}

/// Profile entry that opens the feedback sheet.
class RateFeedbackCard extends StatelessWidget {
  const RateFeedbackCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: () => showFeedbackSheet(context),
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white24
                  : Colors.black12,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: AppColors.gold,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rate & Share Feedback',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Help us improve campus safety at UiTM Perlis',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle prompt shown once per session on a finished walk or report.
class RateExperienceBanner extends StatelessWidget {
  const RateExperienceBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: FeedbackPromptGate.dismissed,
      builder: (context, dismissed, _) {
        if (dismissed) return const SizedBox.shrink();
        final colorScheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Material(
            color: AppColors.gold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                FeedbackPromptGate.dismiss();
                showFeedbackSheet(context);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: AppColors.gold,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Rate your experience',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: FeedbackPromptGate.dismiss,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Home prompt when the newest report is resolved or the newest Safe Walk
/// is completed. Dismissing it hides every copy for this session.
class CompletedJourneyPrompt extends StatefulWidget {
  const CompletedJourneyPrompt({super.key});

  @override
  State<CompletedJourneyPrompt> createState() => _CompletedJourneyPromptState();
}

class _CompletedJourneyPromptState extends State<CompletedJourneyPrompt> {
  StreamSubscription<List<Map<String, dynamic>>>? _incidents;
  StreamSubscription<List<Map<String, dynamic>>>? _walks;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    final client = Supabase.instance.client;
    _incidents = client
        .from('incidents')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .listen(_onIncidents, onError: (_) {});
    _walks = client
        .from('safe_walks')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .listen(_onWalks, onError: (_) {});
  }

  @override
  void dispose() {
    _incidents?.cancel();
    _walks?.cancel();
    super.dispose();
  }

  void _onIncidents(List<Map<String, dynamic>> rows) {
    _consider(_newest(rows), const {'resolved', 'closed'});
  }

  void _onWalks(List<Map<String, dynamic>> rows) {
    _consider(_newest(rows), const {'completed'});
  }

  void _consider(Map<String, dynamic>? row, Set<String> finished) {
    if (!mounted || row == null) return;
    final status = (row['status'] ?? '').toString().trim().toLowerCase();
    if (!finished.contains(status) || _show) return;
    setState(() => _show = true);
  }

  Map<String, dynamic>? _newest(List<Map<String, dynamic>> rows) {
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
    return sorted.first;
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    return const RateExperienceBanner();
  }
}

Future<void> showFeedbackSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _FeedbackSheet(),
  );
}

class _PastFeedback {
  const _PastFeedback({
    required this.rating,
    required this.tags,
    required this.comment,
    required this.adminReply,
    required this.createdAt,
  });

  final int rating;
  final List<String> tags;
  final String? comment;
  final String? adminReply;
  final DateTime? createdAt;

  factory _PastFeedback.fromMap(Map<String, dynamic> row) {
    final rawTags = row['tags'];
    return _PastFeedback(
      rating: row['rating'] is int
          ? row['rating'] as int
          : int.tryParse('${row['rating']}') ?? 0,
      tags: rawTags is List
          ? [
              for (final tag in rawTags)
                if (tag.toString().trim().isNotEmpty) tag.toString().trim(),
            ]
          : const [],
      comment: campusIdText(row['comment']),
      adminReply: campusIdText(row['admin_reply']),
      createdAt: DateTime.tryParse('${row['created_at']}'),
    );
  }
}

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final TextEditingController _commentController = TextEditingController();
  final Set<String> _tags = {};
  int _rating = 0;
  bool _submitting = false;
  bool _submitted = false;
  bool _historyOpen = false;
  bool _loadingHistory = true;
  List<_PastFeedback> _history = const [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _loadingHistory = false);
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('app_feedback')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _history = [
          for (final row in rows)
            _PastFeedback.fromMap(Map<String, dynamic>.from(row)),
        ];
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting || _rating == 0) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    setState(() => _submitting = true);
    try {
      Map<String, dynamic>? profile;
      try {
        profile = await Supabase.instance.client
            .from('profiles')
            .select('full_name, role, student_id, staff_id')
            .eq('id', user.id)
            .maybeSingle();
      } catch (_) {
        profile = await Supabase.instance.client
            .from('profiles')
            .select('full_name, role, student_id')
            .eq('id', user.id)
            .maybeSingle();
      }
      final info = await PackageInfo.fromPlatform();
      final staff = isStaffAccount(
        role: profile?['role']?.toString(),
        email: user.email,
      );
      final name =
          campusIdText(profile?['full_name']) ??
          campusIdText(user.userMetadata?['full_name']) ??
          (staff ? 'Staff' : 'Student');
      final universityId = preferredCampusId(
        staff: staff,
        studentId: profile?['student_id']?.toString(),
        staffId: profile?['staff_id']?.toString(),
      );
      final comment = _commentController.text.trim();
      final platform = switch (defaultTargetPlatform) {
        TargetPlatform.iOS => 'iOS',
        _ => 'Android',
      };
      await Supabase.instance.client.from('app_feedback').insert({
        'user_id': user.id,
        'user_name': name,
        'user_role': staff ? 'staff' : 'student',
        'university_id': ?universityId,
        'app_version': info.version,
        'platform': platform,
        'rating': _rating,
        'tags': _tags.toList(),
        'comment': ?campusIdText(comment),
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _submitting = false;
        _submitted = true;
      });
      await _loadHistory();
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('Could not send feedback: $error')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final colorScheme = Theme.of(context).colorScheme;
    final sentiment = _sentimentFor(_rating);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            12,
            24,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              if (_submitted)
                _ThankYou(sentiment: sentiment, rating: _rating)
              else ...[
                Text(
                  'Rate & Share Feedback',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Help us improve campus safety at UiTM Perlis',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: sentiment.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var star = 1; star <= 5; star++)
                            IconButton(
                              onPressed: () => setState(() => _rating = star),
                              icon: AnimatedScale(
                                duration: const Duration(milliseconds: 180),
                                scale: star <= _rating ? 1.12 : 1,
                                child: Icon(
                                  star <= _rating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 36,
                                  color: star <= _rating
                                      ? sentiment.color
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          sentiment.label,
                          key: ValueKey(_rating),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: sentiment.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in _kFeedbackTags)
                      FilterChip(
                        label: Text(tag),
                        selected: _tags.contains(tag),
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _tags.contains(tag)
                              ? Colors.white
                              : colorScheme.onSurface,
                        ),
                        side: BorderSide(
                          color: _tags.contains(tag)
                              ? AppColors.primary
                              : Theme.of(context).dividerColor,
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _tags.add(tag);
                            } else {
                              _tags.remove(tag);
                            }
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _commentController,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText:
                        'Tell us what worked well or what we should improve...',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _rating == 0 || _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: 0.35,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Send Feedback',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ],
              const SizedBox(height: 8),
              _PastFeedbackPanel(
                open: _historyOpen,
                loading: _loadingHistory,
                entries: _history,
                onToggle: () => setState(() => _historyOpen = !_historyOpen),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThankYou extends StatelessWidget {
  const _ThankYou({required this.sentiment, required this.rating});

  final _Sentiment sentiment;
  final int rating;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        Container(
          width: 84,
          height: 84,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: sentiment.color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.celebration_rounded,
            color: sentiment.color,
            size: 40,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Thank you',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          sentiment.label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: sentiment.color,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var star = 1; star <= 5; star++)
              Icon(
                star <= rating
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: star <= rating
                    ? sentiment.color
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                size: 22,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Your note is with the Cella team.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PastFeedbackPanel extends StatelessWidget {
  const _PastFeedbackPanel({
    required this.open,
    required this.loading,
    required this.entries,
    required this.onToggle,
  });

  final bool open;
  final bool loading;
  final List<_PastFeedback> entries;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'My Past Feedback',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        if (open) ...[
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (entries.isEmpty)
            Text(
              'You have not shared feedback yet.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final entry in entries) _PastFeedbackTile(entry: entry),
        ],
      ],
    );
  }
}

class _PastFeedbackTile extends StatelessWidget {
  const _PastFeedbackTile({required this.entry});

  final _PastFeedback entry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final sentiment = _sentimentFor(entry.rating);
    final when = entry.createdAt == null
        ? null
        : DateFormat('d MMM yyyy').format(entry.createdAt!.toLocal());
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var star = 1; star <= 5; star++)
                Icon(
                  star <= entry.rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 16,
                  color: star <= entry.rating
                      ? sentiment.color
                      : colorScheme.onSurfaceVariant,
                ),
              const Spacer(),
              if (when != null)
                Text(
                  when,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (entry.comment != null) ...[
            const SizedBox(height: 8),
            Text(
              entry.comment!,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
          ],
          if (entry.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in entry.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (entry.adminReply != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'COMMAND CENTER',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.adminReply!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
