import 'package:flutter/material.dart';

import 'core/push_service.dart';
import 'core/session.dart';
import 'features/appointments/appointments_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/todos/todos_screen.dart';
import 'features/verify/verify_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/premium_widgets.dart';

final GlobalKey<NavigatorState> inaaiNavigatorKey =
    GlobalKey<NavigatorState>();

class InaaiApp extends StatefulWidget {
  const InaaiApp({super.key});

  @override
  State<InaaiApp> createState() => _InaaiAppState();
}

class _InaaiAppState extends State<InaaiApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh the device lastSeen (and link, when signed in) every
    // time the app comes back to the foreground.
    if (state == AppLifecycleState.resumed) {
      PushService.instance.registerDevice();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'inaai',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      navigatorKey: inaaiNavigatorKey,
      home: const _SplashGate(),
    );
  }
}

class _SplashGate extends StatefulWidget {
  const _SplashGate();

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  @override
  void initState() {
    super.initState();
    PushService.instance.onNotificationTap = _routePush;
    _restore();
  }

  void _routePush(Map<String, dynamic> data) {
    final navigator = inaaiNavigatorKey.currentState;
    if (navigator == null || Session.user == null) return;
    final type = data['type']?.toString() ?? '';
    final Widget screen = switch (type) {
      'todo' || 'todos' => const TodosScreen(),
      'verify' || 'checkin' => const VerifyScreen(),
      _ => const AppointmentsScreen(),
    };
    navigator.push(PremiumPageRoute(builder: (_) => screen));
  }

  Future<void> _restore() async {
    final user = await Session.restore();
    // Register this device on every app open, logged out too (fire
    // and forget). Session.restore has loaded any saved token by
    // now, so a restored session links the device to that user and
    // a logged-out open registers it anonymously.
    PushService.instance.registerDevice(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PremiumPageRoute(
        builder: (_) => user == null ? const LoginScreen() : homeForUser(user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.black,
      body: Center(child: InaaiLogo(size: 52, onDark: true)),
    );
  }
}
