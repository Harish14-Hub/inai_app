import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';
import 'endpoints.dart';

/// Background/terminated handler. Must be top-level + vm entry point.
/// Notification messages are shown by the OS; nothing else to do here.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// FCM app side. Safe no-op when Firebase config is missing:
/// main() catches init failure and calls [markUnavailable].
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  bool _available = true;
  bool _wired = false;
  String? _token;

  /// Tap routing hook: set from UI layer, receives message data map
  /// (e.g. {'type': 'appointment', 'appointmentId': '12'}).
  void Function(Map<String, dynamic> data)? onNotificationTap;

  void markUnavailable() => _available = false;
  bool get isAvailable => _available;

  Future<void> initLocalNotifications() async {
    if (kIsWeb) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final data = jsonDecode(payload);
          if (data is Map) {
            onNotificationTap?.call(Map<String, dynamic>.from(data));
          }
        } catch (_) {}
      },
    );
    final androidPlugin = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        'inaai_default',
        'inaai',
        description: 'Visitor and appointment updates',
        importance: Importance.high,
      ),
    );
  }

  void _wire() {
    if (_wired || kIsWeb) return;
    _wired = true;
    // Foreground: FCM does not show a banner, so show a local one.
    FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (notification == null) return;
      _local.show(
        message.hashCode,
        notification.title ?? 'inaai',
        notification.body ?? '',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'inaai_default',
            'inaai',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );
    });
    // Tap while backgrounded.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      onNotificationTap?.call(message.data);
    });
    // Tap that cold-started the app.
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) onNotificationTap?.call(message.data);
    });
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      _token = token;
      _postToken(token);
    });
  }

  Future<void> _postToken(String token) async {
    try {
      await ApiClient.instance.post(Endpoints.fcmToken, {
        'token': token,
        'platform': kIsWeb
            ? 'web'
            : defaultTargetPlatform == TargetPlatform.iOS
                ? 'ios'
                : 'android',
      });
    } catch (_) {
      // Backend may not have the endpoint yet — never block the app.
    }
  }

  /// Call right after login / session restore.
  Future<void> registerAfterLogin() async {
    if (!_available || kIsWeb) return;
    try {
      _wire();
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      _token = await FirebaseMessaging.instance.getToken();
      if (_token != null) await _postToken(_token!);
    } catch (_) {
      _available = false;
    }
  }

  /// Call before clearing the session on logout.
  Future<void> unregister() async {
    if (!_available || _token == null) return;
    try {
      await ApiClient.instance
          .delete(Endpoints.fcmToken, body: {'token': _token});
    } catch (_) {}
  }
}
