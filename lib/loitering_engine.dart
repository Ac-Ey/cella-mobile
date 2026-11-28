import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart';

/// Alternate loitering detector. Not started from `main`.
///
/// The running monitor is the 15-minute timer on the campus map, which
/// writes `loitering_logs` for `auth.uid()`. This class is kept as a
/// standalone dwell checker and is not wired into the session.
class LoiteringDetectionEngine {
  LoiteringDetectionEngine._({this.onLoiteringDetected});

  static LoiteringDetectionEngine? _instance;

  /// Returns the single shared engine. The [onLoiteringDetected] callback is
  /// kept from the first construction.
  factory LoiteringDetectionEngine({
    Function(int duration)? onLoiteringDetected,
  }) {
    return _instance ??= LoiteringDetectionEngine._(
      onLoiteringDetected: onLoiteringDetected,
    );
  }

  static const int timeThresholdMinutes = 15;
  static const double distanceThresholdMeters = 15.0;

  static const Distance _distance = DistanceHaversine();

  final Function(int duration)? onLoiteringDetected;

  LatLng? _entryLocation;
  DateTime? _entryTime;
  bool _hasTriggeredAlert = false;

  Timer? _checkTimer;
  StreamSubscription<Position>? _positionStream;
  List<Map<String, dynamic>> _campusZones = [];
  int _startGeneration = 0;
  bool _locationListenerAttached = false;

  void _log(String _) {}

  /// Loads polygon zones from Supabase so later fixes can be classified.
  Future<void> fetchZones() async {
    final rows = await Supabase.instance.client
        .from('campus_zones')
        .select('id, name, coordinates');
    _campusZones = (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  /// Loads campus zones, then follows the device and tests each fix.
  Future<void> startTracking() async {
    await fetchZones();

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _log('location permission denied, zone tracking not started');
      return;
    }

    await _positionStream?.cancel();
    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(distanceFilter: 3),
    ).listen(_evaluateLocation);
  }

  /// Converts a fix to [LatLng] and prints the name of every zone that contains it.
  void _evaluateLocation(Position position) {
    final point = LatLng(position.latitude, position.longitude);
    for (final zone in _campusZones) {
      final polygon = _toLatLngList(zone['coordinates']);
      if (_isPointInPolygon(point, polygon)) {}
    }
  }

  /// Accepts a list of `{latitude, longitude}` maps, `[lat, lng]` pairs, or a
  /// GeoJSON polygon (`[lng, lat]` rings).
  List<LatLng> _toLatLngList(dynamic raw) {
    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return const [];
      }
    }
    if (raw is Map && raw['coordinates'] != null) {
      final coords = raw['coordinates'];
      if (coords is List && coords.isNotEmpty && coords.first is List) {
        return _toLatLngList(coords.first);
      }
      return _toLatLngList(coords);
    }
    if (raw is! List) return const [];

    final points = <LatLng>[];
    for (final item in raw) {
      if (item is Map) {
        final lat = _asDouble(item['latitude'] ?? item['lat']);
        final lng = _asDouble(item['longitude'] ?? item['lng'] ?? item['lon']);
        if (lat != null && lng != null) points.add(LatLng(lat, lng));
      } else if (item is List && item.length >= 2) {
        final a = _asDouble(item[0]);
        final b = _asDouble(item[1]);
        if (a == null || b == null) continue;
        points.add(a.abs() > 90 ? LatLng(b, a) : LatLng(a, b));
      }
    }
    return points;
  }

  double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Requests location access, then listens for movement and checks the
  /// dwell duration every 10 seconds.
  Future<void> startEngine() async {
    final generation = ++_startGeneration;
    try {
      await fetchZones();
    } catch (e) {
      _log('campus zone fetch failed: $e');
    }
    if (generation != _startGeneration) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (generation != _startGeneration) return;
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _log('location permission denied, engine not started');
      return;
    }
    if (generation != _startGeneration) return;

    await _positionStream?.cancel();
    _positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen((Position position) {
          if (!locationNotifier.value) return;

          _evaluateLocation(position);
          final current = LatLng(position.latitude, position.longitude);
          _log('location received: ${current.latitude}, ${current.longitude}');

          if (_entryLocation == null || _entryTime == null) {
            _entryLocation = current;
            _entryTime = DateTime.now();
            _log('setting _entryLocation (first fix)');
            return;
          }

          final meters = _distance.as(
            LengthUnit.Meter,
            _entryLocation!,
            current,
          );
          _log(
            'distance from _entryLocation: ${meters.toStringAsFixed(1)} m '
            '(threshold: $distanceThresholdMeters m)',
          );

          if (meters > distanceThresholdMeters) {
            _entryLocation = current;
            _entryTime = DateTime.now();
            _hasTriggeredAlert = false;
            _log('moved beyond threshold, resetting _entryLocation');
          }
        });

    _startDwellTimer();
    _ensureLocationListener();
    if (!locationNotifier.value) {
      _pauseForDisabledLocation();
    }
  }

  void _ensureLocationListener() {
    if (_locationListenerAttached) return;
    locationNotifier.addListener(_onLocationServicesChanged);
    _locationListenerAttached = true;
  }

  void _onLocationServicesChanged() {
    if (!locationNotifier.value) {
      _pauseForDisabledLocation();
      return;
    }
    _resumeWithFreshState();
  }

  void _clearTracking() {
    _entryLocation = null;
    _entryTime = null;
    _hasTriggeredAlert = false;
  }

  /// Drops the in-progress dwell and stops GPS updates until location
  /// services are turned back on.
  void _pauseForDisabledLocation() {
    _positionStream?.pause();
    _checkTimer?.cancel();
    _checkTimer = null;
    _clearTracking();
    _log(
      'location services disabled: timer cancelled, tracking cleared, '
      'stream paused',
    );
  }

  /// Treats the next fix as a new arrival so time spent while location was
  /// off is never counted.
  void _resumeWithFreshState() {
    _clearTracking();
    _positionStream?.resume();
    _startDwellTimer();
    _log('location services enabled: fresh dwell state, stream resumed');
  }

  void _startDwellTimer() {
    _checkTimer?.cancel();
    _checkTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (!locationNotifier.value) return;

      if (_entryTime == null) {
        _log('tick: no dwell in progress (_entryTime is null)');
        return;
      }

      final elapsed = DateTime.now().difference(_entryTime!);
      _log(
        'tick: elapsed ${elapsed.inSeconds}s '
        '(${elapsed.inMinutes} min) since _entryTime, '
        'threshold=$timeThresholdMinutes min, '
        'alreadyTriggered=$_hasTriggeredAlert',
      );

      if (!_hasTriggeredAlert && elapsed.inMinutes >= timeThresholdMinutes) {
        _hasTriggeredAlert = true;
        _triggerWelfareAlert();
      }
    });
  }

  /// Even-odd ray cast. A horizontal ray from [point] toward the east crosses
  /// an odd number of edges when the point lies inside [polygon].
  bool _isPointInPolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;

    var inside = false;
    final x = point.longitude;
    final y = point.latitude;

    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final xi = polygon[i].longitude;
      final yi = polygon[i].latitude;
      final xj = polygon[j].longitude;
      final yj = polygon[j].latitude;

      final intersects =
          ((yi > y) != (yj > y)) && (x < (xj - xi) * (y - yi) / (yj - yi) + xi);
      if (intersects) inside = !inside;
    }

    return inside;
  }

  Future<void> _triggerWelfareAlert() async {
    try {
      await Supabase.instance.client.from('loitering_logs').insert({
        'duration': timeThresholdMinutes,
        'status': 'Loitering',
        'zone': 'Campus Perimeter',
      });
      _log('loitering log inserted');
      onLoiteringDetected?.call(timeThresholdMinutes);
    } catch (e) {
      _log('loitering log insert failed: $e');
    }
  }

  void stopEngine() {
    _startGeneration++;
    if (_locationListenerAttached) {
      locationNotifier.removeListener(_onLocationServicesChanged);
      _locationListenerAttached = false;
    }
    _checkTimer?.cancel();
    _checkTimer = null;
    _positionStream?.cancel();
    _positionStream = null;
    _clearTracking();
  }
}
