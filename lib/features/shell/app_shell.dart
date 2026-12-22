import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../appointments/appointments_screen.dart';
import '../home/home_screen.dart';
import '../more/more_screen.dart';
import '../todos/todos_screen.dart';
import '../verify/verify_screen.dart';

/// Owner/team shell: Home · Appointments · Verify · Daily To-Do · More.
/// Analytics is merged into Dashboard inside More (no separate tab/menu).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const List<(IconData, String)> _tabs = <(IconData, String)>[
    (Icons.home_rounded, 'Home'),
    (Icons.calendar_month_rounded, 'Visits'),
    (Icons.qr_code_scanner_rounded, 'Verify'),
    (Icons.checklist_rounded, 'To-Do'),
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
            0 => const HomeScreen(),
            1 => const AppointmentsScreen(),
            2 => const VerifyScreen(),
            3 => const TodosScreen(),
            _ => const MoreScreen(),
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
                color: Colors.black.withValues(alpha: 0.22),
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
