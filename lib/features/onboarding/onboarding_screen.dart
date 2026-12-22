import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/push_service.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../shell/app_shell.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  String _category = 'Healthcare';
  bool _loading = false;

  static const _categories = [
    'Healthcare',
    'Legal',
    'Consultancy',
    'Studio',
    'Salon',
    'Office',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _email.text = Session.user?.email ?? '';
    _phone.text = Session.user?.phone ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      showSnack(context, 'Business name and mobile number are required.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiClient.instance.post(Endpoints.business, {
        'name': _name.text.trim(),
        'category': _category,
        'phone': _phone.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_address.text.trim().isNotEmpty) 'address': _address.text.trim(),
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
      });
      await Session.refresh();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        PremiumPageRoute(builder: (_) => const AppShell()),
        (_) => false,
      );
      // Route a push tap held while onboarding was pending.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PushService.instance.flushPendingTap();
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const InaaiLogo(size: 30),
              const SizedBox(height: 22),
              Text(
                'Set up your\nbusiness',
                style: Theme.of(context).textTheme.displayLarge,
              ).animate().fadeIn(duration: 550.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 28),
              ...[
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Business name'),
                ),
                InaaiDropdown<String>(
                  label: 'Category',
                  value: _category,
                  options: [for (final c in _categories) (c, c)],
                  onChanged: (v) => setState(() => _category = v),
                ),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile number'),
                ),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                TextField(
                  controller: _city,
                  decoration: const InputDecoration(labelText: 'City'),
                ),
              ].staggered().expand((w) => [w, const SizedBox(height: 14)]),
              const SizedBox(height: 10),
              PremiumButton(
                label: 'Create business',
                loading: _loading,
                onPressed: _create,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
