import 'package:flutter/material.dart';

import 'core/push_service.dart';
import 'core/session.dart';
import 'features/admin/admin_home.dart';
import 'features/admin/admin_screens.dart';
import 'features/auth/login_screen.dart';
import 'features/billing/billing_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/team/team_screen.dart';
import 'features/templates/templates_screen.dart';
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
  bool _restoreDone = false;

  @override
  void initState() {
    super.initState();
    PushService.instance.onNotificationTap = _routePush;
    _restore();
  }

  /// Push deep link. `data['page']` is one of dashboard,
  /// appointments, todos, templates, team, billing, verification,
  /// profile (legacy `data['type']` values still work). Tab pages
  /// switch the mounted shell tab; other pages push their screen.
  /// Pages a role does not have fall back to that role's home area
  /// (admin: notifications; team member: More). Logged out (or an
  /// owner who still has to finish onboarding) the tap is held in
  /// PushService and routed after login / onboarding.
  void _routePush(Map<String, dynamic> data) {
    final user = Session.user;
    if (!_restoreDone ||
        user == null ||
        (user.isOwner && user.businessId == null)) {
      PushService.instance.storePendingTap(data);
      return;
    }
    final navigator = inaaiNavigatorKey.currentState;
    if (navigator == null) {
      PushService.instance.storePendingTap(data);
      return;
    }
    final page = _pageOf(data);
    // Reveal the shell first so a tab switch is visible and pushed
    // deep-link screens never stack duplicates.
    navigator.popUntil((route) => route.isFirst);

    void openTab(ValueNotifier<int?> request, int index) {
      request.value = index;
    }

    void openScreen(Widget screen) {
      navigator.push(PremiumPageRoute(builder: (_) => screen));
    }

    if (user.isAdmin) {
      switch (page) {
        case 'dashboard':
          openTab(AdminHomeScreen.tabRequest, 0);
        case 'team':
          openTab(AdminHomeScreen.tabRequest, 1);
        case 'templates':
          openTab(AdminHomeScreen.tabRequest, 3);
        case 'profile':
          openTab(AdminHomeScreen.tabRequest, 4);
        case 'billing':
          openScreen(const AdminPaymentsScreen());
        case 'notifications':
          openScreen(const AdminNotificationsScreen());
        default:
          // appointments / todos / verification have no admin
          // screen: land on notifications instead.
          openScreen(const AdminNotificationsScreen());
      }
      return;
    }

    // Owner / team member shell: 0 Home, 1 Visits, 2 Verify,
    // 3 To-Do, 4 More.
    switch (page) {
      case 'dashboard':
        openTab(AppShell.tabRequest, 0);
      case 'appointments':
        openTab(AppShell.tabRequest, 1);
      case 'verification':
        openTab(AppShell.tabRequest, 2);
      case 'todos':
        openTab(AppShell.tabRequest, 3);
      case 'templates':
        if (user.isOwner) {
          openScreen(const TemplatesScreen());
        } else {
          openTab(AppShell.tabRequest, 4);
        }
      case 'team':
        if (user.isOwner) {
          openScreen(const TeamScreen());
        } else {
          openTab(AppShell.tabRequest, 4);
        }
      case 'billing':
        if (user.isOwner) {
          openScreen(const BillingScreen());
        } else {
          openTab(AppShell.tabRequest, 4);
        }
      case 'profile':
        openScreen(const SettingsScreen());
      default:
        openTab(AppShell.tabRequest, 0);
    }
  }

  /// Normalise page/type values from the payload to a page key.
  String _pageOf(Map<String, dynamic> data) {
    final raw = (data['page'] ?? data['type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return switch (raw) {
      'home' || 'dashboard' => 'dashboard',
      'appointment' || 'appointments' || 'visits' || 'visitors' =>
        'appointments',
      'todo' || 'todos' || 'to-do' => 'todos',
      'template' || 'templates' || 'passes' => 'templates',
      'team' || 'staff' || 'users' => 'team',
      'billing' || 'payments' || 'plans' => 'billing',
      'verify' || 'verification' || 'checkin' || 'check-in' =>
        'verification',
      'profile' || 'settings' => 'profile',
      'notification' || 'notifications' => 'notifications',
      _ => raw,
    };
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
    _restoreDone = true;
    Navigator.of(context).pushReplacement(
      PremiumPageRoute(
        builder: (_) => user == null ? const LoginScreen() : homeForUser(user),
      ),
    );
    // A tap that cold-started the app is routed once the home (or
    // login) screen is up; logged out it stays held until login.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PushService.instance.flushPendingTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.black,
      body: Center(child: InaaiLogo(size: 52, onDark: true)),
    );
  }
}
