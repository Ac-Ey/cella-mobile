import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile_service.dart';

const String kCriticalAlertsChannelId = 'cella_critical_alerts';
const String kCriticalAlertsChannelName = 'Critical Campus Alerts';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

bool _localNotificationsReady = false;
bool _sessionHooksStarted = false;

/// Registers FCM, shows foreground alerts, and stores the device token.
class NotificationService {
  NotificationService._();

  static Future<void> initialize() async {
    if (Firebase.apps.isEmpty) return;

    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: false,
          badge: true,
          sound: false,
        );

    await _ensureLocalNotifications();
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    listenForAuthSession();
    await registerForSession();
  }

  /// Saves the device token whenever a session appears, including a deep
  /// link that signs the user in before the first frame.
  static void listenForAuthSession() {
    if (_sessionHooksStarted || Firebase.apps.isEmpty) return;
    _sessionHooksStarted = true;

    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.initialSession) {
        registerForSession();
      }
    });
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen(saveDeviceToken);
  }

  /// Asks for notification permission, then writes the FCM token onto the
  /// signed-in profile.
  static Future<void> registerForSession() async {
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}
    await saveDeviceToken();
  }

  static Future<void> _ensureLocalNotifications() async {
    if (_localNotificationsReady) return;

    const initializationSettingsAndroid = AndroidInitializationSettings(
      'ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await flutterLocalNotificationsPlugin.initialize(
      settings: const InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: iosSettings,
      ),
    );

    const channel = AndroidNotificationChannel(
      kCriticalAlertsChannelId,
      kCriticalAlertsChannelName,
      description:
          'Command Center alerts that should sound and appear immediately',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    _localNotificationsReady = true;
  }

  /// Drops a high-priority banner into the system notification tray.
  static Future<void> show({
    required String title,
    required String body,
    int? id,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedBody = body.trim();
    if (trimmedTitle.isEmpty && trimmedBody.isEmpty) return;

    await _ensureLocalNotifications();
    final notificationId =
        id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await flutterLocalNotificationsPlugin.show(
      id: notificationId,
      title: trimmedTitle.isEmpty ? 'Campus Alert' : trimmedTitle,
      body: trimmedBody,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          kCriticalAlertsChannelId,
          kCriticalAlertsChannelName,
          channelDescription:
              'Command Center alerts that should sound and appear immediately',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          visibility: NotificationVisibility.public,
          icon: 'ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  /// Maps an FCM payload onto the tray: alert type becomes the title,
  /// and the description becomes the body.
  static Future<void> showRemoteMessage(RemoteMessage message) async {
    final data = message.data;
    final title = _firstText([
      data['title'],
      data['alert_type'],
      message.notification?.title,
    ]);
    final body = _firstText([
      data['description'],
      data['subtitle'],
      data['body'],
      message.notification?.body,
    ]);
    return show(
      title: title ?? 'Campus Alert',
      body: body ?? '',
      id: message.hashCode & 0x7fffffff,
    );
  }

  static String? _firstText(List<String?> values) {
    for (final value in values) {
      final text = value?.trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  /// Writes this device's FCM token onto the signed-in profile.
  ///
  /// [existingToken] is a token that was just issued. When it is omitted,
  /// the current token is fetched first.
  static Future<void> saveDeviceToken([String? existingToken]) async {
    try {
      final String? token;
      if (existingToken != null) {
        token = existingToken;
      } else {
        // ignore: deprecated_member_use
        token = await FirebaseMessaging.instance.getToken();
      }
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null && token != null) {
        await ensureCurrentUserProfile();
        try {
          await Supabase.instance.client
              .from('profiles')
              .update({'fcm_token': null})
              .eq('fcm_token', token)
              .neq('id', user.id);
        } catch (_) {}
        await Supabase.instance.client
            .from('profiles')
            .update({'fcm_token': token})
            .eq('id', user.id);
      }
    } catch (_) {}
  }

  /// Asks the `send-notification` Supabase function to deliver an alert.
  static Future<void> sendPushNotification({
    required String targetFcmToken,
    required String title,
    required String body,
  }) {
    return Supabase.instance.client.functions.invoke(
      'send-notification',
      body: {'targetFcmToken': targetFcmToken, 'title': title, 'body': body},
    );
  }
}
