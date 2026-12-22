import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_email.text.trim().isEmpty) {
      showSnack(context, 'Enter your email.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiClient.instance.post(Endpoints.forgotPassword, {
        'email': _email.text.trim(),
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PremiumPageRoute(
          builder: (_) => ResetPasswordScreen(email: _email.text.trim()),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Forgot\npassword?',
                style: Theme.of(context).textTheme.displayLarge,
              ).animate().fadeIn(duration: 550.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 12),
              const Text(
                'We will email you a 6-digit code.',
                style: TextStyle(color: AppColors.grey, fontSize: 15),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 20),
              PremiumButton(
                label: 'Send code',
                loading: _loading,
                onPressed: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.email});
  final String email;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _otp = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _verified = false;
  bool _loading = false;

  @override
  void dispose() {
    _otp.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_otp.text.length != 6) {
      showSnack(context, 'Enter the 6-digit code.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiClient.instance.post(Endpoints.verifyResetOtp, {
        'email': widget.email,
        'otp': _otp.text,
      });
      if (mounted) setState(() => _verified = true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_password.text.length < 8) {
      showSnack(context, 'Password must be at least 8 characters.');
      return;
    }
    setState(() => _loading = true);
    try {
      await ApiClient.instance.post(Endpoints.resetPassword, {
        'email': widget.email,
        'otp': _otp.text,
        'newPassword': _password.text,
      });
      if (!mounted) return;
      showSnack(context, 'Password updated. Sign in with the new password.');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the\ncode',
                style: Theme.of(context).textTheme.displayLarge,
              ).animate().fadeIn(duration: 550.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 12),
              Text(
                'Sent to ${widget.email}',
                style: const TextStyle(color: AppColors.grey, fontSize: 15),
              ),
              const SizedBox(height: 32),
              TextField(
                controller: _otp,
                enabled: !_verified,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 10,
                ),
                decoration: const InputDecoration(
                  labelText: '6-digit code',
                  counterText: '',
                ),
                onChanged: (_) {
                  if (_verified) setState(() => _verified = false);
                },
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.08),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _verified
                    ? Column(
                        key: const ValueKey('password'),
                        children: [
                          TextField(
                            controller: _password,
                            obscureText: !_showPassword,
                            decoration: InputDecoration(
                              labelText: 'New password',
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          PremiumButton(
                            label: 'Save new password',
                            loading: _loading,
                            onPressed: _save,
                          ),
                        ],
                      )
                    : PremiumButton(
                        key: const ValueKey('verify'),
                        label: 'Verify code',
                        loading: _loading,
                        onPressed: _verify,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
