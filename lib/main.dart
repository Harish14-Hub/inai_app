import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // No .env: Endpoints falls back to localhost / emulator URL.
  }
  // Push is optional: without google-services.json / GoogleService-Info.plist
  // Firebase init throws — the app must still run normally.
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
    await PushService.instance.initLocalNotifications();
  } catch (_) {
    PushService.instance.markUnavailable();
  }
  runApp(const InaaiApp());
}
