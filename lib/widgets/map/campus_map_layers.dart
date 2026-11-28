part of '../../screens/map_screen.dart';

/// Map layers for campus geofences and live patrol dispatch.
///
/// `campus_zones` circles stay up whether or not a unit is out. Patrol
/// pins come from `patrol_units` and are drawn only when
/// `status == 'dispatched'`, so standby rows and a zero-dispatch campus
/// add no markers. The student pin is the signed-in device, not a hazard.
extension _CampusMapLayers on _MapScreenState {
  List<Widget> _campusMapLayers() {
    return [
      TileLayer(
        key: ValueKey(_currentMapStyle),
        urlTemplate: _tileUrlTemplate,
        userAgentPackageName: 'com.uitm.campussafety',
      ),
      CircleLayer(
        hitNotifier: _zoneHits,
        circles: [
          for (final zone in _riskZones)
            CircleMarker(
              point: zone.center,
              radius: zone.radius,
              useRadiusInMeter: true,
              hitValue: zone,
              color: _zoneFill(zone.riskLevel),
              borderColor: _zoneBorder(zone.riskLevel),
              borderStrokeWidth: 2,
            ),
        ],
      ),
      CircleLayer(
        circles: [
          for (final zone in _zones)
            if (_asDouble(zone['latitude']) != null &&
                _asDouble(zone['longitude']) != null &&
                _asDouble(zone['radius']) != null)
              CircleMarker(
                point: LatLng(
                  _asDouble(zone['latitude'])!,
                  _asDouble(zone['longitude'])!,
                ),
                radius: _asDouble(zone['radius'])!,
                useRadiusInMeter: true,
                color: kTitanium.withValues(alpha: 0.2),
                borderColor: kTitanium,
                borderStrokeWidth: 2,
              ),
        ],
      ),
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _patrolUnitsStream(),
        builder: (context, snapshot) {
          return MarkerLayer(
            markers: [
              if (_userLocation != null)
                Marker(
                  point: _userLocation!,
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: const _StudentMarker(),
                ),
              ..._patrolMarkers(
                snapshot.data ?? const <Map<String, dynamic>>[],
              ),
            ],
          );
        },
      ),
    ];
  }
}

/// Bottom sheet under the campus map. Monitoring itself keeps running;
/// the button only opens the incident form.
class _GeofenceStatusPanel extends StatelessWidget {
  const _GeofenceStatusPanel({
    required this.panelKey,
    required this.navClearance,
  });

  final Key? panelKey;
  final double navClearance;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + navClearance),
      child: Column(
        key: panelKey,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.security,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active Geofence',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'UiTM Perlis Campus',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const ReportScreen(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                elevation: 0,
                textStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Report Hazard'),
            ),
          ),
        ],
      ),
    );
  }
}
