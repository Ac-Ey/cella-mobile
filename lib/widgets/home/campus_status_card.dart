part of '../../screens/home_screen.dart';

/// Live 2x2 grid of key campus safety metrics.
///
/// The patrol count is the live dispatched total from `patrol_units`, with
/// `system_status.active_patrols` as the fallback. The fourth tile tracks
/// the signed-in user's active incident.
class _SystemStatusSection extends StatelessWidget {
  const _SystemStatusSection({
    required this.isConnected,
    required this.activePatrols,
    this.onOpenReport,
  });

  final bool isConnected;
  final int activePatrols;
  final VoidCallback? onOpenReport;

  /// Opens a rounded bottom sheet with a short dummy status report for the
  /// tapped tile.
  void _showDetailSheet(BuildContext context, String title, String detail) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colorScheme = theme.colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                detail,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  style: TextButton.styleFrom(
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    foregroundColor: colorScheme.onSurface,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.card),
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SYSTEM STATUS',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            isConnected
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Live',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.wifi_off, color: Colors.red, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'OFFLINE - SOS Restricted',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatusTile(
                icon: Icons.wifi_rounded,
                value: 'Operational',
                label: 'Campus Network',
                onTap: () => _showDetailSheet(
                  context,
                  'Campus Network',
                  'All access points are online. Average latency: 12ms. '
                      'No outages reported in the last 24 hours.',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatusTile(
                icon: Icons.podcasts_rounded,
                value: 'All Active',
                label: 'Emergency Lines',
                onTap: () => _showDetailSheet(
                  context,
                  'Emergency Lines',
                  'All 6 emergency call boxes across campus are active and '
                      'connected to the security dispatch center.',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatusTile(
                icon: Icons.shield_rounded,
                value: '$activePatrols Active',
                label: 'Patrol Units',
                onTap: () => _showDetailSheet(
                  context,
                  'Patrol Units',
                  activePatrols == 1
                      ? '1 patrol unit is dispatched on campus right now.'
                      : '$activePatrols patrol units are dispatched on campus right now.',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _ReportStatusCard(onSubmitReport: onOpenReport)),
          ],
        ),
      ],
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    this.pillLabel = 'OK',
    this.pillColor = const Color(0xFF16A34A),
    this.pulse = false,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;
  final String pillLabel;
  final Color pillColor;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  pulse
                      ? _PulsingStatusIcon(icon: icon, color: pillColor)
                      : Icon(icon, size: 16, color: pillColor),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      pillLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: pillColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PulsingStatusIcon extends StatefulWidget {
  const _PulsingStatusIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  State<_PulsingStatusIcon> createState() => _PulsingStatusIconState();
}

class _PulsingStatusIconState extends State<_PulsingStatusIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1).animate(_controller),
      child: Icon(widget.icon, size: 16, color: widget.color),
    );
  }
}
