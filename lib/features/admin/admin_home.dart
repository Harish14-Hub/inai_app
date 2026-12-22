import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../auth/login_screen.dart';
import '../../core/file_export.dart';
import '../templates/pass_preview.dart';
import 'admin_screens.dart';

/// Super Admin shell: Dashboard / Users / Plans / Templates / More.
/// More holds Notifications, Payments, To-Do insights and sign out.
/// Super Admin sees only admin menu items — never owner menus.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  /// Push deep-link tab switch: set to a tab index (0 Home,
  /// 1 Users, 2 Plans, 3 Passes, 4 More) and the mounted shell
  /// switches to it. Consumed on mount too.
  static final ValueNotifier<int?> tabRequest = ValueNotifier<int?>(null);

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final requested = AdminHomeScreen.tabRequest.value;
    if (requested != null && requested >= 0 && requested < 5) {
      _index = requested;
      AdminHomeScreen.tabRequest.value = null;
    }
    AdminHomeScreen.tabRequest.addListener(_onTabRequest);
  }

  @override
  void dispose() {
    AdminHomeScreen.tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  void _onTabRequest() {
    final requested = AdminHomeScreen.tabRequest.value;
    if (requested == null || !mounted) return;
    AdminHomeScreen.tabRequest.value = null;
    if (requested >= 0 && requested < 5 && requested != _index) {
      setState(() => _index = requested);
    }
  }

  static const List<(IconData, String)> _tabs = <(IconData, String)>[
    (Icons.dashboard_rounded, 'Home'),
    (Icons.group_rounded, 'Users'),
    (Icons.credit_card_rounded, 'Plans'),
    (Icons.style_rounded, 'Passes'),
    (Icons.grid_view_rounded, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey<int>(_index),
          child: switch (_index) {
            0 => const _AdminDashboard(),
            1 => const AdminUsersScreen(),
            2 => const AdminPlansScreen(),
            3 => const AdminTemplatesScreen(),
            _ => const _AdminMore(),
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.black,
            borderRadius: BorderRadius.circular(34),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.22),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _index = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                      decoration: BoxDecoration(
                        color: _index == i
                            ? AppColors.yellow
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _tabs[i].$1,
                            size: 21,
                            color:
                                _index == i ? AppColors.black : Colors.white70,
                          ),
                          if (_index == i)
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 5),
                                child: Text(
                                  _tabs[i].$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminDashboard extends StatefulWidget {
  const _AdminDashboard();

  @override
  State<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<_AdminDashboard> {
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  Map<String, dynamic> _stats = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.adminDashboard);
      if (!mounted) return;
      setState(() {
        _stats = asMap(data);
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Something went wrong. Please try again.';
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      await downloadAndShare(
        Endpoints.adminDashboardPdf,
        filename: 'inaai-platform-dashboard.pdf',
        mimeType: 'application/pdf',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not download the PDF.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _num(Map<String, dynamic> map, String key) =>
      '${(map[key] as num?)?.toInt() ?? 0}';

  Widget _activityChart(List<Map<String, dynamic>> perDay) {
    if (perDay.isEmpty) return const SizedBox.shrink();
    final maxCount = perDay.fold<int>(
        1, (m, d) => math.max(m, (d['count'] as num?)?.toInt() ?? 0));
    return PremiumCard(
      black: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ACTIVITY · LAST 14 DAYS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in perDay)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        height: 10 +
                            104 *
                                (((day['count'] as num?)?.toDouble() ?? 0) /
                                    maxCount),
                        decoration: BoxDecoration(
                          color: ((day['count'] as num?)?.toInt() ?? 0) ==
                                  maxCount
                              ? AppColors.yellow
                              : Colors.white24,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(perDay.first['date']?.toString() ?? '',
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
              Text(perDay.last['date']?.toString() ?? '',
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activityRows(
    String title,
    List<(String, String, String?)> rows,
    String emptyText,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Text(emptyText, style: const TextStyle(color: AppColors.grey))
        else
          for (final (name, subtitle, status) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PremiumCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800)),
                          if (subtitle.isNotEmpty)
                            Text(subtitle,
                                style: const TextStyle(
                                    color: AppColors.grey, fontSize: 13)),
                        ],
                      ),
                    ),
                    if (status != null && status.isNotEmpty)
                      StatusDotBadge(status: status),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 18),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview = asMap(_stats['overview']);
    final appointments = asMap(_stats['appointments']);
    final passes = asMap(_stats['passes']);
    final scans = asMap(_stats['scans']);
    final revenue = asMap(_stats['revenue']);
    final breakdown = asMapList(_stats['subscriptionBreakdown']);
    final recentAppointments = asMapList(_stats['recentAppointments']);
    final recentBusinesses = asMapList(_stats['recentBusinesses']);
    final recentAccounts = asMapList(_stats['recentAccounts']);
    final perDay = asMapList(_stats['perDay']);
    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.black,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
          children: [
            const Text(
              'PLATFORM',
              style: TextStyle(
                letterSpacing: 2,
                fontWeight: FontWeight.w700,
                color: AppColors.grey,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    'Platform\noverview',
                    style: Theme.of(context).textTheme.displayLarge,
                  )
                      .animate()
                      .fadeIn(duration: 550.ms)
                      .slideY(begin: 0.1, end: 0),
                ),
                TextButton.icon(
                  onPressed: _exporting || _loading ? null : _exportPdf,
                  icon: _exporting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.2, color: AppColors.black),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined,
                          color: AppColors.black),
                  label: const Text(
                    'Export PDF',
                    style: TextStyle(
                        color: AppColors.black, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              Session.user?.email ?? '',
              style: const TextStyle(color: AppColors.grey),
            ),
            const SizedBox(height: 26),
            if (_loading)
              const Column(children: [
                ShimmerBox(height: 130),
                SizedBox(height: 14),
                ShimmerBox(height: 130),
              ])
            else if (_error != null)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Could not load platform',
                message: _error!,
                actionLabel: 'Try again',
                onAction: _load,
              )
            else ...[
              ...[
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Businesses',
                      value: _num(overview, 'totalBusinesses'),
                      caption: '${_num(overview, 'activeBusinesses')} active',
                      black: true,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: StatCard(
                      label: 'Appointments',
                      value: _num(appointments, 'total'),
                      caption:
                          '${_num(appointments, 'today')} today · ${_num(appointments, 'thisMonth')} this month',
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Revenue',
                      value: adminMoney(revenue['totalCollected']),
                      caption:
                          '${adminMoney(revenue['thisMonthCollected'])} this month · ${revenue['successfulPayments'] ?? 0} payments',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: StatCard(
                      label: 'Subscriptions',
                      value: _num(overview, 'activeSubscriptions'),
                      caption:
                          '${_num(overview, 'totalPlans')} plans · ${_num(overview, 'totalTemplates')} templates',
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Owners',
                      value: _num(overview, 'totalOwners'),
                      caption: '${_num(overview, 'totalStaff')} team members',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: StatCard(
                      label: 'Passes used',
                      value: _num(passes, 'used'),
                      caption: '${_num(passes, 'total')} issued',
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'QR scans',
                      value: _num(scans, 'valid'),
                      caption: '${_num(scans, 'total')} total scans',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: StatCard(
                      label: 'Users',
                      value: _num(overview, 'totalUsers'),
                      caption:
                          '${_num(overview, 'inactiveBusinesses')} inactive businesses',
                    ),
                  ),
                ]),
              ].staggered(),
              const SizedBox(height: 22),
              _activityChart(perDay),
              const SizedBox(height: 26),
              _activityRows(
                'Subscriptions by plan',
                [
                  for (final row in breakdown)
                    (
                      row['plan']?.toString() ?? 'Plan',
                      row['code']?.toString() ?? '',
                      '${row['count'] ?? 0} active',
                    ),
                ],
                'No active subscriptions yet.',
              ),
              _activityRows(
                'Recent appointments',
                [
                  for (final row in recentAppointments)
                    (
                      row['visitorName']?.toString() ?? 'Visitor',
                      <String>[
                        if (row['business'] != null) row['business'].toString(),
                        adminDate(row['scheduledAt']),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      row['status']?.toString(),
                    ),
                ],
                'No appointments yet.',
              ),
              _activityRows(
                'Recent businesses',
                [
                  for (final row in recentBusinesses)
                    (
                      row['name']?.toString() ?? 'Business',
                      <String>[
                        if (row['owner'] != null) row['owner'].toString(),
                        if (row['ownerEmail'] != null)
                          row['ownerEmail'].toString(),
                        adminDate(row['createdAt']),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      row['status']?.toString(),
                    ),
                ],
                'No businesses yet.',
              ),
              _activityRows(
                'Recent accounts',
                [
                  for (final row in recentAccounts)
                    (
                      row['name']?.toString() ?? 'User',
                      <String>[
                        roleLabel(row['role']?.toString()),
                        if (row['email'] != null) row['email'].toString(),
                        adminDate(row['createdAt']),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      row['status']?.toString(),
                    ),
                ],
                'No accounts yet.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AdminMore extends StatelessWidget {
  const _AdminMore();

  Future<void> _signOut(BuildContext context) async {
    await Session.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PremiumPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.user;
    final items = <(IconData, String, String, Widget)>[
      (
        Icons.notifications_rounded,
        'Notifications',
        'Send push notifications and view history',
        const AdminNotificationsScreen(),
      ),
      (
        Icons.payments_rounded,
        'Payments',
        'Collections and active subscriptions',
        const AdminPaymentsScreen(),
      ),
      (
        Icons.insights_rounded,
        'To-Do insights',
        'Anonymized usage + business/category/date export',
        const AdminTodoInsightsScreen(),
      ),
    ];
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
        children: [
          Text('More', style: Theme.of(context).textTheme.displayLarge)
              .animate()
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.1, end: 0),
          const SizedBox(height: 24),
          PremiumCard(
            black: true,
            child: Row(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: const BoxDecoration(
                    color: AppColors.yellow,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    (user?.name.trim().isNotEmpty == true
                            ? user!.name.trim()[0]
                            : 'A')
                        .toUpperCase(),
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Super Admin',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        <String>[
                          'Super Admin',
                          if (user?.email != null) user!.email!,
                        ].join(' · '),
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          ...[
            for (final (icon, title, subtitle, screen) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PremiumCard(
                  padding: const EdgeInsets.all(18),
                  onTap: () => Navigator.of(context)
                      .push(PremiumPageRoute(builder: (_) => screen)),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: AppColors.black),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800)),
                            Text(subtitle,
                                style: const TextStyle(
                                    color: AppColors.grey, fontSize: 13)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.grey),
                    ],
                  ),
                ),
              ),
          ].staggered(),
          const SizedBox(height: 14),
          PremiumButton(
            label: 'Sign out',
            onPressed: () => _signOut(context),
          ),
        ],
      ),
    );
  }
}
