import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../auth/login_screen.dart';

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _businessName = TextEditingController();
  String _category = 'Office';
  final _businessPhone = TextEditingController();
  final _businessEmail = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pincode = TextEditingController();

  bool _loadingBusiness = true;
  bool _savingProfile = false;
  bool _savingBusiness = false;

  // OTP password flow: 0 idle, 1 code sent, 2 code verified
  int _otpStep = 0;
  bool _otpBusy = false;
  bool _showNewPassword = false;
  final _otp = TextEditingController();
  final _newPassword = TextEditingController();

  SessionUser? get _user => Session.user;
  bool get _isOwner => _user?.isOwner ?? false;

  @override
  void initState() {
    super.initState();
    final user = _user;
    _name.text = user?.name ?? '';
    _email.text = user?.email ?? '';
    _phone.text = user?.phone ?? '';
    if (_isOwner) {
      _loadBusiness();
    } else {
      _loadingBusiness = false;
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name, _email, _phone, _businessName, _businessPhone,
      _businessEmail, _address, _city, _state, _pincode, _otp, _newPassword,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadBusiness() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.business);
      final list = data is List ? data.map(_map).toList() : const [];
      final business = list.firstWhere(
        (b) => b['id'] == _user?.businessId,
        orElse: () => list.isEmpty ? <String, dynamic>{} : list.first,
      );
      _businessName.text = business['name']?.toString() ?? '';
      _category = business['category']?.toString() ?? 'Office';
      if (_category.isEmpty) _category = 'Office';
      _businessPhone.text = business['phone']?.toString() ?? '';
      _businessEmail.text = business['email']?.toString() ?? '';
      _address.text = business['address']?.toString() ?? '';
      _city.text = business['city']?.toString() ?? '';
      _state.text = business['state']?.toString() ?? '';
      _pincode.text = business['pincode']?.toString() ?? '';
    } catch (_) {
      // Business fields stay empty; saving still works once loaded.
    } finally {
      if (mounted) setState(() => _loadingBusiness = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'Name is required.');
      return;
    }
    setState(() => _savingProfile = true);
    try {
      await ApiClient.instance.patch(Endpoints.me, {
        'name': _name.text.trim(),
        'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      });
      await Session.refresh();
      if (mounted) showSnack(context, 'Profile saved.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _saveBusiness() async {
    final businessId = _user?.businessId;
    if (businessId == null) return;
    if (_businessName.text.trim().isEmpty) {
      showSnack(context, 'Business name is required.');
      return;
    }
    setState(() => _savingBusiness = true);
    try {
      await ApiClient.instance.patch(Endpoints.businessById(businessId), {
        'name': _businessName.text.trim(),
        'category': _category,
        'phone':
            _businessPhone.text.trim().isEmpty ? null : _businessPhone.text.trim(),
        'email':
            _businessEmail.text.trim().isEmpty ? null : _businessEmail.text.trim(),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pincode.text.trim(),
      });
      await Session.refresh();
      if (mounted) showSnack(context, 'Business details saved.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _savingBusiness = false);
    }
  }

  Future<void> _sendOtp() async {
    final email = _user?.email;
    if (email == null || email.isEmpty) {
      showSnack(context, 'Add an email to your profile first.');
      return;
    }
    setState(() => _otpBusy = true);
    try {
      await ApiClient.instance
          .post(Endpoints.forgotPassword, {'email': email});
      if (!mounted) return;
      setState(() {
        _otpStep = 1;
        _otp.clear();
        _newPassword.clear();
      });
      showSnack(context, 'Code sent to $email.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _otpBusy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_otp.text.trim())) {
      showSnack(context, 'Enter the 6-digit code.');
      return;
    }
    setState(() => _otpBusy = true);
    try {
      await ApiClient.instance.post(Endpoints.verifyResetOtp, {
        'email': _user?.email,
        'otp': _otp.text.trim(),
      });
      if (mounted) {
        setState(() => _otpStep = 2);
        showSnack(context, 'Code verified. Set your new password.');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _otpBusy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_newPassword.text.length < 6) {
      showSnack(context, 'Password must be at least 6 characters.');
      return;
    }
    setState(() => _otpBusy = true);
    try {
      await ApiClient.instance.post(Endpoints.resetPassword, {
        'email': _user?.email,
        'otp': _otp.text.trim(),
        'newPassword': _newPassword.text,
      });
      if (!mounted) return;
      setState(() {
        _otpStep = 0;
        _otp.clear();
        _newPassword.clear();
      });
      showSnack(context, 'Password updated. Sign in with it next time.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _otpBusy = false);
    }
  }

  Future<void> _signOut() async {
    await Session.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PremiumPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        enabled: enabled,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text('Profile & Settings',
                      style: Theme.of(context).textTheme.headlineMedium),
                ),
              ],
            ).animate().fadeIn(duration: 450.ms),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Your profile'),
            const SizedBox(height: 14),
            _field(_name, 'Name'),
            _field(_email, 'Email', keyboard: TextInputType.emailAddress),
            _field(_phone, 'Mobile number', keyboard: TextInputType.phone),
            if ((_user?.designation ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text('Designation: ${_user!.designation}',
                    style: const TextStyle(color: AppColors.grey)),
              ),
            PremiumButton(
              label: 'Save profile',
              loading: _savingProfile,
              onPressed: _saveProfile,
            ),
            if (_isOwner) ...[
              const SizedBox(height: 32),
              const SectionHeader(title: 'Business details'),
              const SizedBox(height: 14),
              if (_loadingBusiness)
                const ShimmerBox(height: 160)
              else ...[
                _field(_businessName, 'Business name'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: InaaiDropdown<String>(
                    label: 'Category',
                    value: _category,
                    options: [
                      for (final c in {
                        'Healthcare', 'Legal', 'Consultancy', 'Studio',
                        'Salon', 'Office', 'Other', _category,
                      })
                        (c, c),
                    ],
                    onChanged: (v) => setState(() => _category = v),
                  ),
                ),
                _field(_businessPhone, 'Business mobile',
                    keyboard: TextInputType.phone),
                _field(_businessEmail, 'Business email',
                    keyboard: TextInputType.emailAddress),
                _field(_address, 'Address'),
                Row(
                  children: [
                    Expanded(child: _field(_city, 'City')),
                    const SizedBox(width: 12),
                    Expanded(child: _field(_state, 'State')),
                  ],
                ),
                _field(_pincode, 'Pincode',
                    keyboard: TextInputType.number),
                PremiumButton(
                  label: 'Save business details',
                  loading: _savingBusiness,
                  onPressed: _saveBusiness,
                ),
              ],
            ],
            const SizedBox(height: 32),
            const SectionHeader(title: 'Password'),
            const SizedBox(height: 14),
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Set a new password with a code sent to your email. No current password needed.',
                    style: TextStyle(color: AppColors.grey),
                  ),
                  const SizedBox(height: 16),
                  if (_otpStep == 0)
                    PremiumButton(
                      label: 'Set new password',
                      yellow: true,
                      loading: _otpBusy,
                      onPressed: _sendOtp,
                    )
                  else ...[
                    TextField(
                      controller: _otp,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      enabled: _otpStep == 1,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(
                        labelText: '6-digit code',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_otpStep == 1) ...[
                      PremiumButton(
                        label: 'Verify code',
                        yellow: true,
                        loading: _otpBusy,
                        onPressed: _verifyOtp,
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: _otpBusy ? null : _sendOtp,
                          child: const Text(
                            'Send a new code',
                            style: TextStyle(
                                color: AppColors.black,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: _newPassword,
                        obscureText: !_showNewPassword,
                        decoration: InputDecoration(
                          labelText: 'New password',
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                                () => _showNewPassword = !_showNewPassword),
                            icon: Icon(_showNewPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      PremiumButton(
                        label: 'Save new password',
                        yellow: true,
                        loading: _otpBusy,
                        onPressed: _resetPassword,
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 32),
            PremiumButton(label: 'Sign out', onPressed: _signOut),
          ],
        ),
      ),
    );
  }
}
