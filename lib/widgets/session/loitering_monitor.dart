part of '../../screens/map_screen.dart';

/// Spatial-temporal loitering monitor for the signed-in student.
///
/// After the student acknowledges a `campus_zones` entry, movement under
/// 5 metres arms a 20-second wellness check. Staying inside the same zone
/// for 15 minutes writes `loitering_logs` with `user_id` = `auth.uid()`.
/// The Command Center at cellasafe.dev reads that table under RLS.
extension _LoiteringMonitor on _MapScreenState {
  void _checkStationary(Position position) {
    final anchor = lastPosition;
    if (anchor == null) {
      lastPosition = position;
      return;
    }

    final moved = Geolocator.distanceBetween(
      anchor.latitude,
      anchor.longitude,
      position.latitude,
      position.longitude,
    );
    if (moved < 5) {
      stationaryStartTime ??= DateTime.now();
      _stationaryZoneId ??= _activeZone?.id;
      stationaryTimer ??= Timer(
        const Duration(seconds: 20),
        _onStationaryElapsed,
      );
    } else if (moved > 5) {
      stationaryTimer?.cancel();
      stationaryTimer = null;
      stationaryStartTime = null;
      _stationaryZoneId = null;
      lastPosition = position;
    }
  }

  void _onStationaryElapsed() {
    stationaryTimer = null;
    final zoneId = _stationaryZoneId ?? _activeZone?.id;
    if (!_zoneStillMonitored(zoneId)) {
      if (_activeZone != null && _zoneById(_activeZone!.id) == null) {
        _exitZone();
      }
      return;
    }
    if (!mounted ||
        !hasAcknowledgedZone ||
        _awaitingWellness ||
        _wellnessResolved) {
      return;
    }

    final latest = _latestPosition;
    final active = _activeZone;
    if (latest == null || active == null || !_isInside(active, latest)) {
      _exitZone();
      return;
    }

    _awaitingWellness = true;
    var isDialogActive = true;
    _wellnessEscalateTimer?.cancel();
    _wellnessEscalateTimer = Timer(const Duration(seconds: 10), () async {
      if (!isDialogActive) return;
      isDialogActive = false;
      if (!_zoneStillMonitored(_activeZone?.id)) {
        if (mounted) _exitZone();
        return;
      }

      if (_wellnessDialogContext != null && _wellnessDialogContext!.mounted) {
        Navigator.pop(_wellnessDialogContext!);
      }

      try {
        await Supabase.instance.client.from('loitering_logs').insert({
          'user_id': Supabase.instance.client.auth.currentUser?.id,
          'zone': currentZoneName,
          'latitude': latest.latitude,
          'longitude': latest.longitude,
          'status': 'Active',
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('DB Error: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }

      if (mounted) {
        _setLoiteringState(() {
          _awaitingWellness = false;
          _wellnessDialogContext = null;
        });
      }
    });

    flutterLocalNotificationsPlugin.show(
      id: 0,
      title: 'Safety Check',
      body: 'You have stopped moving in a restricted zone. Are you okay?',
      notificationDetails: _geofenceAlertDetails(),
    );

    BuildContext? shownDialog;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (dialogContext) {
        shownDialog = dialogContext;
        _wellnessDialogContext = dialogContext;
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final ink = isDark ? Colors.white : Colors.black;
        return _GlassDialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _GlowIcon(
                icon: Icons.health_and_safety_rounded,
                color: Color(0xFFFF2D55),
              ),
              const SizedBox(height: 20),
              Text(
                'Safety Check',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You have stopped moving. Are you okay?',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () {
                    isDialogActive = false;
                    _wellnessEscalateTimer?.cancel();
                    _wellnessResolved = true;
                    _awaitingWellness = false;
                    _wellnessDialogContext = null;
                    Navigator.pop(dialogContext);

                    Supabase.instance.client.from('loitering_logs').insert({
                      'user_id': Supabase.instance.client.auth.currentUser?.id,
                      'zone': currentZoneName,
                      'latitude': latest.latitude,
                      'longitude': latest.longitude,
                      'status': 'Active',
                    });
                    _triggerEmergency();
                  },
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: const Color(0xFFFF2D55),
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'SEND HELP',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () {
                    isDialogActive = false;
                    _wellnessEscalateTimer?.cancel();
                    _wellnessResolved = true;
                    _awaitingWellness = false;
                    _wellnessDialogContext = null;
                    Navigator.pop(dialogContext);
                    _startLoiteringTimer();
                  },
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: Colors.transparent,
                    foregroundColor: ink,
                    side: BorderSide(
                      color: Colors.grey.withValues(alpha: 0.45),
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    "I'M SAFE",
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w700,
                      color: ink,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (_wellnessDialogContext != null &&
          _wellnessDialogContext != shownDialog) {
        return;
      }
      _wellnessDialogContext = null;
      _awaitingWellness = false;
    });
  }

  void _startLoiteringTimer() {
    loiteringTimer?.cancel();
    final zoneId = _activeZone?.id;
    loiteringTimer = Timer(const Duration(minutes: 15), () {
      loiteringTimer = null;
      if (!_zoneStillMonitored(zoneId)) return;
      _logLoitering();
    });
  }

  Future<void> _logLoitering() async {
    final zoneName = currentZoneName;
    final active = _activeZone;
    final position = _latestPosition ?? lastPosition;
    if (zoneName == null || active == null || position == null) return;
    if (!_isInside(active, position)) return;

    try {
      await Supabase.instance.client.from('loitering_logs').insert({
        'user_id': Supabase.instance.client.auth.currentUser?.id,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'zone': zoneName,
      });
    } catch (_) {}
  }
}
