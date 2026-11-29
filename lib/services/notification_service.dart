import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile_service.dart';

const String kCriticalAlertsChannelId = 'cella_critical_alerts';
const String kCriticalAlertsChannelName = 'Critical Campus Alerts';

/// High-importance channel so a zone entry can appear as a heads-up
/// banner while the phone is locked or Cella is in the background.
const String kGeofenceAlertsChannelId = 'cella_geofence_alerts_v2';
const String kGeofenceAlertsChannelName = 'Campus Zone Alerts';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

bool _localNotificationsReady = false;
bool _sessionHooksStarted = false;

/// Zones that already raised an entry alert. Cleared when the student
/// leaves, so GPS ticks inside the same zone do not stack notifications.
final Set<String> _zonesInside = <String>{};

/// Registers FCM, shows foreground alerts, and stores the device token.
class NotificationService {
  NotificationService._();

  /// Creates the Android channels. Safe to call before the first frame.
  static Future<void> prepareLocalNotifications() =>
      _ensureLocalNotifications();

  static Future<void> initialize() async {
    try {
      await _ensureLocalNotifications();
    } catch (_) {}
    try {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {}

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

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    try {
      await flutterLocalNotificationsPlugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: iosSettings,
        ),
      );
    } catch (_) {
      try {
        await flutterLocalNotificationsPlugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_launcher'),
            iOS: iosSettings,
          ),
        );
      } catch (_) {
        return;
      }
    }

    try {
      const channel = AndroidNotificationChannel(
        kCriticalAlertsChannelId,
        kCriticalAlertsChannelName,
        description:
            'Command Center alerts that should sound and appear immediately',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );
      final geofenceChannel = AndroidNotificationChannel(
        kGeofenceAlertsChannelId,
        kGeofenceAlertsChannelName,
        description: 'Alerts when you enter a monitored campus zone',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList(const [0, 400, 200, 400]),
      );
      final android = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(channel);
      await android?.createNotificationChannel(geofenceChannel);
      _localNotificationsReady = true;
    } catch (_) {}
  }

  /// Posts a system notification for a fresh crossing into [zoneName].
  ///
  /// A second call for the same zone does nothing until
  /// [clearZoneEntry] runs, so a stream of GPS fixes inside the zone
  /// cannot stack banners.
  static Future<void> showZoneEntryNotification(
    String zoneName,
    String riskLevel,
  ) async {
    final name = zoneName.trim();
    if (name.isEmpty) return;
    final key = name.toLowerCase();
    if (!_zonesInside.add(key)) return;

    final risk = riskLevel.trim().isEmpty ? 'Monitored' : riskLevel.trim();
    final title = 'Entered $name';
    final body = '$risk zone. Campus security monitoring is active.';
    final notificationId = 3000 + (key.hashCode & 0x0fff);
    try {
      await _ensureLocalNotifications();
      await flutterLocalNotificationsPlugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            kGeofenceAlertsChannelId,
            kGeofenceAlertsChannelName,
            channelDescription: 'Alerts when you enter a monitored campus zone',
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            enableVibration: true,
            fullScreenIntent: true,
            visibility: NotificationVisibility.public,
            category: AndroidNotificationCategory.status,
            icon: 'ic_launcher',
            ticker: 'Campus zone entry',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (_) {
      try {
        await show(title: title, body: body, id: notificationId);
      } catch (_) {}
    }
  }

  /// Allows the next real entry into [zoneName] to notify again.
  static void clearZoneEntry(String zoneName) {
    final name = zoneName.trim();
    if (name.isEmpty) return;
    _zonesInside.remove(name.toLowerCase());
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

    try {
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
            channelDescription: 'Command Center alerts that should sound and appear immediately',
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
    } catch (_) {}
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
