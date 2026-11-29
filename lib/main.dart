import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_options.dart';
import 'screens/splash_screen.dart';
import 'services/auth_deep_link.dart';
import 'services/notification_service.dart';
import 'theme.dart';

/// Navigator key for dialogs shown from app-wide services that have no
/// local [BuildContext].
final GlobalKey<NavigatorState> globalNavigatorKey =
    GlobalKey<NavigatorState>();

/// App-wide light/dark mode. The Session screen writes this when the
/// Dark Mode switch changes, and [MaterialApp] listens to it.
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

/// App-wide location services switch. Starts on, then follows the saved
/// Session preference.
final ValueNotifier<bool> locationNotifier = ValueNotifier(true);

// TODO: Replace with your actual Supabase project credentials. These are
// safe to keep client-side (the publishable/anon key is designed to be
// public and is gated by Row Level Security policies on the project).
const String _kSupabaseUrl = 'https://vgtuzzhtajkqsuweebtr.supabase.co';
const String _kSupabasePublishableKey =
    'sb_publishable_eVEI47z-5FvD7suIbLxwzQ_HsQ2s03m';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (_) {}
  await Supabase.initialize(
    url: _kSupabaseUrl,
    publishableKey: _kSupabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUri: false,
    ),
  );
  NotificationService.listenForAuthSession();
  await NotificationService.prepareLocalNotifications();
  await AuthDeepLink.start(navigatorKey: globalNavigatorKey);
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('dark_mode') ?? false;
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  final isLocEnabled = prefs.getBool('location_services') ?? true;
  locationNotifier.value = isLocEnabled;
  runApp(const CampusSafetyApp());
}

/// Handles FCM payloads when the app is backgrounded or terminated.
/// Must stay top-level so the Android engine can call it after the
/// process has been closed.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (message.notification != null) return;
  try {
    await NotificationService.showRemoteMessage(message);
  } catch (_) {}
}

class CampusSafetyApp extends StatefulWidget {
  const CampusSafetyApp({super.key});

  @override
  State<CampusSafetyApp> createState() => _CampusSafetyAppState();
}

class _CampusSafetyAppState extends State<CampusSafetyApp> {
  StreamSubscription<RemoteMessage>? _foregroundAlerts;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.getToken().then((token) {
        NotificationService.saveDeviceToken(token);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.initialize();
    });
    if (Firebase.apps.isEmpty) return;
    _foregroundAlerts = FirebaseMessaging.onMessage.listen(
      NotificationService.showRemoteMessage,
    );
  }

  @override
  void dispose() {
    _foregroundAlerts?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        return MaterialApp(
          navigatorKey: globalNavigatorKey,
          title: 'Cella',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: mode,
          home: const SplashScreen(),
        );
      },
    );
  }
}
