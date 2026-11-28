part of '../../screens/home_screen.dart';

class _SafeWalkRoute {
  const _SafeWalkRoute(this.label);

  final String label;
}

const List<_SafeWalkRoute> _kSafeWalkRoutes = [
  _SafeWalkRoute('To Residential College (10 min)'),
  _SafeWalkRoute('To Library / Academic Block (15 min)'),
  _SafeWalkRoute('To Campus Gate / Parking (10 min)'),
];

/// Confirms a Safe Walk before writing `safe_walks`.
///
/// The student picks a destination and slides past 85%. The insert uses
/// `user_id` = `auth.uid()`. If the `destination` column is missing, the
/// request is sent again without it. cellasafe.dev lists the pending walk.
class _SafeWalkConfirmSheet extends StatefulWidget {
  const _SafeWalkConfirmSheet({required this.onStart});

  final ValueChanged<String> onStart;

  @override
  State<_SafeWalkConfirmSheet> createState() => _SafeWalkConfirmSheetState();
}

class _SafeWalkConfirmSheetState extends State<_SafeWalkConfirmSheet> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14171F) : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark ? const Color(0xFF262B38) : const Color(0xFFE2E8F0),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 16 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? const Color(0xFF10B981).withValues(alpha: 0.15)
                        : const Color(0xFFECFDF5),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        color: Color(0xFF10B981),
                        size: 34,
                      ),
                      Icon(
                        Icons.directions_walk,
                        color: Color(0xFF10B981),
                        size: 14,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Start Safe Walk?',
                        style: GoogleFonts.montserrat(
                          color: isDark
                              ? const Color(0xFFF8FAFC)
                              : const Color(0xFF1E293B),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Campus security and live geofence monitoring will track your route until you arrive safely.',
                        style: GoogleFonts.montserrat(
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            for (var i = 0; i < _kSafeWalkRoutes.length; i++) ...[
              _SafeWalkChip(
                label: _kSafeWalkRoutes[i].label,
                selected: _selected == i,
                onTap: () => setState(() => _selected = i),
              ),
              if (i != _kSafeWalkRoutes.length - 1) const SizedBox(height: 8),
            ],
            const SizedBox(height: 22),
            _SlideToStartSafeWalk(
              onConfirmed: () =>
                  widget.onStart(_kSafeWalkRoutes[_selected].label),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.montserrat(
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SafeWalkChip extends StatelessWidget {
  const _SafeWalkChip({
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
    final fill = selected
        ? (isDark
              ? const Color(0xFF10B981).withValues(alpha: 0.14)
              : const Color(0xFFECFDF5))
        : (isDark ? const Color(0xFF1C202B) : const Color(0xFFF8FAFC));
    final border = selected
        ? const Color(0xFF10B981)
        : (isDark ? const Color(0xFF2A303E) : const Color(0xFFE2E8F0));
    final textColor = selected
        ? (isDark ? const Color(0xFFFFFFFF) : const Color(0xFF0F172A))
        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155));
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.montserrat(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF10B981),
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideToStartSafeWalk extends StatefulWidget {
  const _SlideToStartSafeWalk({required this.onConfirmed});

  final VoidCallback onConfirmed;

  @override
  State<_SlideToStartSafeWalk> createState() => _SlideToStartSafeWalkState();
}

class _SlideToStartSafeWalkState extends State<_SlideToStartSafeWalk>
    with SingleTickerProviderStateMixin {
  static const double _thumbSize = 52;
  static const double _threshold = 0.85;

  late final AnimationController _release;
  double _progress = 0;
  bool _dragging = false;
  bool _done = false;
  bool _hapticArmed = true;

  @override
  void initState() {
    super.initState();
    _release =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          if (_dragging || _done) return;
          setState(() => _progress = _release.value);
        });
  }

  @override
  void dispose() {
    _release.dispose();
    super.dispose();
  }

  void _update(double delta, double maxTravel) {
    if (_done || maxTravel <= 0) return;
    _dragging = true;
    final next = (_progress + delta / maxTravel).clamp(0.0, 1.0);
    if (next >= _threshold) {
      if (_hapticArmed) {
        _hapticArmed = false;
        HapticFeedback.mediumImpact();
      }
      _finish();
      return;
    }
    _hapticArmed = true;
    setState(() => _progress = next);
  }

  void _endDrag() {
    _dragging = false;
    if (_done) return;
    _release.value = _progress;
    _release.animateTo(0, curve: Curves.easeOutCubic);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _dragging = false;
    setState(() => _progress = 1);
    Future<void>.delayed(const Duration(milliseconds: 160), () {
      if (!mounted) return;
      widget.onConfirmed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = _done || _progress >= _threshold;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel = (constraints.maxWidth - _thumbSize).clamp(
          1.0,
          double.infinity,
        );
        final dx = _progress * maxTravel;
        return SizedBox(
          height: 60,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1C202B)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF2A303E)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              Center(
                child: Opacity(
                  opacity: (1 - _progress * 1.2).clamp(0.0, 1.0),
                  child: Text(
                    'Slide to Start Safe Walk →',
                    style: GoogleFonts.montserrat(
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF475569),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: dx,
                top: 4,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) =>
                      _update(details.delta.dx, maxTravel),
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onHorizontalDragCancel: _endDrag,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: _thumbSize,
                    height: _thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: confirmed
                          ? const Color(0xFF10B981)
                          : (isDark
                                ? const Color(0xFFF8FAFC)
                                : const Color(0xFF1E293B)),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        confirmed
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        key: ValueKey(confirmed),
                        color: confirmed
                            ? const Color(0xFFFFFFFF)
                            : (isDark
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFFFFFFF)),
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
