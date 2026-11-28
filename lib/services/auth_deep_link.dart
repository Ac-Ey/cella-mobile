import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main_navigation_screen.dart';
import '../screens/onboarding_welcome_screen.dart';
import 'notification_service.dart';
import 'profile_service.dart';

/// Redirect embedded in the Confirm Signup email. Must match the Android
/// intent filter, the iOS URL scheme, and the Supabase redirect allow list.
const String kAuthRedirectUrl = 'cella://login-callback';

enum _LinkResult { ignored, success, failure }

/// Exchanges a `cella://login-callback` email link for a Supabase session.
class AuthDeepLink {
  AuthDeepLink._();

  static final Completer<void> _readyCompleter = Completer<void>();
  static final Set<String> _seen = {};

  static StreamSubscription<Uri>? _subscription;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static String? _pendingError;

  /// Completes after the cold-start link, if any, has been exchanged.
  static Future<void> get ready => _readyCompleter.future;

  /// Takes a stored verification error so the login screen can show it.
  static String? consumeError() {
    final message = _pendingError;
    _pendingError = null;
    return message;
  }

  static Future<void> start({
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    _navigatorKey = navigatorKey;
    try {
      final appLinks = AppLinks();
      final initial = await appLinks.getInitialLink();
      if (initial != null) {
        await _exchange(initial);
      }
      await _subscription?.cancel();
      _subscription = appLinks.uriLinkStream.listen((uri) async {
        final result = await _exchange(uri);
        if (result == _LinkResult.success) {
          await _openNextScreen();
        } else if (result == _LinkResult.failure) {
          final message = _pendingError;
          if (message != null) _showError(message);
        }
      });
    } catch (e) {
      _pendingError ??= 'Could not open the verification link.';
    } finally {
      if (!_readyCompleter.isCompleted) _readyCompleter.complete();
    }
  }

  static Future<_LinkResult> _exchange(Uri uri) async {
    if (uri.scheme != 'cella' || uri.host != 'login-callback') {
      return _LinkResult.ignored;
    }
    if (!_seen.add(uri.toString())) return _LinkResult.ignored;

    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
      await NotificationService.registerForSession();
      return _LinkResult.success;
    } on AuthException catch (e) {
      _pendingError = e.message;
      return _LinkResult.failure;
    } catch (e) {
      _pendingError = 'Could not verify this email link. Request a new one and open it on this phone.';
      return _LinkResult.failure;
    }
  }

  static Future<void> _openNextScreen() async {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) return;

    Widget next;
    try {
      final hasSeen = await currentUserHasSeenOnboarding();
      next = hasSeen
          ? const MainNavigationScreen()
          : const OnboardingWelcomeScreen();
    } catch (_) {
      next = const OnboardingWelcomeScreen();
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => next),
      (route) => false,
    );
  }

  static void _showError(String message) {
    final context = _navigatorKey?.currentContext;
    if (context == null || !context.mounted) return;
    _pendingError = null;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
