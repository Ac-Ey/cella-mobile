part of '../../screens/map_screen.dart';

/// Rounded control that opens the map style selector.
class _MapLayerButton extends StatelessWidget {
  const _MapLayerButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _kMapControl,
      elevation: 6,
      shadowColor: Colors.black54,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: const Icon(Icons.layers_outlined, color: Colors.white),
        ),
      ),
    );
  }
}

/// Compact chooser for street, satellite, and terrain base maps.
class _MapTerrainSheet extends StatelessWidget {
  const _MapTerrainSheet({required this.current, required this.onSelect});

  final MapStyle current;
  final ValueChanged<MapStyle> onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Map Terrain',
              style: GoogleFonts.montserrat(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _MapStyleTile(
                  title: 'Default',
                  subtitle: 'Street & Campus layout',
                  icon: Icons.map_outlined,
                  swatch: const [Color(0xFFF4F4F5), Color(0xFFD4D4D8)],
                  selected: current == MapStyle.standard,
                  onTap: () => onSelect(MapStyle.standard),
                ),
                const SizedBox(width: 10),
                _MapStyleTile(
                  title: 'Satellite',
                  subtitle: 'Aerial imagery of UiTM Perlis',
                  icon: Icons.satellite_alt_outlined,
                  swatch: const [Color(0xFF14532D), Color(0xFF1C1917)],
                  selected: current == MapStyle.satellite,
                  onTap: () => onSelect(MapStyle.satellite),
                ),
                const SizedBox(width: 10),
                _MapStyleTile(
                  title: 'Terrain',
                  subtitle: 'Elevation & topography',
                  icon: Icons.terrain_outlined,
                  swatch: const [Color(0xFF78716C), Color(0xFF365314)],
                  selected: current == MapStyle.terrain,
                  onTap: () => onSelect(MapStyle.terrain),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MapStyleTile extends StatelessWidget {
  const _MapStyleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> swatch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: _kMapControl,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? _kMapAccent
                    : Colors.white.withValues(alpha: 0.12),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    Container(
                      height: 64,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: swatch,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: swatch.first.computeLuminance() > 0.5
                            ? const Color(0xFF18181B)
                            : Colors.white,
                        size: 22,
                      ),
                    ),
                    if (selected)
                      const Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          Icons.check_circle,
                          color: _kMapAccent,
                          size: 18,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact title so the map still reads as the Campus Zones tab and stays
/// clear of the status bar.
class _MapTitleBar extends StatelessWidget {
  const _MapTitleBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PROXIMITY MAP',
                style: TextStyle(
                  color: headerForeground(context).withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Campus Zones',
                style: TextStyle(
                  color: headerForeground(context),
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One configured campus safety zone drawn as a circle on the proximity map.
class _CampusZone {
  const _CampusZone({
    required this.id,
    required this.name,
    required this.riskLevel,
    required this.center,
    required this.radius,
  });

  final String id;
  final String name;
  final String riskLevel;
  final LatLng center;
  final double radius;

  @override
  bool operator ==(Object other) => other is _CampusZone && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Apple Maps-style location dot for the student's live location.
class _StudentMarker extends StatelessWidget {
  const _StudentMarker();

  @override
  Widget build(BuildContext context) {
    final dot = Theme.of(context).colorScheme.primary;
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dot.withValues(alpha: 0.2),
      ),
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dot,
          border: Border.all(
            color: Theme.of(context).colorScheme.surface,
            width: 3,
          ),
        ),
      ),
    );
  }
}

/// Flat circular patrol marker, without a text label.
class _PatrolMarker extends StatelessWidget {
  const _PatrolMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.indigo,
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: const Icon(Icons.directions_car, color: Colors.white, size: 20),
    );
  }
}

/// Frosted dialog shell shared by the geofence entry and safety check prompts.
class _GlassDialog extends StatelessWidget {
  const _GlassDialog({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlowIcon extends StatelessWidget {
  const _GlowIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.14),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.55),
            blurRadius: 28,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(icon, color: color, size: 36),
    );
  }
}
