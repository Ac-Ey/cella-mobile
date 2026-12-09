part of '../../screens/home_screen.dart';

/// Two-second hold that files an SOS.
///
/// The ring fills from 0 to 1 over 2 seconds. Releasing early reverses
/// it and sends nothing. At 1.0 the button inserts an `incidents` row
/// (`category` SOS Emergency, `user_id` = `auth.uid()`) and starts the
/// siren. Campus Security sees that row in the Command Center.
class _SosButton extends StatefulWidget {
  const _SosButton({super.key});

  @override
  State<_SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<_SosButton>
    with SingleTickerProviderStateMixin {
  bool _isHoldingSos = false;
  bool _dispatching = false;
  final AudioPlayer _audioPlayer = AudioPlayer();
  late final AnimationController _sosHoldController;

  @override
  void initState() {
    super.initState();
    _sosHoldController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _completeSosHold();
            }
          });
  }

  @override
  void dispose() {
    _sosHoldController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _beginSosHold() {
    if (!mounted || _dispatching || _isHoldingSos) return;
    setState(() => _isHoldingSos = true);
    _sosHoldController.forward(from: 0);
    HapticFeedback.mediumImpact();
  }

  void _cancelSosHold() {
    if (!mounted || _dispatching) return;
    if (_isHoldingSos) {
      setState(() => _isHoldingSos = false);
    }
    if (_sosHoldController.value == 0) return;
    _sosHoldController.reverse();
  }

  void _completeSosHold() {
    if (!mounted || _dispatching) return;
    _dispatching = true;
    setState(() => _isHoldingSos = false);
    Future<void>.microtask(() {
      if (!mounted) return;
      _sosHoldController.value = 0;
      _onLongPress().whenComplete(() => _dispatching = false);
    });
  }

  Future<void> _playSirenSound() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('play_siren', true);

      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(
        AssetSource('siren.mp3'),
        position: const Duration(seconds: 9),
      );
    } catch (_) {}
  }

  Future<void> _stopSirenSound() async {
    try {
      await _audioPlayer.stop();
    } catch (_) {}
  }

  Future<void> _onLongPress() async {
    if (!mounted) return;
    await _playSirenSound();
    await HapticFeedback.heavyImpact();
    if (!mounted) {
      await _stopSirenSound();
      return;
    }

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SOS Triggered! Sending location...'),
          backgroundColor: Colors.red,
        ),
      );

      final position = await Geolocator.getCurrentPosition(
        // ignore: deprecated_member_use
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) {
        await _stopSirenSound();
        return;
      }
      final userId = Supabase.instance.client.auth.currentUser?.id;

      await ensureCurrentUserProfile();
      final reporter = await currentIncidentReporterFields();
      await Supabase.instance.client.from('incidents').insert({
        'user_id': userId,
        'reference_id': 'RPT-SOS-${DateTime.now().millisecondsSinceEpoch}',
        'category': 'SOS Emergency',
        'location_zone': 'UiTM Perlis Campus',
        'description': 'Emergency SOS triggered from mobile app',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'status': 'Active',
        'is_anonymous': false,
        ...reporter,
      });
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          final colorScheme = Theme.of(context).colorScheme;
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: colorScheme.surface,
            elevation: 10,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emergency_share_rounded,
                      color: Colors.redAccent,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'SOS ACTIVATED',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.redAccent,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your exact location has been beamed to Campus Security.\n\nHelp is on the way. Please stay calm and remain in a safe area.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: colorScheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        _stopSirenSound();
                        Navigator.of(context).pop();
                      },
                      child: const Text(
                        'I UNDERSTAND',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      await _stopSirenSound();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final buttonColor = isDark ? Colors.white : const Color(0xFF2D3748);
    final contentColor = isDark ? const Color(0xFF2D3748) : Colors.white;
    return SizedBox(
      width: 176,
      height: 176,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _beginSosHold(),
        onTapUp: (_) => _cancelSosHold(),
        onTapCancel: _cancelSosHold,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _sosHoldController,
              builder: (context, _) {
                return CustomPaint(
                  size: const Size.square(176),
                  painter: _SosHoldRingPainter(
                    progress: _sosHoldController.value,
                  ),
                );
              },
            ),
            AnimatedScale(
              scale: _isHoldingSos ? 0.95 : 1,
              duration: const Duration(milliseconds: 120),
              child: Container(
                width: 156,
                height: 156,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: buttonColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 12,
                      spreadRadius: 2,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bolt_rounded, color: contentColor, size: 34),
                    const SizedBox(height: 4),
                    Text(
                      'SOS',
                      style: GoogleFonts.montserrat(
                        color: contentColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Track plus the crimson arc that fills while the SOS button is held.
class _SosHoldRingPainter extends CustomPainter {
  const _SosHoldRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 5.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = Colors.grey.withValues(alpha: 0.18);
    canvas.drawCircle(center, radius, track);
    if (progress <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFEF4444);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _SosHoldRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
