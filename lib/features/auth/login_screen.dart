import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:google_sign_in/google_sign_in.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/push_service.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../admin/admin_home.dart';
import '../onboarding/onboarding_screen.dart';
import '../shell/app_shell.dart';
import 'register_screen.dart';
import 'reset_password_screen.dart';

/// Route by role after login / restore.
Widget homeForUser(SessionUser user) {
  if (user.isAdmin) return const AdminHomeScreen();
  if (user.isOwner && user.businessId == null) {
    return const OnboardingScreen();
  }
  return const AppShell();
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _loading = false;
  bool _googleLoading = false;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_identifier.text.trim().isEmpty || _password.text.isEmpty) {
      showSnack(context, 'Enter your login and password.');
      return;
    }
    setState(() => _loading = true);
    try {
      final user = await Session.login(
        _identifier.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        PremiumPageRoute(builder: (_) => homeForUser(user)),
        (_) => false,
      );
      // Route a push tap that arrived while logged out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PushService.instance.flushPendingTap();
      });
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Login failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _google() async {
    final webId = Endpoints.googleWebClientId;
    if (webId == null) {
      showSnack(context,
          'Google setup pending: add GOOGLE_WEB_CLIENT_ID in app .env');
      return;
    }
    setState(() => _googleLoading = true);
    try {
      // Web needs clientId; Android needs serverClientId for idToken.
      final account = await GoogleSignIn(
        scopes: const ['email'],
        clientId: kIsWeb ? webId : null,
        serverClientId: kIsWeb ? null : webId,
      ).signIn();
      if (account == null) return; // user cancelled
      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        if (mounted) {
          showSnack(context,
              'Google sign-in failed. Please check the client ID and origin.');
        }
        return;
      }
      final user = await Session.loginWithGoogle(idToken);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        PremiumPageRoute(builder: (_) => homeForUser(user)),
        (_) => false,
      );
      // Route a push tap that arrived while logged out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PushService.instance.flushPendingTap();
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final hint = e.code.contains('popup') || e.code.contains('origin')
          ? 'Google sign-in failed. Add this origin to Authorized JavaScript origins in Google Cloud (for example, http://localhost:PORT).'
          : 'Google sign-in failed (${e.code}). Please check the client ID and origin.';
      showSnack(context, hint);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showSnack(context,
            'Google sign-in failed. Please check the client ID and origin.');
      }
    } finally {
      if (mounted) setState(() => _googleLoading = false);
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
              const InaaiLogo(size: 34).animate().fadeIn(duration: 500.ms),
              const SizedBox(height: 44),
              Text(
                'Manage All\nYour Visitors\nin One App',
                style: Theme.of(context).textTheme.displayLarge,
              )
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .slideY(begin: 0.12, end: 0, duration: 600.ms),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'QR passes · Check-in · To-Do',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ).animate().fadeIn(delay: 200.ms, duration: 500.ms),
              const SizedBox(height: 40),
              TextField(
                controller: _identifier,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email, phone, or username',
                ),
              ).animate().fadeIn(delay: 260.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 14),
              TextField(
                controller: _password,
                obscureText: !_showPassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _login(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 340.ms).slideY(begin: 0.1, end: 0),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    PremiumPageRoute(
                      builder: (_) => const ForgotPasswordScreen(),
                    ),
                  ),
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(
                      color: AppColors.black,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PremiumButton(
                label: 'Sign in',
                loading: _loading,
                onPressed: _login,
              ).animate().fadeIn(delay: 420.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _googleLoading ? null : _google,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.black,
                    side: const BorderSide(color: AppColors.line),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                  child: _googleLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('G',
                                style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800)),
                            SizedBox(width: 10),
                            Text('Continue with Google',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('New to inaai? '),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      PremiumPageRoute(
                        builder: (_) => const RegisterScreen(),
                      ),
                    ),
                    child: const Text(
                      'Create account',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
