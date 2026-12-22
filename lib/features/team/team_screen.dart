import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _members = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.staff, query: {
        if (Session.user?.businessId != null)
          'businessId': Session.user!.businessId,
        'limit': 100,
      });
      if (!mounted) return;
      final items = _map(data)['items'];
      setState(() {
        _members = items is List ? items.map(_map).toList() : const [];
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

  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => const _MemberFormSheet(),
    );
    if (created == true) _load();
  }

  Future<void> _edit(Map<String, dynamic> member) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => _MemberFormSheet(member: member),
    );
    if (saved == true) _load();
  }

  Future<void> _resetPassword(Map<String, dynamic> member) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Reset password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Set a new password for ${member['name']}. Leave it empty to generate one. Login details are emailed.',
              style: const TextStyle(color: AppColors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset',
                style: TextStyle(
                    color: AppColors.black, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final data = _map(await ApiClient.instance.post(
        Endpoints.staffResetPassword(member['id']),
        {
          if (controller.text.isNotEmpty) 'password': controller.text,
        },
      ));
      if (!mounted) return;
      await _showCredentials(
        username: data['username']?.toString() ?? '',
        password: data['newPassword']?.toString() ?? '',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _showCredentials({
    required String username,
    required String password,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Login details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Emailed to the team member. They set a new password on first login.',
              style: TextStyle(color: AppColors.grey),
            ),
            const SizedBox(height: 16),
            _credentialRow(context, 'Username', username),
            const SizedBox(height: 10),
            _credentialRow(context, 'Password', password),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done',
                style: TextStyle(
                    color: AppColors.black, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _credentialRow(BuildContext context, String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style:
                      const TextStyle(color: AppColors.grey, fontSize: 12)),
              Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        IconButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            showSnack(context, '$label copied.');
          },
          icon: const Icon(Icons.copy_rounded, size: 19),
        ),
      ],
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> member) async {
    final next =
        member['status']?.toString() == 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    try {
      await ApiClient.instance
          .patch(Endpoints.staffStatus(member['id']), {'status': next});
      if (!mounted) return;
      showSnack(
        context,
        next == 'ACTIVE'
            ? '${member['name']} activated.'
            : '${member['name']} deactivated.',
      );
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Delete permanently?'),
        content: Text(
          '${member['name']} will be removed for good and will never show again. Their email is freed, so they can register later as an owner. This cannot be undone.',
          style: const TextStyle(color: AppColors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete',
                style: TextStyle(
                    color: AppColors.red, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ApiClient.instance.delete(Endpoints.staffById(member['id']));
      if (!mounted) return;
      showSnack(context, '${member['name']} deleted permanently.');
      _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.black,
          onRefresh: _load,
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
                  Text('Team',
                      style: Theme.of(context).textTheme.headlineMedium),
                ],
              ).animate().fadeIn(duration: 450.ms),
              const SizedBox(height: 6),
              const Text(
                'People who verify visitors at reception.',
                style: TextStyle(color: AppColors.grey),
              ),
              const SizedBox(height: 20),
              PremiumButton(
                label: 'Add team member',
                yellow: true,
                onPressed: _add,
              ),
              const SizedBox(height: 24),
              if (_loading)
                const Column(
                  children: [
                    ShimmerBox(height: 110),
                    SizedBox(height: 14),
                    ShimmerBox(height: 110),
                  ],
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load team',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              else if (_members.isEmpty)
                const EmptyState(
                  icon: Icons.group_outlined,
                  title: 'No team members yet',
                  message:
                      'Add a team member and their login details will be emailed.',
                )
              else
                ...[
                  for (final member in _members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _MemberCard(
                        member: member,
                        onEdit: () => _edit(member),
                        onReset: () => _resetPassword(member),
                        onToggle: () => _toggleStatus(member),
                        onDelete: () => _delete(member),
                      ),
                    ),
                ].staggered(),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.onEdit,
    required this.onReset,
    required this.onToggle,
    required this.onDelete,
  });

  final Map<String, dynamic> member;
  final VoidCallback onEdit;
  final VoidCallback onReset;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = member['name']?.toString() ?? 'Team member';
    final active = member['status']?.toString() == 'ACTIVE';
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  name.isEmpty ? 'T' : name[0].toUpperCase(),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(
                      [
                        if ((member['designation']?.toString() ?? '')
                            .isNotEmpty)
                          member['designation'].toString(),
                        if (member['username'] != null)
                          member['username'].toString(),
                        if (member['email'] != null)
                          member['email'].toString(),
                        if (member['phone'] != null)
                          member['phone'].toString(),
                      ].join(' · '),
                      style:
                          const TextStyle(color: AppColors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              StatusDotBadge(status: member['status']?.toString() ?? ''),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _action('Edit', Icons.edit_outlined, onEdit),
              _action('Reset password', Icons.lock_reset_rounded, onReset),
              _action(
                active ? 'Deactivate' : 'Activate',
                active
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                onToggle,
              ),
              _action('Delete', Icons.delete_outline_rounded, onDelete,
                  danger: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon, VoidCallback onTap,
      {bool danger = false}) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? AppColors.red : AppColors.black,
        side: BorderSide(
            color: danger ? AppColors.red.withValues(alpha: 0.4) : AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}

class _MemberFormSheet extends StatefulWidget {
  const _MemberFormSheet({this.member});
  final Map<String, dynamic>? member;

  @override
  State<_MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends State<_MemberFormSheet> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _designation = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _saving = false;

  bool get _isEdit => widget.member != null;

  @override
  void initState() {
    super.initState();
    final member = widget.member;
    if (member != null) {
      _name.text = member['name']?.toString() ?? '';
      _email.text = member['email']?.toString() ?? '';
      _phone.text = member['phone']?.toString() ?? '';
      _designation.text = member['designation']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _designation, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'Enter the team member name.');
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showSnack(context, 'Enter a valid email. Login details go there.');
      return;
    }
    if (!_isEdit && _password.text.length < 8) {
      showSnack(context, 'Set a password of at least 8 characters.');
      return;
    }
    if (_isEdit &&
        _password.text.isNotEmpty &&
        _password.text.length < 8) {
      showSnack(context, 'Password must be at least 8 characters.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await ApiClient.instance.patch(Endpoints.staffById(widget.member!['id']), {
          'name': name,
          'email': email,
          'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          'designation': _designation.text.trim().isEmpty
              ? null
              : _designation.text.trim(),
          if (_password.text.isNotEmpty) 'password': _password.text,
        });
        if (!mounted) return;
        showSnack(context, 'Team member updated.');
      } else {
        final data = _map(await ApiClient.instance.post(Endpoints.staff, {
          'name': name,
          'email': email,
          'password': _password.text,
          'businessId': Session.user?.businessId,
          if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
          if (_designation.text.trim().isNotEmpty)
            'designation': _designation.text.trim(),
        }));
        if (!mounted) return;
        final credentials = _map(data['credentials']);
        showSnack(
          context,
          'Team member added. Username ${credentials['username'] ?? data['username'] ?? ''} emailed with login details.',
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _isEdit ? 'Edit team member' : 'Add team member',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Login details are emailed. They set a new password on first login.',
              style: TextStyle(color: AppColors.grey),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile number'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _designation,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Designation (optional)'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _password,
              obscureText: !_showPassword,
              decoration: InputDecoration(
                labelText: _isEdit ? 'New password' : 'Password',
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(_showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                ),
              ),
            ),
            const SizedBox(height: 22),
            PremiumButton(
              label: _isEdit ? 'Save changes' : 'Add team member',
              yellow: true,
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
