import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../analytics/analytics_screen.dart';
import '../auth/login_screen.dart';
import '../billing/billing_screen.dart';
import '../settings/settings_screen.dart';
import '../team/team_screen.dart';
import '../templates/templates_screen.dart';
import '../todos/todos_screen.dart';

/// More menu — neat and minimal. Owner-only items (Templates, Team,
/// Dashboard, Billing) never show for team members. Analytics lives
/// inside Dashboard; there is no separate Analytics menu item.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(PremiumPageRoute(builder: (_) => screen));
  }

  Future<void> _signOut(BuildContext context) async {
    await Session.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PremiumPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  String _roleLabel(SessionUser user) {
    if (user.isAdmin) return 'Super Admin';
    if (user.isOwner) return 'Owner';
    return 'Team member';
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.user;
    if (user == null) return const SizedBox.shrink();
    final items = <(IconData, String, String, Widget)>[
      (
        Icons.checklist_rounded,
        'Daily To-Do',
        'Your tasks for today',
        const TodosScreen(),
      ),
      if (user.isOwner)
        (
          Icons.style_outlined,
          'Templates',
          'Pass designs and your own pass',
          const TemplatesScreen(),
        ),
      if (user.isOwner)
        (
          Icons.group_outlined,
          'Team',
          'Reception logins you created',
          const TeamScreen(),
        ),
      if (user.isOwner)
        (
          Icons.dashboard_rounded,
          'Dashboard',
          'Check-ins, no-shows and peak hours',
          const AnalyticsScreen(),
        ),
      if (user.isOwner)
        (
          Icons.credit_card_outlined,
          'Billing',
          user.planName == null ? 'Your plan' : '${user.planName} plan',
          const BillingScreen(),
        ),
      (
        Icons.person_outline_rounded,
        'Profile & Settings',
        'Profile, business and password',
        const SettingsScreen(),
      ),
    ];
    return Scaffold(
      body: SafeArea(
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
                      user.name.trim().isEmpty
                          ? 'I'
                          : user.name.trim()[0].toUpperCase(),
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
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          <String>[
                            _roleLabel(user),
                            if (user.businessName != null) user.businessName!,
                            if (user.planName != null) '${user.planName} plan',
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 500.ms, delay: 70.ms).slideY(
                begin: 0.06, end: 0, duration: 500.ms, delay: 70.ms),
            const SizedBox(height: 22),
            ...[
              for (final (icon, title, subtitle, screen) in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PremiumCard(
                    onTap: () => _open(context, screen),
                    padding: const EdgeInsets.all(18),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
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
      ),
    );
  }
}
