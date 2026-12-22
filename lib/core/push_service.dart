import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:android_id/android_id.dart';
import 'package:dio/dio.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Device registration + FCM app side.
///
/// The device is registered on every app open and resume, logged out
/// too, via POST [Endpoints.deviceRegister] (optional auth). That one
/// call carries the FCM token, the stable device id and the device
/// name/model/os/app version, and refreshes lastSeen on the backend.
/// When an auth header is present the backend links the device to the
/// signed-in user, so the same call after login / session restore is
/// what links it. One row per user on the backend: logout does NOT
/// unlink or delete the row (the POST [Endpoints.deviceUnlink] call
/// only refreshes lastSeen); the row moves only when a different
/// user logs in on this phone.
///
/// Safe no-op for push when Firebase config is missing: main()
/// catches init failure and calls [markUnavailable]. Device
/// registration still runs then, just without an FCM token.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const String _deviceIdKey = 'inaai_device_id';

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  bool _available = true;
  bool _wired = false;
  bool _permissionRequested = false;
  String? _token;
  String? _deviceId;
  String? _appVersion;
  DateTime? _lastRegisteredAt;

  /// Registrations run one at a time, in order, so an anonymous
  /// app-open registration can never land after (and overwrite) the
  /// linked registration that follows a login.
  Future<void> _registerChain = Future<void>.value();

  /// Tap routing hook: set from UI layer, receives message data map
  /// (e.g. {'type': 'appointment', 'appointmentId': '12',
  /// 'page': 'appointments'}). Setting it flushes any tap that
  /// arrived before the UI was ready (cold-start local notification).
  void Function(Map<String, dynamic> data)? _onNotificationTap;

  void Function(Map<String, dynamic> data)? get onNotificationTap =>
      _onNotificationTap;

  set onNotificationTap(void Function(Map<String, dynamic> data)? handler) {
    _onNotificationTap = handler;
    if (handler != null) flushPendingTap();
  }

  /// Tap data held until it can be routed: cold start before the UI
  /// handler exists, or a tap while logged out (routed after login).
  Map<String, dynamic>? _pendingTapData;

  bool get hasPendingTap => _pendingTapData != null;

  void storePendingTap(Map<String, dynamic> data) {
    _pendingTapData = Map<String, dynamic>.from(data);
  }

  /// Route a held tap now, if a handler is set. Call after login /
  /// session restore / onboarding once the home shell is on screen.
  void flushPendingTap() {
    final data = _pendingTapData;
    final handler = _onNotificationTap;
    if (data == null || handler == null) return;
    _pendingTapData = null;
    handler(data);
  }

  void _dispatchTap(Map<String, dynamic> data) {
    final handler = _onNotificationTap;
    if (handler == null) {
      storePendingTap(data);
    } else {
      handler(data);
    }
  }

  void markUnavailable() => _available = false;
  bool get isAvailable => _available;

  Future<void> initLocalNotifications() async {
    if (kIsWeb) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        _dispatchPayload(response.payload);
      },
    );
    // Tap on a local notification that cold-started the app: the
    // response callback above does not fire for that, so read the
    // launch details and hold the payload until the UI handler is set.
    try {
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _dispatchPayload(launch?.notificationResponse?.payload);
      }
    } catch (_) {}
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
    // Foreground: FCM does not show a banner, so show a local one
    // (with the big-picture image when the message carries one).
    FirebaseMessaging.onMessage.listen(_showForeground);
    // Tap while backgrounded.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _dispatchTap(message.data);
    });
    // Tap that cold-started the app.
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) _dispatchTap(message.data);
    });
    // Token rotated: re-register the device with the new token.
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      _token = token;
      registerDevice(force: true);
    });
  }

  void _dispatchPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map) {
        _dispatchTap(Map<String, dynamic>.from(data));
      }
    } catch (_) {}
  }

  /// Foreground banner. Image comes from the FCM notification
  /// (android/apple imageUrl) or the data payload (imageUrl/image);
  /// Android shows it as a big picture. Any download failure falls
  /// back to a plain banner. Payload (deep-link data) is unchanged.
  Future<void> _showForeground(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ??
        message.data['title']?.toString() ??
        'inaai';
    final body =
        notification?.body ?? message.data['body']?.toString() ?? '';
    if (notification == null && body.isEmpty && title == 'inaai') return;
    final imageUrl = notification?.android?.imageUrl ??
        notification?.apple?.imageUrl ??
        message.data['imageUrl']?.toString() ??
        message.data['image']?.toString();
    BigPictureStyleInformation? style;
    if (imageUrl != null && imageUrl.trim().isNotEmpty) {
      final bytes = await _downloadImage(imageUrl.trim());
      if (bytes != null && bytes.isNotEmpty) {
        final bitmap = ByteArrayAndroidBitmap(bytes);
        style = BigPictureStyleInformation(
          bitmap,
          largeIcon: bitmap,
          hideExpandedLargeIcon: true,
          contentTitle: title,
          summaryText: body,
        );
      }
    }
    try {
      await _local.show(
        message.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'inaai_default',
            'inaai',
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: style,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (_) {}
  }

  /// Image bytes for the big-picture style. No http package in the
  /// app, so this uses dio (already a dependency, works on web too,
  /// unlike dart:io HttpClient). Handles absolute URLs, paths
  /// relative to the API base, and data: URIs. Capped at 5 MB.
  Future<Uint8List?> _downloadImage(String imageUrl) async {
    try {
      if (imageUrl.startsWith('data:')) {
        final comma = imageUrl.indexOf(',');
        if (comma < 0) return null;
        final bytes = base64Decode(imageUrl.substring(comma + 1));
        return bytes.length > 5 * 1024 * 1024 ? null : bytes;
      }
      final url = imageUrl.startsWith('http://') ||
              imageUrl.startsWith('https://')
          ? imageUrl
          : '${Endpoints.baseUrl}/${imageUrl.replaceAll(RegExp(r'^/+'), '')}';
      final response = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      ).get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        return null;
      }
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Current FCM token, requesting notification permission once per
  /// app run. Returns null when push is unavailable or on web; the
  /// device is still registered without a token in that case.
  Future<String?> _fetchToken() async {
    if (!_available || kIsWeb) return null;
    try {
      _wire();
      if (!_permissionRequested) {
        _permissionRequested = true;
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      _token = await FirebaseMessaging.instance.getToken();
    } catch (_) {
      // Keep any token we already had; never block the app on push.
    }
    return _token;
  }

  String get _platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  /// Stable device id, resolved once and persisted. Android ID on
  /// Android, identifierForVendor on iOS; anywhere those are missing
  /// a generated id (timestamp + random) is persisted instead, so
  /// the same install always reports the same id across logins,
  /// logouts and token rotations.
  Future<String> _resolveDeviceId(
    SharedPreferences prefs,
    String? platformId,
  ) async {
    final saved = prefs.getString(_deviceIdKey)?.trim();
    if (saved != null && saved.isNotEmpty) {
      _deviceId = saved;
      return saved;
    }
    final candidate = platformId?.trim();
    final id = (candidate != null &&
            candidate.isNotEmpty &&
            candidate != 'unknown')
        ? candidate
        : _generateDeviceId();
    await prefs.setString(_deviceIdKey, id);
    _deviceId = id;
    return id;
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final hex = List<String>.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return 'dev-$stamp-$hex';
  }

  Future<String> _loadAppVersion() async {
    if (_appVersion != null) return _appVersion!;
    try {
      final info = await PackageInfo.fromPlatform();
      _appVersion = info.buildNumber.isEmpty
          ? info.version
          : '${info.version}+${info.buildNumber}';
    } catch (_) {
      _appVersion = '';
    }
    return _appVersion!;
  }

  /// Device identity + description sent to the register endpoint.
  /// `model` / `token` aliases are included alongside the canonical
  /// `deviceModel` / `fcmToken` names.
  Future<Map<String, dynamic>> _devicePayload() async {
    var os = 'Unknown';
    var osVersion = '';
    var deviceName = 'This device';
    var deviceModel = 'Unknown';
    String? platformId;
    try {
      if (kIsWeb) {
        final info = await _deviceInfo.webBrowserInfo;
        os = info.platform ?? 'Web';
        deviceName = '${info.browserName.name} browser';
        deviceModel = info.userAgent ?? info.browserName.name;
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final info = await _deviceInfo.androidInfo;
        os = 'Android';
        osVersion = info.version.release;
        deviceModel = info.model;
        deviceName = info.brand.isEmpty || info.model.startsWith(info.brand)
            ? info.model
            : '${info.brand} ${info.model}';
        // device_info_plus does not expose the Android ID; its
        // Android `id` is the firmware build label shared by every
        // identical device, so read the real id from android_id.
        try {
          platformId = await const AndroidId().getId();
        } catch (_) {
          platformId = null;
        }
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final info = await _deviceInfo.iosInfo;
        os = info.systemName;
        osVersion = info.systemVersion;
        deviceName = info.name;
        deviceModel = info.model;
        platformId = info.identifierForVendor;
      } else {
        os = _platform;
      }
    } catch (_) {
      // Fall through with the generic values above.
    }
    final prefs = await SharedPreferences.getInstance();
    final deviceId = await _resolveDeviceId(prefs, platformId);
    return <String, dynamic>{
      'deviceId': deviceId,
      'deviceName': deviceName,
      'deviceModel': deviceModel,
      'model': deviceModel,
      'platform': _platform,
      'os': os,
      'osVersion': osVersion,
      'appVersion': await _loadAppVersion(),
    };
  }

  /// The stable device id for this install (used by the admin
  /// test-send to target this device).
  Future<String?> currentDeviceId() async {
    if (_deviceId != null) return _deviceId;
    try {
      await _devicePayload();
    } catch (_) {}
    return _deviceId;
  }

  /// Register (or refresh lastSeen for) this device. Call on app
  /// open and on resume; logged out is fine. [force] skips the
  /// short throttle and is used after login / session restore and
  /// on token refresh, where the link or token may have changed.
  Future<void> registerDevice({bool force = false}) {
    final run = _registerChain.then((_) => _registerOnce(force: force));
    _registerChain = run.catchError((_) {});
    return run;
  }

  Future<void> _registerOnce({required bool force}) async {
    final last = _lastRegisteredAt;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 30)) {
      return;
    }
    final token = await _fetchToken();
    try {
      final payload = await _devicePayload();
      if (token != null && token.isNotEmpty) {
        payload['fcmToken'] = token;
        payload['token'] = token;
      }
      await ApiClient.instance
          .postOptionalAuth(Endpoints.deviceRegister, payload);
      _lastRegisteredAt = DateTime.now();
    } catch (_) {
      // Backend may not have the endpoint yet, or we are offline.
      // Registration is retried on the next open / resume / login.
    }
    if (token != null && ApiClient.instance.hasToken) {
      await _postLegacyToken(token);
    }
  }

  /// Legacy per-user token endpoint, kept so existing appointment
  /// pushes keep working while devices move to the device register.
  /// Only called signed in; it requires auth.
  Future<void> _postLegacyToken(String token) async {
    try {
      await ApiClient.instance.post(Endpoints.fcmToken, {
        'token': token,
        'fcmToken': token,
        'platform': _platform,
      });
    } catch (_) {}
  }

  /// Call right after login / session restore: the register call now
  /// carries the auth header, which links this device to the user.
  Future<void> registerAfterLogin() => registerDevice(force: true);

  /// Call before clearing the session on logout. One-row-per-user
  /// rule: the backend keeps this device row linked to the user, so
  /// admin push still reaches this phone after logout. This call
  /// only refreshes lastSeen; the row moves to another account only
  /// when that account logs in on this phone.
  Future<void> unlinkDevice() async {
    try {
      final deviceId = await currentDeviceId();
      if (deviceId != null) {
        await ApiClient.instance.postOptionalAuth(
          Endpoints.deviceUnlink,
          <String, dynamic>{
            'deviceId': deviceId,
            if (_token != null && _token!.isNotEmpty) 'fcmToken': _token,
            if (_token != null && _token!.isNotEmpty) 'token': _token,
          },
        );
      }
    } catch (_) {}
    if (_token != null && ApiClient.instance.hasToken) {
      try {
        await ApiClient.instance.delete(
          Endpoints.fcmToken,
          body: {'token': _token, 'fcmToken': _token},
        );
      } catch (_) {}
    }
    // The next registration (open / resume / login) must not be
    // throttled away after a logout.
    _lastRegisteredAt = null;
  }

  /// Backwards-compatible name used by Session.logout.
  Future<void> unregister() => unlinkDevice();
}
