part of '../../screens/home_screen.dart';

/// Row of 3 quick-access actions: Security, Safe Walk, and Peer Help.
class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow();

  /// Opens Auxiliary Police and PDRM Arau as dial options.
  void _showEmergencyContacts(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        TextStyle titleStyle(Color color) =>
            GoogleFonts.montserrat(fontWeight: FontWeight.w600, color: color);
        TextStyle subtitleStyle(Color color) =>
            GoogleFonts.montserrat(fontWeight: FontWeight.w400, color: color);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 20, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Emergency Contacts',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.security, color: Color(0xFF0A84FF)),
                  title: Text(
                    'Auxiliary Police',
                    style: titleStyle(colorScheme.onSurface),
                  ),
                  subtitle: Text(
                    '+604-988 2222',
                    style: subtitleStyle(colorScheme.onSurfaceVariant),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _makePhoneCall('+6049882222');
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.local_police,
                    color: Color(0xFFFF2D55),
                  ),
                  title: Text(
                    'PDRM Arau',
                    style: titleStyle(colorScheme.onSurface),
                  ),
                  subtitle: Text(
                    '04-986 1222',
                    style: subtitleStyle(colorScheme.onSurfaceVariant),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _makePhoneCall('049861222');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Opens the device dialer for [phoneNumber].
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      await launchUrl(launchUri);
    } catch (_) {}
  }

  /// Asks for a destination, then requires a slide before a walk starts.
  void _confirmSafeWalk(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return _SafeWalkConfirmSheet(
          onStart: (destination) {
            Navigator.of(sheetContext).pop();
            _requestSafeWalk(context, destination: destination);
          },
        );
      },
    );
  }

  /// Sends a pending safe-walk request with the student's location and phone.
  Future<void> _requestSafeWalk(
    BuildContext context, {
    String? destination,
  }) async {
    try {
      final Position location = await Geolocator.getCurrentPosition();
      if (!context.mounted) return;

      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('Sign in to request a safe walk.');
      }

      final phoneNumber = await _resolvePhoneNumber(context, userId);
      if (phoneNumber == null || phoneNumber.isEmpty || !context.mounted) {
        return;
      }

      final row = <String, dynamic>{
        'user_id': userId,
        'status': 'pending',
        'latitude': location.latitude,
        'longitude': location.longitude,
        'phone_number': phoneNumber,
      };
      try {
        await Supabase.instance.client.from('safe_walks').insert({
          ...row,
          'destination': ?destination,
        });
      } on PostgrestException catch (error) {
        final missingDestination =
            destination != null &&
            (error.code == 'PGRST204' ||
                error.message.toLowerCase().contains('destination'));
        if (!missingDestination) rethrow;
        await Supabase.instance.client.from('safe_walks').insert(row);
      }

      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Safe Walk active — Campus security is monitoring your route',
            ),
          ),
        );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('Failed to request Safe Walk: $e')),
        );
    }
  }

  /// Uses the saved auth or profile phone, or asks the student to enter one.
  Future<String?> _resolvePhoneNumber(
    BuildContext context,
    String userId,
  ) async {
    final user = Supabase.instance.client.auth.currentUser;
    final metadataPhone = user?.userMetadata?['phone_number']
        ?.toString()
        .trim();
    if (metadataPhone != null && metadataPhone.isNotEmpty) return metadataPhone;

    final authPhone = user?.phone?.trim();
    if (authPhone != null && authPhone.isNotEmpty) return authPhone;

    final profile = await Supabase.instance.client
        .from('profiles')
        .select('phone_number')
        .eq('id', userId)
        .maybeSingle();
    final savedPhone = profile?['phone_number']?.toString().trim();
    if (savedPhone != null && savedPhone.isNotEmpty) return savedPhone;

    if (!context.mounted) return null;
    return _promptForPhone(context);
  }

  Future<String?> _promptForPhone(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          title: const Text(
            'Phone Number',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'e.g., 0123456789'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final phone = controller.text.trim();
                Navigator.of(dialogContext).pop(phone.isEmpty ? null : phone);
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    ).whenComplete(controller.dispose);
  }

  /// Shows a quick reference of peer/counseling support numbers.
  void _showPeerHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        title: const Text(
          'Talk to Someone',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Campus Counseling: 04-988 2000'),
            SizedBox(height: 8),
            Text('Peer Support Hotline: 04-988 2100'),
            SizedBox(height: 8),
            Text('Available 24/7 for students in distress.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              'Close',
              style: TextStyle(
                color: Theme.of(dialogContext).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickActionCard(
              icon: Icons.phone_rounded,
              iconColor: const Color(0xFF0A84FF),
              title: 'Security',
              subtitle: 'Call Now',
              onTap: () => _showEmergencyContacts(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickActionCard(
              icon: Icons.people_alt_rounded,
              iconColor: const Color(0xFF32ADE6),
              title: 'Safe Walk',
              subtitle: 'Request',
              onTap: () => _confirmSafeWalk(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickActionCard(
              icon: Icons.favorite_rounded,
              iconColor: const Color(0xFFFF6482),
              title: 'Peer Help',
              subtitle: 'Talk to someone',
              onTap: () => _showPeerHelp(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        boxShadow: [
          BoxShadow(
            color: colorScheme.onSurface.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Material(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.primary,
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
