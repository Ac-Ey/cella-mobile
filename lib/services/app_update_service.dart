import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';

/// Compares the installed app with `app_config` id 1 and offers the APK.
class AppUpdateService {
  AppUpdateService._();

  static bool _settled = false;

  /// Runs once after Home is on screen. A failed request can run again.
  static Future<void> checkOnStartup(BuildContext context) async {
    if (_settled || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final row = await Supabase.instance.client
          .from('app_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (!context.mounted) return;
      if (row == null) {
        _settled = true;
        return;
      }

      final latest = row['latest_version']?.toString().trim() ?? '';
      final installed = (await PackageInfo.fromPlatform()).version;
      if (!context.mounted) return;
      if (latest.isEmpty || !isNewerVersion(latest, installed)) {
        _settled = true;
        return;
      }

      _settled = true;
      final notes = row['release_notes']?.toString().trim() ?? '';
      final apkUrl = row['apk_url']?.toString().trim() ?? '';
      final forceUpdate = _isForced(row['force_update']);
      await _showUpdateDialog(
        context,
        releaseNotes: notes,
        apkUrl: apkUrl,
        forceUpdate: forceUpdate,
      );
    } catch (error) {
      debugPrint('App update check failed: $error');
    }
  }

  /// True when [latest] is a higher major.minor.patch than [installed].
  static bool isNewerVersion(String latest, String installed) {
    final offered = _versionParts(latest);
    final current = _versionParts(installed);
    for (var i = 0; i < offered.length; i++) {
      if (offered[i] != current[i]) return offered[i] > current[i];
    }
    return false;
  }

  static List<int> _versionParts(String version) {
    final core = version
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first;
    final pieces = core.split('.');
    return [
      for (var i = 0; i < 3; i++)
        i < pieces.length
            ? int.tryParse(pieces[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0
            : 0,
    ];
  }

  static bool _isForced(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase();
    return text == 'true' || text == '1' || text == 'yes';
  }

  static Future<void> _showUpdateDialog(
    BuildContext context, {
    required String releaseNotes,
    required String apkUrl,
    required bool forceUpdate,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !forceUpdate,
      builder: (dialogContext) {
        return PopScope(
          canPop: !forceUpdate,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('New Update Available'),
            content: SingleChildScrollView(
              child: Text(
                releaseNotes.isEmpty
                    ? 'A new version of Cella is ready to install.'
                    : releaseNotes,
              ),
            ),
            actions: [
              if (!forceUpdate)
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Later'),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  await _openApk(apkUrl);
                  if (!forceUpdate && dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                },
                child: const Text('Download & Install'),
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _openApk(String apkUrl) async {
    final uri = Uri.tryParse(apkUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      debugPrint('App update skipped: apk_url is not an http(s) link');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) debugPrint('App update skipped: could not open $uri');
    } catch (error) {
      debugPrint('App update download failed: $error');
    }
  }
}
