import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vibration/vibration.dart';

import '../main.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import 'report_screen.dart';

part '../widgets/map/map_chrome.dart';
part '../widgets/map/campus_map_layers.dart';
part '../widgets/session/loitering_monitor.dart';

/// UiTM Perlis campus center used as the map's starting view.
const LatLng _kCampusCenter = LatLng(6.4486, 100.2743);

/// Base-map styles the proximity map can draw under campus overlays.
enum MapStyle { standard, satellite, terrain }

const Color _kMapControl = Color(0xFF0F172A);
const Color _kMapSheet = Color(0xFF18181B);
const Color _kMapAccent = Color(0xFF2563EB);

/// Campus map and geofence monitor.
///
/// Streams `campus_zones` for the circle overlays and `patrol_units` for
/// pins. A pin is drawn only when `status == 'dispatched'`. After the
/// student acknowledges a zone, a 20-second dwell check and a 15-minute
/// timer can insert `loitering_logs` with `user_id` = `auth.uid()`.
/// The Command Center at cellasafe.dev reads those logs.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.geofenceKey});

  final Key? geofenceKey;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  MapStyle _currentMapStyle = MapStyle.standard;
  LatLng? _userLocation;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _zonesSubscription;
  List<Map<String, dynamic>> _zones = [];
  List<_CampusZone> _riskZones = const [];
  final LayerHitNotifier<_CampusZone> _zoneHits = ValueNotifier(null);

  String? currentZoneName;
  Position? lastPosition;
  Timer? stationaryTimer;
  Timer? loiteringTimer;
  Timer? _wellnessEscalateTimer;
  String? _stationaryZoneId;
  DateTime? stationaryStartTime;
  final Set<String> _enteredZoneIds = {};
  bool hasAcknowledgedZone = false;
  bool _wellnessResolved = false;

  _CampusZone? _activeZone;

  /// Null until a GPS fix falls inside a campus zone. The first fix counts
  /// as a new detection, including when the app opens already inside.
  String? _currentActiveZoneId;
  Position? _latestPosition;
  DateTime? _lastProfileSyncAt;
  Position? _lastProfileSyncPosition;
  bool _profileSyncInFlight = false;
  bool _zoneLogicPaused = false;
  bool _awaitingWellness = false;
  BuildContext? _entryDialogContext;
  BuildContext? _wellnessDialogContext;

  @override
  void initState() {
    super.initState();
    locationNotifier.addListener(_onLocationServicesChanged);
    _startLocationTracking();
    _listenToCampusZones();
    _recheckGeofenceNow();
    _centerOnUser();
  }

  /// Centers the map on the device's current GPS position.
  Future<void> _centerOnUser() async {
    try {
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      _mapController.move(LatLng(position.latitude, position.longitude), 17.0);
    } catch (_) {}
  }

  @override
  void dispose() {
    locationNotifier.removeListener(_onLocationServicesChanged);
    _mapController.dispose();
    stationaryTimer?.cancel();
    loiteringTimer?.cancel();
    _wellnessEscalateTimer?.cancel();
    _zonesSubscription?.cancel();
    _positionSubscription?.cancel();
    _zoneHits.dispose();
    super.dispose();
  }

  /// Live `campus_zones` rows, including inserts, updates, and deletes.
  void _listenToCampusZones() {
    try {
      _zonesSubscription = Supabase.instance.client
          .from('campus_zones')
          .stream(primaryKey: ['id'])
          .listen((data) {
            if (!mounted) return;
            setState(() {
              _zones = data;
              _riskZones = _riskZonesFrom(data);
            });
            _recheckGeofenceNow();
          });
    } catch (_) {}
  }

  List<_CampusZone> _riskZonesFrom(List<Map<String, dynamic>> rows) {
    final zones = <_CampusZone>[];
    for (final data in rows) {
      final latitude =
          _asDouble(data['center_lat']) ?? _asDouble(data['latitude']);
      final longitude =
          _asDouble(data['center_lng']) ?? _asDouble(data['longitude']);
      final radius = _asDouble(data['radius']);
      if (latitude == null || longitude == null || radius == null) continue;
      zones.add(
        _CampusZone(
          id: data['id']?.toString() ?? zones.length.toString(),
          name: data['name']?.toString().trim().isNotEmpty == true
              ? data['name'].toString().trim()
              : 'Zone',
          riskLevel: data['risk_level']?.toString() ?? 'Unknown',
          center: LatLng(latitude, longitude),
          radius: radius,
        ),
      );
    }
    return zones;
  }

  void _onLocationServicesChanged() {
    if (!locationNotifier.value) {
      _positionSubscription?.cancel();
      _positionSubscription = null;
      _enteredZoneIds.clear();
      _exitZone();
      return;
    }
    _startLocationTracking();
    _recheckGeofenceNow();
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    final hit = _zoneHits.value;
    if (hit == null || hit.hitValues.isEmpty || !mounted) return;
    final zone = hit.hitValues.first;
    final risk = _riskLabel(zone.riskLevel);
    final radiusLabel = zone.radius == zone.radius.roundToDouble()
        ? zone.radius.round().toString()
        : zone.radius.toString();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('${zone.name} - $risk Risk Area (${radiusLabel}m)'),
        ),
      );
  }

  String _riskLabel(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return 'Unknown';
    text = text.replaceAll(RegExp(r'\s*risk\s*$', caseSensitive: false), '');
    if (text.isEmpty) return 'Unknown';
    return text
        .split(RegExp(r'\s+'))
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  Color _zoneFill(String risk) => _zoneBorder(risk).withValues(alpha: 0.3);

  Color _zoneBorder(String risk) {
    switch (_riskLabel(risk).toLowerCase()) {
      case 'high':
      case 'critical':
      case 'severe':
        return AppColors.accentRed;
      case 'medium':
      case 'moderate':
      case 'warning':
        return AppColors.gold;
      case 'low':
      case 'safe':
        return const Color(0xFF16A34A);
      default:
        return kTitanium;
    }
  }

  bool _isInside(_CampusZone zone, Position position) {
    return Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          zone.center.latitude,
          zone.center.longitude,
        ) <=
        zone.radius;
  }

  Future<void> _onPosition(Position position) async {
    _latestPosition = position;
    _evaluateZones(position);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      // The first successful write is immediate. The 20s / 15m throttle
      // starts only after that write lands.
      if (user != null &&
          !_profileSyncInFlight &&
          _shouldSyncProfile(position)) {
        _profileSyncInFlight = true;
        try {
          await Supabase.instance.client
              .from('profiles')
              .update({
                'last_lat': position.latitude,
                'last_lng': position.longitude,
                'last_location_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', user.id);
          _lastProfileSyncAt = DateTime.now();
          _lastProfileSyncPosition = position;
          debugPrint(
            'Profile location updated: ${position.latitude}, ${position.longitude}',
          );
        } catch (e) {
          debugPrint('Profile location error: $e');
        } finally {
          _profileSyncInFlight = false;
        }
      }
    } catch (e) {
      debugPrint('Profile location error: $e');
    }
    if (!mounted) return;
    setState(() {
      _userLocation = LatLng(position.latitude, position.longitude);
    });
  }

  /// Skips the profile write until 20 seconds have passed or the student
  /// has moved at least 15 metres.
  bool _shouldSyncProfile(Position position) {
    final syncedAt = _lastProfileSyncAt;
    final syncedPosition = _lastProfileSyncPosition;
    if (syncedAt == null || syncedPosition == null) return true;
    final moved = Geolocator.distanceBetween(
      syncedPosition.latitude,
      syncedPosition.longitude,
      position.latitude,
      position.longitude,
    );
    final elapsed = DateTime.now().difference(syncedAt);
    return elapsed >= const Duration(seconds: 20) || moved >= 15;
  }

  /// Uses the last GPS fix so a new or edited zone is checked without waiting
  /// for the phone to move.
  Future<void> _recheckGeofenceNow() async {
    var position = _latestPosition;
    if (position == null) {
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}
    }
    if (!mounted || position == null) return;
    _latestPosition = position;
    _evaluateZones(position);
  }

  _CampusZone? _zoneById(String? zoneId) {
    if (zoneId == null || zoneId.isEmpty) return null;
    for (final zone in _riskZones) {
      if (zone.id == zoneId) return zone;
    }
    return null;
  }

  /// The monitored zone must still be listed and still contain the student.
  bool _zoneStillMonitored(String? zoneId) {
    final zone = _zoneById(zoneId);
    final position = _latestPosition;
    if (zone == null || position == null) return false;
    if (_activeZone?.id != zoneId) return false;
    return _isInside(zone, position);
  }

  /// Nearest campus zone that contains [position], if any.
  _CampusZone? _matchedZone(Position position) {
    final inside = <_CampusZone>[
      for (final zone in _riskZones)
        if (_isInside(zone, position)) zone,
    ];
    if (inside.isEmpty) return null;
    inside.sort((a, b) {
      final aDistance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        a.center.latitude,
        a.center.longitude,
      );
      final bDistance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        b.center.latitude,
        b.center.longitude,
      );
      return aDistance.compareTo(bDistance);
    });
    return inside.first;
  }

  /// Notifies when the active zone id changes, including the first fix.
  void _syncZoneEntryNotification(Position position) {
    final matchedZone = _matchedZone(position);
    if (matchedZone != null && matchedZone.id != _currentActiveZoneId) {
      final previous = _zoneById(_currentActiveZoneId);
      if (previous != null) {
        NotificationService.clearZoneEntry(previous.name);
      }
      _currentActiveZoneId = matchedZone.id;
      NotificationService.showZoneEntryNotification(
        matchedZone.name,
        matchedZone.riskLevel,
      );
      return;
    }
    if (matchedZone == null && _currentActiveZoneId != null) {
      final previous = _zoneById(_currentActiveZoneId);
      if (previous != null) {
        NotificationService.clearZoneEntry(previous.name);
      }
      _currentActiveZoneId = null;
    }
  }

  void _evaluateZones(Position position) {
    final listed = {for (final zone in _riskZones) zone.id};
    if (_activeZone != null && !listed.contains(_activeZone!.id)) {
      _exitZone();
    }

    if (!locationNotifier.value) return;

    if (!_zoneLogicPaused) {
      if (_activeZone != null && !_isInside(_activeZone!, position)) {
        _exitZone();
      }

      final inside = <_CampusZone>[
        for (final zone in _riskZones)
          if (_isInside(zone, position)) zone,
      ];
      final insideIds = {for (final zone in inside) zone.id};
      final departed = _enteredZoneIds
          .where((id) => !listed.contains(id) || !insideIds.contains(id))
          .toList();
      for (final id in departed) {
        _enteredZoneIds.remove(id);
        if (_activeZone?.id == id) _exitZone();
      }

      final fresh = inside
          .where((zone) => !_enteredZoneIds.contains(zone.id))
          .toList();
      if (fresh.isEmpty) {
        if (_activeZone != null && hasAcknowledgedZone && !_awaitingWellness) {
          _checkStationary(position);
        }
      } else {
        fresh.sort((a, b) {
          final aDistance = Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            a.center.latitude,
            a.center.longitude,
          );
          final bDistance = Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            b.center.latitude,
            b.center.longitude,
          );
          return aDistance.compareTo(bDistance);
        });
        for (final zone in fresh) {
          _enteredZoneIds.add(zone.id);
        }
        _enterZone(fresh.first, position);
        _startLoiteringTimer();
      }
    }

    _syncZoneEntryNotification(position);
  }

  void _enterZone(_CampusZone zone, Position position) {
    stationaryTimer?.cancel();
    stationaryTimer = null;
    stationaryStartTime = null;
    _stationaryZoneId = null;
    _wellnessResolved = false;
    currentZoneName = zone.name;
    _activeZone = zone;
    hasAcknowledgedZone = false;
    lastPosition = position;
    _zoneLogicPaused = true;
    _vibrateForZoneEntry();

    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final inForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (!mounted || !inForeground) {
      hasAcknowledgedZone = true;
      _zoneLogicPaused = false;
      return;
    }

    BuildContext? shownDialog;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (dialogContext) {
        shownDialog = dialogContext;
        _entryDialogContext = dialogContext;
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return _GlassDialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _GlowIcon(
                icon: Icons.security_rounded,
                color: Color(0xFF00E5FF),
              ),
              const SizedBox(height: 20),
              Text(
                'Entering Zone',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Restricted Area',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    hasAcknowledgedZone = true;
                    _zoneLogicPaused = false;
                    _entryDialogContext = null;
                    Navigator.pop(dialogContext);
                  },
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: Colors.transparent,
                    foregroundColor: const Color(0xFF00E5FF),
                    side: const BorderSide(color: Color(0xFF00E5FF)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    'I Understand',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF00E5FF),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (_entryDialogContext != null && _entryDialogContext != shownDialog) {
        return;
      }
      _entryDialogContext = null;
      if (!hasAcknowledgedZone) _zoneLogicPaused = false;
    });
  }

  /// Two strong pulses. Falls back to haptics when the device has no vibrator.
  Future<void> _vibrateForZoneEntry() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('vibrate_on_geofence', true);
    } catch (_) {}
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(pattern: [0, 400, 200, 400]);
        return;
      }
    } catch (_) {}
    for (var pulse = 0; pulse < 2; pulse++) {
      await HapticFeedback.heavyImpact();
      if (pulse == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  NotificationDetails _geofenceAlertDetails({String? icon}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        kGeofenceAlertsChannelId,
        kGeofenceAlertsChannelName,
        channelDescription: 'Alerts when you enter a monitored campus zone',
        importance: Importance.max,
        priority: Priority.high,
        enableVibration: true,
        vibrationPattern: Int64List.fromList(const [0, 400, 200, 400]),
        icon: icon,
        color: const Color(0xFF00E5FF),
      ),
    );
  }

  void _setLoiteringState(VoidCallback update) {
    if (!mounted) return;
    setState(update);
  }

  void _triggerEmergency() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Emergency alert sent to campus security'),
        ),
      );
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (context) => const ReportScreen()));
  }

  void _exitZone() {
    final leavingName = currentZoneName;
    final leavingId = _activeZone?.id;
    if (leavingName != null) NotificationService.clearZoneEntry(leavingName);
    if (leavingId != null) _enteredZoneIds.remove(leavingId);
    _currentActiveZoneId = null;
    stationaryTimer?.cancel();
    stationaryTimer = null;
    loiteringTimer?.cancel();
    loiteringTimer = null;
    _wellnessEscalateTimer?.cancel();
    _wellnessEscalateTimer = null;
    stationaryStartTime = null;
    _stationaryZoneId = null;
    currentZoneName = null;
    _activeZone = null;
    hasAcknowledgedZone = false;
    lastPosition = null;
    _awaitingWellness = false;
    _wellnessResolved = false;
    _zoneLogicPaused = false;
    _dismissCheckInDialog();
  }

  void _dismissCheckInDialog() {
    final wellness = _wellnessDialogContext;
    final entry = _entryDialogContext;
    _wellnessDialogContext = null;
    _entryDialogContext = null;
    if (wellness != null && wellness.mounted) {
      Navigator.of(wellness, rootNavigator: true).maybePop();
      return;
    }
    if (entry != null && entry.mounted) {
      Navigator.of(entry, rootNavigator: true).maybePop();
    }
  }

  /// Requests location permission, then moves the student marker as GPS
  /// fixes arrive and runs the zone entry, stationary, and loitering checks.
  Future<void> _startLocationTracking() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      await _positionSubscription?.cancel();
      final LocationSettings locationSettings = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
              intervalDuration: const Duration(seconds: 4),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'Cella Campus Safety Active',
                notificationText:
                    'Monitoring campus zones while you are on campus.',
                notificationChannelName: 'Cella Campus Safety',
                notificationIcon: AndroidResource(
                  name: 'ic_stat_cella',
                  defType: 'drawable',
                ),
                setOngoing: true,
                enableWakeLock: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
            );
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: locationSettings,
      ).listen(_onPosition);
    } catch (_) {}
  }

  /// Live `patrol_units` rows, or `null` when Supabase has not been
  /// initialized (for example in widget tests) so the map still renders
  /// the student pin. Standby units are filtered out before drawing.
  Stream<List<Map<String, dynamic>>>? _patrolUnitsStream() {
    try {
      return Supabase.instance.client
          .from('patrol_units')
          .stream(primaryKey: ['id']);
    } catch (_) {
      return null;
    }
  }

  String get _tileUrlTemplate {
    switch (_currentMapStyle) {
      case MapStyle.standard:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case MapStyle.satellite:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case MapStyle.terrain:
        return 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
    }
  }

  void _openMapTerrainSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _kMapSheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return _MapTerrainSheet(
          current: _currentMapStyle,
          onSelect: (style) {
            setState(() => _currentMapStyle = style);
            Navigator.of(sheetContext).pop();
          },
        );
      },
    );
  }

  /// Reads a numeric latitude or longitude from a Supabase row.
  double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// One marker per dispatched patrol. Standby units and repeated rows are
  /// omitted, so a campus with no active dispatch draws no patrol pins.
  List<Marker> _patrolMarkers(List<Map<String, dynamic>> rows) {
    final markers = <Marker>[];
    final seen = <String>{};
    for (final row in rows) {
      final status = row['status']?.toString().trim().toLowerCase();
      if (status != 'dispatched') continue;
      final id = row['id']?.toString().trim();
      if (id != null && id.isNotEmpty && !seen.add(id)) continue;
      final latitude = _asDouble(row['lat'] ?? row['latitude']);
      final longitude = _asDouble(row['lng'] ?? row['longitude']);
      if (latitude == null || longitude == null) continue;
      markers.add(
        Marker(
          point: LatLng(latitude, longitude),
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: const _PatrolMarker(),
        ),
      );
    }
    return markers;
  }

  @override
  Widget build(BuildContext context) {
    // The parent shell uses extendBody, so the floating nav draws over the
    // bottom of this screen. Only that bar's height is reserved, so the
    // panel can hug its content and leave the rest of the map visible.
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final navClearance = 68 + math.max(bottomInset, 12);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _MapTitleBar(),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _kCampusCenter,
                    initialZoom: 15,
                    onTap: _onMapTap,
                  ),
                  children: _campusMapLayers(),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: _MapLayerButton(onPressed: _openMapTerrainSheet),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton(
                    onPressed: _centerOnUser,
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
          _GeofenceStatusPanel(
            panelKey: widget.geofenceKey,
            navClearance: navClearance.toDouble(),
          ),
        ],
      ),
    );
  }
}
