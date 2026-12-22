import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/push_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../../core/file_export.dart';
import '../templates/pass_preview.dart';

/// Super Admin screens: Users, Plans (CRUD), Templates, Payments,
/// To-Do Insights + export, Notifications. Dashboard lives in
/// admin_home.dart.
/// Paths not yet in core/endpoints.dart (parent to consolidate):
/// admin user status, admin template by id, admin subscriptions.

String adminMoney(dynamic value) {
  final amount = (value as num?)?.toDouble() ?? 0;
  return '₹${NumberFormat.decimalPattern('en_IN').format(amount.round())}';
}

String adminDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? '' : DateFormat('d MMM yyyy').format(date.toLocal());
}

String roleLabel(String? role) {
  switch (role) {
    case 'SUPER_ADMIN':
      return 'Super Admin';
    case 'OWNER':
      return 'Owner';
    case 'STAFF':
      return 'Team member';
    default:
      return role ?? '';
  }
}

Widget adminHeader(String title, String subtitle) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: AppColors.grey)),
      const SizedBox(height: 20),
    ],
  );
}

Widget filterChips({
  required List<(String, String)> options,
  required String value,
  required ValueChanged<String> onChanged,
}) {
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (optionValue, label) in options)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: value == optionValue,
              showCheckmark: false,
              selectedColor: AppColors.yellow,
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.line),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: value == optionValue ? AppColors.black : AppColors.grey,
              ),
              onSelected: (_) => onChanged(optionValue),
            ),
          ),
      ],
    ),
  );
}

// ───────────────────────────── Users ─────────────────────────────

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _search = TextEditingController();
  bool _loading = true;
  String? _error;
  String _role = '';
  List<Map<String, dynamic>> _users = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ApiClient.instance.get(
        Endpoints.adminUsers,
        query: <String, dynamic>{
          'limit': 100,
          if (_role.isNotEmpty) 'role': _role,
          if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
        },
      );
      if (!mounted) return;
      setState(() {
        _users = asMapList(asMap(data)['items']);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.black,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
        children: [
          adminHeader('Users', 'Owners and their team members.'),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Search name, email, phone…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                onPressed: _load,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 14),
          filterChips(
            options: const <(String, String)>[
              ('', 'All'),
              ('OWNER', 'Owners'),
              ('STAFF', 'Team'),
            ],
            value: _role,
            onChanged: (v) {
              setState(() => _role = v);
              _load();
            },
          ),
          const SizedBox(height: 18),
          if (_loading)
            const Column(children: [
              ShimmerBox(height: 92),
              SizedBox(height: 12),
              ShimmerBox(height: 92),
            ])
          else if (_error != null)
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load users',
              message: _error!,
              actionLabel: 'Try again',
              onAction: _load,
            )
          else if (_users.isEmpty)
            const EmptyState(
              icon: Icons.group_outlined,
              title: 'No users found',
              message: 'Try a different search or filter.',
            )
          else
            ...[
              for (final user in _users)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PremiumCard(
                    padding: const EdgeInsets.all(18),
                    onTap: () async {
                      await Navigator.of(context).push(
                        PremiumPageRoute(
                          builder: (_) =>
                              AdminUserDetailScreen(userId: user['id']),
                        ),
                      );
                      if (mounted) _load();
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppColors.yellow,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            (user['name']?.toString().trim().isNotEmpty == true
                                    ? user['name'].toString().trim()[0]
                                    : 'U')
                                .toUpperCase(),
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user['name']?.toString() ?? 'User',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                <String>[
                                  roleLabel(user['role']?.toString()),
                                  if (user['email'] != null)
                                    user['email'].toString(),
                                  if ((user['businessCount'] as num? ?? 0) > 0)
                                    '${user['businessCount']} business',
                                  if ((user['staffCount'] as num? ?? 0) > 0)
                                    '${user['staffCount']} team',
                                ].join(' · '),
                                style: const TextStyle(
                                    color: AppColors.grey, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        StatusDotBadge(
                            status: user['status']?.toString() ?? ''),
                      ],
                    ),
                  ),
                ),
            ].staggered(),
        ],
      ),
    );
  }
}

class AdminUserDetailScreen extends StatefulWidget {
  const AdminUserDetailScreen({super.key, required this.userId});

  final Object? userId;

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  bool _loading = true;
  bool _working = false;
  String? _error;
  Map<String, dynamic> _user = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data =
          await ApiClient.instance.get(Endpoints.adminUser(widget.userId));
      if (!mounted) return;
      setState(() {
        _user = asMap(data);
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
    }
  }

  Future<void> _setStatus(String status) async {
    final name = _user['name']?.toString() ?? 'This user';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'ACTIVE' ? 'Activate user?' : 'Deactivate user?'),
        content: Text(
          status == 'ACTIVE'
              ? '$name will be able to sign in again.'
              : '$name will not be able to sign in until reactivated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              status == 'ACTIVE' ? 'Activate' : 'Deactivate',
              style: TextStyle(
                color: status == 'ACTIVE' ? AppColors.green : AppColors.red,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await ApiClient.instance
          .patch(Endpoints.adminUserStatus(widget.userId), {'status': status});
      if (!mounted) return;
      showSnack(
        context,
        status == 'ACTIVE' ? 'User activated.' : 'User deactivated.',
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Widget _infoRow(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label,
                style: const TextStyle(
                    color: AppColors.grey, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final businesses = asMapList(_user['ownedBusinesses']);
    final staff = asMapList(_user['staff']);
    final subscription = asMap(_user['activeSubscription']);
    final plan = asMap(subscription['plan']);
    final isActive = _user['status'] == 'ACTIVE';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('User detail',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _loading
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: ShimmerBox(height: 220),
              )
            : _error != null
                ? EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load user',
                    message: _error!,
                    actionLabel: 'Try again',
                    onAction: _load,
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
                    children: [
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
                                (_user['name']
                                            ?.toString()
                                            .trim()
                                            .isNotEmpty ==
                                        true
                                    ? _user['name'].toString().trim()[0]
                                    : 'U')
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
                                    _user['name']?.toString() ?? 'User',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${roleLabel(_user['role']?.toString())} · ${_user['status'] ?? ''}',
                                    style:
                                        const TextStyle(color: Colors.white60),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      PremiumCard(
                        child: Column(
                          children: [
                            _infoRow('Email', _user['email']?.toString()),
                            _infoRow('Phone', _user['phone']?.toString()),
                            _infoRow(
                                'Username', _user['username']?.toString()),
                            _infoRow('Joined', adminDate(_user['createdAt'])),
                            _infoRow(
                                'Last login', adminDate(_user['lastLoginAt'])),
                            if (plan.isNotEmpty)
                              _infoRow(
                                'Plan',
                                '${plan['name'] ?? ''} · until ${adminDate(subscription['currentPeriodEnd'])}',
                              ),
                          ],
                        ),
                      ),
                      if (businesses.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        const SectionHeader(title: 'Businesses'),
                        const SizedBox(height: 12),
                        for (final business in businesses)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PremiumCard(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          business['name']?.toString() ??
                                              'Business',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800),
                                        ),
                                        Text(
                                          <String>[
                                            if (business['category'] != null)
                                              business['category'].toString(),
                                            if (business['city'] != null)
                                              business['city'].toString(),
                                            if (asMap(business['template'])
                                                .isNotEmpty)
                                              'Pass: ${asMap(business['template'])['name']}',
                                          ].join(' · '),
                                          style: const TextStyle(
                                              color: AppColors.grey,
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusDotBadge(
                                      status:
                                          business['status']?.toString() ??
                                              ''),
                                ],
                              ),
                            ),
                          ),
                      ],
                      if (staff.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        const SectionHeader(title: 'Team members'),
                        const SizedBox(height: 12),
                        for (final member in staff)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PremiumCard(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          member['name']?.toString() ??
                                              'Team member',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800),
                                        ),
                                        Text(
                                          <String>[
                                            if (member['username'] != null)
                                              member['username'].toString(),
                                            if (asMap(member['staffBusiness'])
                                                .isNotEmpty)
                                              asMap(member['staffBusiness'])[
                                                      'name']
                                                  .toString(),
                                          ].join(' · '),
                                          style: const TextStyle(
                                              color: AppColors.grey,
                                              fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusDotBadge(
                                      status: member['status']?.toString() ??
                                          ''),
                                ],
                              ),
                            ),
                          ),
                      ],
                      if (_user['role'] != 'SUPER_ADMIN') ...[
                        const SizedBox(height: 26),
                        PremiumButton(
                          label: isActive ? 'Deactivate user' : 'Activate user',
                          yellow: !isActive,
                          loading: _working,
                          onPressed: () =>
                              _setStatus(isActive ? 'INACTIVE' : 'ACTIVE'),
                        ),
                      ],
                    ],
                  ),
      ),
    );
  }
}

// ───────────────────────────── Plans ─────────────────────────────

const List<(String, String)> planFeatureFields = <(String, String)>[
  ('hasAnalytics', 'Analytics'),
  ('hasCustomBranding', 'Custom branding'),
  ('hasBusinessCard', 'Business card pass'),
  ('hasReminders', 'Appointment reminders'),
  ('hasExportCsv', 'Export CSV'),
  ('hasVisitorHistory', 'Visitor history'),
  ('hasNoShowTracking', 'No-show tracking'),
  ('hasWhatsappShare', 'WhatsApp share'),
  ('hasPrioritySupport', 'Priority support'),
];

class AdminPlansScreen extends StatefulWidget {
  const AdminPlansScreen({super.key});

  @override
  State<AdminPlansScreen> createState() => _AdminPlansScreenState();
}

class _AdminPlansScreenState extends State<AdminPlansScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _plans = const [];
  int? _togglingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.adminPlans);
      if (!mounted) return;
      setState(() {
        _plans = asMapList(data);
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
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> plan, bool active) async {
    setState(() => _togglingId = (plan['id'] as num?)?.toInt());
    try {
      await ApiClient.instance
          .patch(Endpoints.adminPlan(plan['id']), {'isActive': active});
      if (!mounted) return;
      showSnack(
        context,
        active
            ? '${plan['name']} is visible on pricing.'
            : '${plan['name']} hidden from pricing.',
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _togglingId = null);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? plan]) async {
    await Navigator.of(context).push(
      PremiumPageRoute(builder: (_) => AdminPlanEditorScreen(plan: plan)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.black,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
        children: [
          adminHeader('Plans', 'Pricing, limits and feature switches.'),
          PremiumButton(
            label: 'Create plan',
            yellow: true,
            onPressed: () => _openEditor(),
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Column(children: [
              ShimmerBox(height: 130),
              SizedBox(height: 12),
              ShimmerBox(height: 130),
            ])
          else if (_error != null)
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load plans',
              message: _error!,
              actionLabel: 'Try again',
              onAction: _load,
            )
          else if (_plans.isEmpty)
            const EmptyState(
              icon: Icons.credit_card_outlined,
              title: 'No plans yet',
              message: 'Plans you create will appear here.',
            )
          else
            ...[
              for (final plan in _plans)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PremiumCard(
                    onTap: () => _openEditor(plan),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                plan['name']?.toString() ?? 'Plan',
                                style: const TextStyle(
                                    fontSize: 19, fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (plan['isPopular'] == true)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.yellow,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Popular',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                            const SizedBox(width: 8),
                            if (_togglingId ==
                                (plan['id'] as num?)?.toInt())
                              const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: AppColors.black),
                              )
                            else
                              Switch(
                                value: plan['isActive'] == true,
                                activeColor: AppColors.black,
                                activeTrackColor: AppColors.yellow,
                                onChanged: (v) => _toggleActive(plan, v),
                              ),
                          ],
                        ),
                        Text(
                          <String>[
                            if (plan['code'] != null) plan['code'].toString(),
                            if (plan['slug'] != null) plan['slug'].toString(),
                            plan['isActive'] == true
                                ? 'Visible on pricing'
                                : 'Hidden from pricing',
                            '${plan['subscriptionCount'] ?? 0} subscriptions',
                          ].join(' · '),
                          style: const TextStyle(
                              color: AppColors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${adminMoney(plan['finalPriceMonthly'])}/month · ${adminMoney(plan['finalPriceYearly'])}/year',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final (field, label) in planFeatureFields)
                              if (asMap(plan['features'])[field] == true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border:
                                        Border.all(color: AppColors.line),
                                  ),
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ].staggered(),
        ],
      ),
    );
  }
}

class AdminPlanEditorScreen extends StatefulWidget {
  const AdminPlanEditorScreen({super.key, this.plan});

  final Map<String, dynamic>? plan;

  @override
  State<AdminPlanEditorScreen> createState() => _AdminPlanEditorScreenState();
}

class _AdminPlanEditorScreenState extends State<AdminPlanEditorScreen> {
  final Map<String, TextEditingController> _fields =
      <String, TextEditingController>{
    for (final key in const <String>[
      'name',
      'code',
      'slug',
      'description',
      'badge',
      'priceMonthly',
      'priceYearly',
      'discountMonthlyPercent',
      'discountYearlyPercent',
      'maxAppointmentsPerMonth',
      'maxStaff',
      'maxBusinesses',
      'sortOrder',
      'featureList',
    ])
      key: TextEditingController(),
  };
  final Map<String, bool> _features = <String, bool>{
    for (final (field, _) in planFeatureFields) field: false,
  };
  bool _isPopular = false;
  bool _isActive = true;
  bool _saving = false;
  bool _loadingTemplates = true;
  List<Map<String, dynamic>> _platformTemplates = const [];
  final Set<int> _templateIds = <int>{};

  bool get _isEdit => widget.plan != null;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    if (plan != null) {
      for (final key in _fields.keys) {
        if (key == 'featureList') {
          _fields[key]!.text = (plan['featureList'] as List? ?? const [])
              .map((e) => e.toString())
              .join('\n');
        } else {
          _fields[key]!.text = plan[key]?.toString() ?? '';
        }
      }
      final features = asMap(plan['features']);
      for (final (field, _) in planFeatureFields) {
        _features[field] = features[field] == true;
      }
      _isPopular = plan['isPopular'] == true;
      _isActive = plan['isActive'] == true;
      for (final template in asMapList(plan['templates'])) {
        final id = (template['id'] as num?)?.toInt();
        if (id != null) _templateIds.add(id);
      }
    } else {
      _fields['maxAppointmentsPerMonth']!.text = '6';
      _fields['maxStaff']!.text = '1';
      _fields['maxBusinesses']!.text = '1';
      _fields['priceMonthly']!.text = '0';
      _fields['priceYearly']!.text = '0';
      _fields['discountMonthlyPercent']!.text = '0';
      _fields['discountYearlyPercent']!.text = '0';
      _features['hasWhatsappShare'] = true;
    }
    _loadTemplates();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.adminTemplates);
      if (!mounted) return;
      setState(() {
        _platformTemplates = asMapList(asMap(data)['templates'])
            .where((t) => t['isCustom'] != true)
            .toList();
        _loadingTemplates = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingTemplates = false);
    }
  }

  double _number(String key) =>
      double.tryParse(_fields[key]!.text.trim()) ?? 0;
  int _integer(String key) =>
      int.tryParse(_fields[key]!.text.trim()) ?? 0;

  Future<void> _save() async {
    if (_fields['name']!.text.trim().isEmpty ||
        _fields['code']!.text.trim().isEmpty) {
      showSnack(context, 'Plan name and code are required.');
      return;
    }
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'name': _fields['name']!.text.trim(),
      'code': _fields['code']!.text.trim().toUpperCase(),
      if (_fields['slug']!.text.trim().isNotEmpty)
        'slug': _fields['slug']!.text.trim(),
      'description': _fields['description']!.text.trim(),
      'badge': _fields['badge']!.text.trim().isEmpty
          ? null
          : _fields['badge']!.text.trim(),
      'priceMonthly': _number('priceMonthly'),
      'priceYearly': _number('priceYearly'),
      'discountMonthlyPercent': _integer('discountMonthlyPercent'),
      'discountYearlyPercent': _integer('discountYearlyPercent'),
      'maxAppointmentsPerMonth': _integer('maxAppointmentsPerMonth'),
      'maxStaff': _integer('maxStaff'),
      'maxBusinesses': _integer('maxBusinesses'),
      'sortOrder': _integer('sortOrder'),
      'isPopular': _isPopular,
      'isActive': _isActive,
      'features': _features,
      'featureList': _fields['featureList']!
          .text
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList(),
      'templateIds': _templateIds.toList(),
    };
    try {
      if (_isEdit) {
        await ApiClient.instance
            .patch(Endpoints.adminPlan(widget.plan!['id']), body);
      } else {
        await ApiClient.instance.post(Endpoints.adminPlans, body);
      }
      if (!mounted) return;
      showSnack(context, _isEdit ? 'Plan saved.' : 'Plan created.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this plan?'),
        content: const Text(
            'If the plan has subscriptions or payments it will only be hidden from pricing, so history stays safe.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child:
                const Text('Delete', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.delete(Endpoints.adminPlan(widget.plan!['id']));
      if (!mounted) return;
      showSnack(context, 'Plan deleted / hidden.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, String label,
      {bool number = false, int lines = 1, String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: _fields[key],
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.multiline,
        maxLines: lines,
        decoration: InputDecoration(labelText: label, helperText: helper),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: Text(
          _isEdit ? 'Edit plan' : 'Create plan',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
          children: [
            _field('name', 'Plan name'),
            Row(children: [
              Expanded(child: _field('code', 'Code (e.g. PRO)')),
              const SizedBox(width: 12),
              Expanded(child: _field('slug', 'Slug')),
            ]),
            _field('description', 'Description', lines: 2),
            _field('badge', 'Badge (optional)'),
            Row(children: [
              Expanded(
                  child: _field('priceMonthly', 'Monthly price ₹',
                      number: true)),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      _field('priceYearly', 'Yearly price ₹', number: true)),
            ]),
            Row(children: [
              Expanded(
                  child: _field(
                      'discountMonthlyPercent', 'Monthly discount %',
                      number: true)),
              const SizedBox(width: 12),
              Expanded(
                  child: _field('discountYearlyPercent', 'Yearly discount %',
                      number: true)),
            ]),
            Row(children: [
              Expanded(
                  child: _field(
                      'maxAppointmentsPerMonth', 'Appointments / month',
                      number: true, helper: '-1 = unlimited')),
              const SizedBox(width: 12),
              Expanded(
                  child: _field('maxStaff', 'Team accounts',
                      number: true, helper: '-1 = unlimited')),
            ]),
            Row(children: [
              Expanded(
                  child: _field('maxBusinesses', 'Businesses', number: true)),
              const SizedBox(width: 12),
              Expanded(
                  child: _field('sortOrder', 'Sort order', number: true)),
            ]),
            _field('featureList', 'Feature lines (one per line)', lines: 4),
            const SizedBox(height: 8),
            const SectionHeader(title: 'Features'),
            const SizedBox(height: 8),
            PremiumCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Column(
                children: [
                  for (final (field, label) in planFeatureFields)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(label,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      value: _features[field] == true,
                      activeColor: AppColors.black,
                      activeTrackColor: AppColors.yellow,
                      onChanged: (v) => setState(() => _features[field] = v),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Popular plan',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    value: _isPopular,
                    activeColor: AppColors.black,
                    activeTrackColor: AppColors.yellow,
                    onChanged: (v) => setState(() => _isPopular = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active on pricing',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    value: _isActive,
                    activeColor: AppColors.black,
                    activeTrackColor: AppColors.yellow,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Templates in this plan'),
            const SizedBox(height: 10),
            if (_loadingTemplates)
              const ShimmerBox(height: 90)
            else if (_platformTemplates.isEmpty)
              const Text('No platform templates yet.',
                  style: TextStyle(color: AppColors.grey))
            else
              PremiumCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                child: Column(
                  children: [
                    for (final template in _platformTemplates)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.black,
                        checkColor: AppColors.yellow,
                        title: Text(
                          template['name']?.toString() ?? 'Template',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                            template['category']?.toString() ?? ''),
                        value: _templateIds
                            .contains((template['id'] as num?)?.toInt()),
                        onChanged: (v) {
                          final id = (template['id'] as num?)?.toInt();
                          if (id == null) return;
                          setState(() {
                            if (v == true) {
                              _templateIds.add(id);
                            } else {
                              _templateIds.remove(id);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            PremiumButton(
              label: _isEdit ? 'Save plan' : 'Create plan',
              yellow: true,
              loading: _saving,
              onPressed: _save,
            ),
            if (_isEdit) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _saving ? null : _delete,
                child: const Text(
                  'Delete plan',
                  style: TextStyle(
                      color: AppColors.red, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ────────────────────────── Admin templates ──────────────────────────

class AdminTemplatesScreen extends StatefulWidget {
  const AdminTemplatesScreen({super.key});

  @override
  State<AdminTemplatesScreen> createState() => _AdminTemplatesScreenState();
}

class _AdminTemplatesScreenState extends State<AdminTemplatesScreen> {
  bool _loading = true;
  String? _error;
  String _category = '';
  String _creator = ''; // '' | PLATFORM | BUSINESS
  List<String> _categories = const [];
  List<Map<String, dynamic>> _templates = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ApiClient.instance.get(
        Endpoints.adminTemplates,
        query: <String, dynamic>{
          if (_category.isNotEmpty) 'category': _category,
        },
      );
      final map = asMap(data);
      if (!mounted) return;
      setState(() {
        _templates = asMapList(map['templates']);
        _categories = (map['categories'] as List? ?? const [])
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList();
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
    }
  }

  List<Map<String, dynamic>> get _visible => _creator.isEmpty
      ? _templates
      : _templates.where((t) => t['creatorType'] == _creator).toList();

  Future<void> _toggleActive(Map<String, dynamic> template, bool active) async {
    try {
      await ApiClient.instance
          .patch(Endpoints.adminTemplate(template['id']), {'isActive': active});
      if (!mounted) return;
      showSnack(context,
          active ? 'Template activated.' : 'Template deactivated.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete template?'),
        content: Text(
            '"${template['name']}" — if businesses or plans use it, it will only be deactivated.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child:
                const Text('Delete', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiClient.instance.delete(Endpoints.adminTemplate(template['id']));
      if (!mounted) return;
      showSnack(context, 'Template deleted / deactivated.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? template]) async {
    await Navigator.of(context).push(
      PremiumPageRoute(
          builder: (_) => AdminTemplateEditorScreen(template: template)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.black,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
        children: [
          adminHeader(
              'Templates', 'Platform templates and owner-created passes.'),
          PremiumButton(
            label: 'Create platform template',
            yellow: true,
            onPressed: () => _openEditor(),
          ),
          const SizedBox(height: 16),
          InaaiDropdown<String>(
            label: 'Category',
            value: _category,
            options: <(String, String)>[
              ('', 'All categories'),
              for (final category in _categories) (category, category),
            ],
            onChanged: (value) {
              setState(() => _category = value);
              _load();
            },
          ),
          const SizedBox(height: 14),
          filterChips(
            options: const <(String, String)>[
              ('', 'All creators'),
              ('PLATFORM', 'Platform / Admin'),
              ('BUSINESS', 'Business own'),
            ],
            value: _creator,
            onChanged: (v) => setState(() => _creator = v),
          ),
          const SizedBox(height: 18),
          if (_loading)
            const Column(children: [
              ShimmerBox(height: 210),
              SizedBox(height: 14),
              ShimmerBox(height: 210),
            ])
          else if (_error != null)
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load templates',
              message: _error!,
              actionLabel: 'Try again',
              onAction: _load,
            )
          else if (_visible.isEmpty)
            const EmptyState(
              icon: Icons.style_outlined,
              title: 'No templates found',
              message: 'Try a different category or creator filter.',
            )
          else
            ...[
              for (final template in _visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: PremiumCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PassPreview(
                          design: asMap(template['designConfig']),
                          businessName:
                              template['creatorBusinessName']?.toString() ??
                                  'Business name',
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                template['name']?.toString() ?? 'Template',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Switch(
                              value: template['isActive'] == true,
                              activeColor: AppColors.black,
                              activeTrackColor: AppColors.yellow,
                              onChanged: (v) => _toggleActive(template, v),
                            ),
                          ],
                        ),
                        Text(
                          <String>[
                            'Creator: ${template['creatorLabel'] ?? 'Platform / Admin'}',
                            if (template['creatorName'] != null)
                              template['creatorName'].toString(),
                            if (template['creatorEmail'] != null)
                              template['creatorEmail'].toString(),
                          ].join(' · '),
                          style: const TextStyle(
                              color: AppColors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          <String>[
                            if (template['category'] != null)
                              'Category: ${template['category']}',
                            if (template['creatorBusinessCategory'] != null)
                              'Business category: ${template['creatorBusinessCategory']}',
                            '${template['businessCount'] ?? 0} businesses using',
                            if ((template['planNames'] as List? ?? const [])
                                .isNotEmpty)
                              'Plans: ${(template['planNames'] as List).join(', ')}',
                          ].join(' · '),
                          style: const TextStyle(
                              color: AppColors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: PremiumButton(
                                label: 'Edit',
                                onPressed: () => _openEditor(template),
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              onPressed: () => _delete(template),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColors.red),
                              tooltip: 'Delete',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ].staggered(),
        ],
      ),
    );
  }
}

class AdminTemplateEditorScreen extends StatefulWidget {
  const AdminTemplateEditorScreen({super.key, this.template});

  final Map<String, dynamic>? template;

  @override
  State<AdminTemplateEditorScreen> createState() =>
      _AdminTemplateEditorScreenState();
}

class _AdminTemplateEditorScreenState
    extends State<AdminTemplateEditorScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _slug = TextEditingController();
  final TextEditingController _category = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String _layout = 'corner-qr';
  double _radius = 16;
  bool _saving = false;
  final Map<String, Color> _colors = <String, Color>{
    'headerBg': AppColors.black,
    'headerText': Colors.white,
    'bodyBg': Colors.white,
    'bodyText': AppColors.ink,
    'accent': AppColors.yellow,
  };

  bool get _isEdit => widget.template != null;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    if (template != null) {
      _name.text = template['name']?.toString() ?? '';
      _slug.text = template['slug']?.toString() ?? '';
      _category.text = template['category']?.toString() ?? '';
      _description.text = template['description']?.toString() ?? '';
      final design = asMap(template['designConfig']);
      _layout = design['layout']?.toString() ?? 'corner-qr';
      _radius =
          (asMap(design['style'])['radius'] as num?)?.toDouble() ?? 16;
      final colors = asMap(design['colors']);
      for (final key in _colors.keys.toList()) {
        _colors[key] = hexColor(colors[key], _colors[key]!);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _slug, _category, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> get _design => <String, dynamic>{
        'layout': _layout,
        'colors': <String, dynamic>{
          for (final e in _colors.entries) e.key: toHex(e.value),
        },
        'style': <String, dynamic>{
          'radius': _radius.round(),
          'showLogo': true,
          'showPassCode': true,
        },
        'editable': <String, dynamic>{
          'logo': true,
          'businessName': true,
          'tagline': true,
          'contact': true,
          'colors': true,
          'footerText': false,
        },
        'defaults': <String, dynamic>{
          'tagline': 'Welcome',
          'footerText': 'Powered by inaai',
        },
      };

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Give the template a name.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await ApiClient.instance
            .patch(Endpoints.adminTemplate(widget.template!['id']), {
          'name': _name.text.trim(),
          'category': _category.text.trim().isEmpty
              ? 'General'
              : _category.text.trim(),
          'description': _description.text.trim(),
          'designConfig': _design,
        });
      } else {
        final slug = _slug.text.trim().isNotEmpty
            ? _slug.text.trim()
            : _name.text
                .trim()
                .toLowerCase()
                .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                .replaceAll(RegExp(r'^-|-+$'), '');
        await ApiClient.instance.post(Endpoints.adminTemplates, {
          'name': _name.text.trim(),
          'slug': slug,
          'category': _category.text.trim().isEmpty
              ? 'General'
              : _category.text.trim(),
          'description': _description.text.trim(),
          'designConfig': _design,
        });
      }
      if (!mounted) return;
      showSnack(context, _isEdit ? 'Template saved.' : 'Template created.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: Text(
          _isEdit ? 'Edit template' : 'Create template',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
          children: [
            PassPreview(design: _design, radiusOverride: _radius),
            const SizedBox(height: 22),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Template name'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _slug,
              enabled: !_isEdit,
              decoration: InputDecoration(
                labelText: 'Slug',
                helperText: _isEdit ? 'Slug cannot change' : 'Auto from name if empty',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Layout'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              children: [
                for (final (value, label) in const <(String, String)>[
                  ('corner-qr', 'Corner QR'),
                  ('center-qr', 'Center QR'),
                  ('side-qr', 'Side QR'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _layout == value,
                    showCheckmark: false,
                    selectedColor: AppColors.yellow,
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.line),
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.black),
                    onSelected: (_) => setState(() => _layout = value),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ColorRow(
              label: 'Header background',
              value: _colors['headerBg']!,
              onChanged: (c) => setState(() => _colors['headerBg'] = c),
            ),
            ColorRow(
              label: 'Header text',
              value: _colors['headerText']!,
              onChanged: (c) => setState(() => _colors['headerText'] = c),
            ),
            ColorRow(
              label: 'Body background',
              value: _colors['bodyBg']!,
              onChanged: (c) => setState(() => _colors['bodyBg'] = c),
            ),
            ColorRow(
              label: 'Body text',
              value: _colors['bodyText']!,
              onChanged: (c) => setState(() => _colors['bodyText'] = c),
            ),
            ColorRow(
              label: 'Accent',
              value: _colors['accent']!,
              onChanged: (c) => setState(() => _colors['accent'] = c),
            ),
            CurveSlider(
              value: _radius,
              onChanged: (v) => setState(() => _radius = v),
            ),
            const SizedBox(height: 18),
            PremiumButton(
              label: _isEdit ? 'Save template' : 'Create template',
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

// ───────────────────────────── Payments ─────────────────────────────

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  bool _loading = true;
  String? _error;
  String _status = '';
  String _tab = 'payments'; // payments | subscriptions
  double _totalCollected = 0;
  List<Map<String, dynamic>> _payments = const [];
  List<Map<String, dynamic>> _subscriptions = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get(
          Endpoints.adminPayments,
          query: <String, dynamic>{
            if (_status.isNotEmpty) 'status': _status,
          },
        ),
        ApiClient.instance.get(Endpoints.adminSubscriptions),
      ]);
      if (!mounted) return;
      final paymentsMap = asMap(results[0]);
      setState(() {
        _totalCollected =
            (paymentsMap['totalCollected'] as num?)?.toDouble() ?? 0;
        _payments = asMapList(paymentsMap['payments']);
        _subscriptions = asMapList(results[1]);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('Payments',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.black,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
            children: [
              StatCard(
                label: 'Total collected',
                value: adminMoney(_totalCollected),
                caption: 'Successful payments in this filter',
                black: true,
              ),
              const SizedBox(height: 18),
              filterChips(
                options: const <(String, String)>[
                  ('payments', 'Payments'),
                  ('subscriptions', 'Active subscriptions'),
                ],
                value: _tab,
                onChanged: (v) => setState(() => _tab = v),
              ),
              const SizedBox(height: 14),
              if (_tab == 'payments')
                filterChips(
                  options: const <(String, String)>[
                    ('', 'All status'),
                    ('SUCCESS', 'Success'),
                    ('PENDING', 'Pending'),
                    ('FAILED', 'Failed'),
                  ],
                  value: _status,
                  onChanged: (v) {
                    setState(() => _status = v);
                    _load();
                  },
                ),
              const SizedBox(height: 18),
              if (_loading)
                const Column(children: [
                  ShimmerBox(height: 96),
                  SizedBox(height: 12),
                  ShimmerBox(height: 96),
                ])
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load payments',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              else if (_tab == 'payments') ...[
                if (_payments.isEmpty)
                  const EmptyState(
                    icon: Icons.payments_outlined,
                    title: 'No payments',
                    message: 'Payments will appear here.',
                  )
                else
                  for (final payment in _payments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PremiumCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${asMap(payment['owner'])['name'] ?? 'Owner'} · ${asMap(payment['plan'])['name'] ?? 'Plan'}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    <String>[
                                      payment['billingCycle'] == 'YEARLY'
                                          ? 'Yearly'
                                          : 'Monthly',
                                      adminDate(payment['paidAt'] ??
                                          payment['createdAt']),
                                      if (payment['method'] != null)
                                        payment['method'].toString(),
                                      if (asMap(payment['owner'])['email'] !=
                                          null)
                                        asMap(payment['owner'])['email']
                                            .toString(),
                                    ].where((s) => s.isNotEmpty).join(' · '),
                                    style: const TextStyle(
                                        color: AppColors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(adminMoney(payment['amount']),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 5),
                                StatusDotBadge(
                                    status:
                                        payment['status']?.toString() ?? ''),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
              ] else ...[
                if (_subscriptions.isEmpty)
                  const EmptyState(
                    icon: Icons.workspace_premium_outlined,
                    title: 'No active subscriptions',
                    message: 'Active plan subscriptions will appear here.',
                  )
                else
                  for (final sub in _subscriptions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PremiumCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${asMap(sub['owner'])['name'] ?? 'Owner'} · ${asMap(sub['plan'])['name'] ?? 'Plan'}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                  Text(
                                    <String>[
                                      sub['billingCycle'] == 'YEARLY'
                                          ? 'Yearly'
                                          : 'Monthly',
                                      'Until ${adminDate(sub['currentPeriodEnd'])}',
                                      '${sub['appointmentsUsed'] ?? 0} appointments used',
                                    ].join(' · '),
                                    style: const TextStyle(
                                        color: AppColors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            StatusDotBadge(
                                status: sub['status']?.toString() ?? ''),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── To-Do insights ───────────────────────────

class AdminTodoInsightsScreen extends StatefulWidget {
  const AdminTodoInsightsScreen({super.key});

  @override
  State<AdminTodoInsightsScreen> createState() =>
      _AdminTodoInsightsScreenState();
}

class _AdminTodoInsightsScreenState extends State<AdminTodoInsightsScreen> {
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  Map<String, dynamic> _insights = const {};
  List<Map<String, dynamic>> _businesses = const [];
  List<String> _categories = const [];
  int? _businessId;
  String _category = '';
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    _to = DateTime.now();
    _from = _to.subtract(const Duration(days: 29));
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get(Endpoints.adminTodoInsights),
        ApiClient.instance.get(Endpoints.adminTodoExportOptions),
      ]);
      if (!mounted) return;
      final options = asMap(results[1]);
      setState(() {
        _insights = asMap(results[0]);
        _businesses = asMapList(options['businesses']);
        _categories = (options['categories'] as List? ?? const [])
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList();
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
    }
  }

  String _day(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  Future<void> _export({required bool pdf}) async {
    if (_to.isBefore(_from)) {
      showSnack(context, 'To date must be on or after from date.');
      return;
    }
    setState(() => _exporting = true);
    try {
      await downloadAndShare(
        pdf ? Endpoints.adminTodoExportPdf : Endpoints.adminTodoExportCsv,
        query: <String, dynamic>{
          'from': _day(_from),
          'to': _day(_to),
          if (_businessId != null) 'businessId': _businessId,
          if (_category.isNotEmpty) 'category': _category,
        },
        filename:
            'inaai-todos-${_day(_from)}-to-${_day(_to)}.${pdf ? 'pdf' : 'csv'}',
        mimeType: pdf ? 'application/pdf' : 'text/csv',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not download the export.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  Widget _rowsCard(String title, List<(String, String)> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          const Text('No data yet.', style: TextStyle(color: AppColors.grey))
        else
          PremiumCard(
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(rows[i].$1,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      Text(rows[i].$2,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  if (i != rows.length - 1) const Divider(height: 22),
                ],
              ],
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final byCategory = asMapList(_insights['byBusinessCategory']);
    final topCategories = asMapList(_insights['topTaskCategories']);
    final byWeekday = asMapList(_insights['byWeekday']);
    final byPriority = asMapList(_insights['byPriority']);
    final byRepeat = asMapList(_insights['byRepeat']);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('To-Do insights',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.black,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
            children: [
              if (_loading)
                const Column(children: [
                  ShimmerBox(height: 130),
                  SizedBox(height: 12),
                  ShimmerBox(height: 130),
                ])
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load insights',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              else ...[
                const Text(
                  'Anonymized usage only — counts and rates by category. Export below is the identifiable Super Admin report.',
                  style: TextStyle(color: AppColors.grey),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Businesses using',
                      value: '${_insights['businessesUsingTodo'] ?? 0}',
                      caption:
                          '${_insights['adoptionRate'] ?? 0}% of ${_insights['totalBusinesses'] ?? 0}',
                      black: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Tasks done',
                      value: '${_insights['doneTasks'] ?? 0}',
                      caption:
                          '${_insights['completionRate'] ?? 0}% of ${_insights['totalTasks'] ?? 0}',
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Peak weekday',
                      value: _insights['peakWeekday']?.toString() ?? '—',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Total tasks',
                      value: '${_insights['totalTasks'] ?? 0}',
                    ),
                  ),
                ]),
                const SizedBox(height: 26),
                _rowsCard('By business category', [
                  for (final row in byCategory)
                    (
                      row['category']?.toString() ?? 'Uncategorised',
                      '${row['done']}/${row['total']} · ${row['completionRate']}%',
                    ),
                ]),
                _rowsCard('Top task categories', [
                  for (final row in topCategories)
                    (
                      row['category']?.toString() ?? 'General',
                      '${row['count']}',
                    ),
                ]),
                _rowsCard('By weekday', [
                  for (final row in byWeekday)
                    (
                      row['day']?.toString() ?? '',
                      '${row['done']}/${row['total']} · ${row['completionRate']}%',
                    ),
                ]),
                _rowsCard('By priority', [
                  for (final row in byPriority)
                    (row['priority']?.toString() ?? '', '${row['count']}'),
                ]),
                _rowsCard('By repeat', [
                  for (final row in byRepeat)
                    (row['repeat']?.toString() ?? '', '${row['count']}'),
                ]),
                const SectionHeader(title: 'Export To-Do report'),
                const SizedBox(height: 6),
                const Text(
                  'Business-wise, category-wise and date-wise. Identifiable report for Super Admin only.',
                  style: TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
                InaaiDropdown<int?>(
                  label: 'Business',
                  value: _businessId,
                  options: <(int?, String)>[
                    (null, 'All businesses'),
                    for (final business in _businesses)
                      (
                        (business['id'] as num?)?.toInt(),
                        '${business['name'] ?? 'Business'}${business['category'] != null ? ' · ${business['category']}' : ''}'
                      ),
                  ],
                  onChanged: (value) => setState(() => _businessId = value),
                ),
                const SizedBox(height: 14),
                InaaiDropdown<String>(
                  label: 'Business category',
                  value: _category,
                  options: <(String, String)>[
                    ('', 'All categories'),
                    for (final category in _categories) (category, category),
                  ],
                  onChanged: (value) => setState(() => _category = value),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isFrom: true),
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text('From ${_day(_from)}'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.black,
                          side: const BorderSide(color: AppColors.line),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isFrom: false),
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text('To ${_day(_to)}'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.black,
                          side: const BorderSide(color: AppColors.line),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: PremiumButton(
                        label: 'Export PDF',
                        yellow: true,
                        loading: _exporting,
                        onPressed: () => _export(pdf: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PremiumButton(
                        label: 'Export CSV',
                        loading: _exporting,
                        onPressed: () => _export(pdf: false),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Notifications ───────────────────────────

/// Compose parity with web: saved templates (pick / save / update /
/// delete, with unsaved-changes tracking while editing), image
/// attachment (base64, max 500 KB), deep-link page, audiences (all /
/// owners / team / one business / selected businesses / logged-out
/// devices), send now or schedule for a future Asia/Kolkata date and
/// time (scheduled items can be cancelled from history), test-send
/// to this device, and send history + registered devices (10 per
/// page each).
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _businessSearch = TextEditingController();
  final TextEditingController _manualBusinessIds = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  static const int _maxImageBytes = 500 * 1024;

  String _audience = 'all';
  String _page = '';

  // Send timing. _scheduledAt is a naive date-time holding the
  // Asia/Kolkata wall-clock time the admin picked; it is converted
  // to UTC only for the scheduledAt value sent to the backend, so
  // the chosen time means the same thing on any device time zone.
  bool _scheduleMode = false;
  DateTime? _scheduledAt;
  final Set<int> _cancellingIds = <int>{};
  bool _loading = true;
  bool _sending = false;
  bool _testing = false;
  bool _savingTemplate = false;
  String? _error;
  List<Map<String, dynamic>> _history = const [];
  // Server-side pagination: only 10 rows are loaded at a time.
  static const int _pageSize = 10;
  int _historyPage = 1;
  int _historyTotal = 0;
  int _historyTotalPages = 1;
  bool _historyPaging = false;
  List<Map<String, dynamic>> _devices = const [];
  int _devicesPage = 1;
  int _devicesTotal = 0;
  int _devicesTotalPages = 1;
  bool _devicesLoading = true;
  bool _devicesPaging = false;
  String? _devicesError;

  // Templates + image + business selection.
  List<Map<String, dynamic>> _templates = const [];
  bool _templatesLoading = true;
  int? _templateId;

  /// Snapshot of the compose form as it was when the selected
  /// template was applied (or last saved). Comparing the current
  /// form against it drives the unsaved-changes indicator and lets
  /// Cancel edit restore the original template values.
  String? _templateSnapshot;
  String? _imageData;
  Uint8List? _imageBytes;
  String? _imageUrl;
  List<Map<String, dynamic>> _businesses = const [];
  bool _businessesLoading = true;
  final Set<int> _selectedBusinessIds = <int>{};

  static const List<(String, String)> _audiences = <(String, String)>[
    ('all', 'All devices'),
    ('owners', 'Owners'),
    ('team', 'Team members'),
    ('business', 'One business'),
    ('businesses', 'Selected businesses'),
    ('logged_out', 'Logged-out devices'),
  ];

  static const List<(String, String)> _pages = <(String, String)>[
    ('', 'No page (open app)'),
    ('dashboard', 'Dashboard'),
    ('appointments', 'Appointments'),
    ('todos', 'Daily To-Do'),
    ('templates', 'Templates'),
    ('team', 'Team'),
    ('billing', 'Billing'),
    ('verification', 'Verification'),
    ('profile', 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _businessSearch.dispose();
    _manualBusinessIds.dispose();
    super.dispose();
  }

  String get _audienceLabel {
    for (final (value, label) in _audiences) {
      if (value == _audience) return label;
    }
    return _audience;
  }

  String _pageLabel(String page) {
    for (final (value, label) in _pages) {
      if (value == page) return label;
    }
    return page;
  }

  bool get _needsBusiness =>
      _audience == 'business' || _audience == 'businesses';

  /// Lists may come back bare or wrapped under one of these keys.
  List<Map<String, dynamic>> _parseList(dynamic data, List<String> keys) {
    if (data is List) return asMapList(data);
    final map = asMap(data);
    for (final key in keys) {
      if (map[key] is List) return asMapList(map[key]);
    }
    return const [];
  }

  int _totalOf(dynamic data, int fallback) =>
      _count(asMap(data), const ['total']) ?? fallback;

  int _totalPagesOf(dynamic data, int total) {
    final pages = _count(asMap(data), const ['totalPages']);
    if (pages != null && pages > 0) return pages;
    return total <= 0 ? 1 : ((total + _pageSize - 1) ~/ _pageSize);
  }

  int? _idOf(Map<String, dynamic> item) =>
      (item['id'] as num?)?.toInt() ?? int.tryParse('${item['id'] ?? ''}');

  Future<void> _load() async {
    await Future.wait([
      _loadHistory(),
      _loadDevices(),
      _loadTemplates(),
      _loadBusinesses(),
    ]);
  }

  Future<void> _loadHistory({int? page}) async {
    final target = page ?? _historyPage;
    try {
      final data = await ApiClient.instance.get(
        Endpoints.adminNotifications,
        query: <String, dynamic>{'page': target, 'limit': _pageSize},
      );
      if (!mounted) return;
      final items = _parseList(data, const [
        'items',
        'campaigns',
        'notifications',
        'history',
        'data',
      ]);
      final total = _totalOf(data, items.length);
      setState(() {
        _history = items;
        _historyPage = target;
        _historyTotal = total;
        _historyTotalPages = _totalPagesOf(data, total);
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

  Future<void> _loadDevices({int? page}) async {
    final target = page ?? _devicesPage;
    try {
      final data = await ApiClient.instance.get(
        Endpoints.adminNotificationDevices,
        query: <String, dynamic>{'page': target, 'limit': _pageSize},
      );
      if (!mounted) return;
      final items = _parseList(data, const [
        'devices',
        'items',
        'results',
        'data',
      ]);
      final total = _totalOf(data, items.length);
      setState(() {
        _devices = items;
        _devicesPage = target;
        _devicesTotal = total;
        _devicesTotalPages = _totalPagesOf(data, total);
        _devicesLoading = false;
        _devicesError = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _devicesLoading = false;
          _devicesError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _devicesLoading = false;
          _devicesError = 'Something went wrong. Please try again.';
        });
      }
    }
  }

  Future<void> _loadTemplates() async {
    try {
      final data =
          await ApiClient.instance.get(Endpoints.adminNotificationTemplates);
      if (!mounted) return;
      setState(() {
        _templates = _parseList(data, const [
          'templates',
          'items',
          'data',
        ]);
        _templatesLoading = false;
        if (_templateId != null &&
            !_templates.any((t) => _idOf(t) == _templateId)) {
          _templateId = null;
          _templateSnapshot = null;
        }
      });
    } catch (_) {
      // Templates are optional for sending; keep compose usable.
      if (mounted) setState(() => _templatesLoading = false);
    }
  }

  /// Business list for the one/selected-business audiences. Primary
  /// source is the admin export-options list; fallback derives the
  /// businesses from owner accounts.
  Future<void> _loadBusinesses() async {
    var businesses = <Map<String, dynamic>>[];
    try {
      final data =
          await ApiClient.instance.get(Endpoints.adminTodoExportOptions);
      businesses = _parseList(data, const ['businesses', 'items', 'data']);
    } catch (_) {}
    if (businesses.isEmpty) {
      try {
        final data = await ApiClient.instance.get(
          Endpoints.adminUsers,
          query: <String, dynamic>{'limit': 100, 'role': 'OWNER'},
        );
        final seen = <int>{};
        for (final user in _parseList(data, const ['items', 'users', 'data'])) {
          for (final business in asMapList(user['ownedBusinesses'])) {
            final id = _idOf(business);
            if (id != null && seen.add(id)) businesses.add(business);
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    businesses.sort(
      (a, b) => _businessName(a).toLowerCase().compareTo(
            _businessName(b).toLowerCase(),
          ),
    );
    setState(() {
      _businesses = businesses;
      _businessesLoading = false;
    });
  }

  String _businessName(Map<String, dynamic> business) =>
      (business['name'] ?? business['businessName'])?.toString() ??
      'Business #${_idOf(business) ?? ''}';

  Future<void> _historyToPage(int page) async {
    if (_historyPaging || page < 1 || page > _historyTotalPages) return;
    setState(() => _historyPaging = true);
    await _loadHistory(page: page);
    if (mounted) setState(() => _historyPaging = false);
  }

  Future<void> _devicesToPage(int page) async {
    if (_devicesPaging || page < 1 || page > _devicesTotalPages) return;
    setState(() => _devicesPaging = true);
    await _loadDevices(page: page);
    if (mounted) setState(() => _devicesPaging = false);
  }

  // ── Templates ──────────────────────────────────────────────────

  Map<String, dynamic>? get _selectedTemplate {
    for (final template in _templates) {
      if (_idOf(template) == _templateId) return template;
    }
    return null;
  }

  String _templateName(Map<String, dynamic> template) =>
      (template['name'] ?? template['title'])?.toString() ??
      'Template #${_idOf(template) ?? ''}';

  /// Fingerprint of everything a template save would persist, used
  /// for the unsaved-changes comparison.
  String _composeSnapshot() {
    return jsonEncode(<String, dynamic>{
      'title': _title.text,
      'body': _body.text,
      'audience': _audience,
      'page': _page,
      'imageData': _imageData,
      'imageUrl': _imageUrl,
      'businessIds': _selectedIds(),
      'manualBusinessIds': _manualBusinessIds.text.trim(),
    });
  }

  bool get _editingTemplate => _templateId != null;

  bool get _templateDirty =>
      _editingTemplate &&
      _templateSnapshot != null &&
      _composeSnapshot() != _templateSnapshot;

  void _applyTemplate(int? id) {
    if (id == null) {
      // Detach from the template; the compose form stays as it is.
      setState(() {
        _templateId = null;
        _templateSnapshot = null;
      });
      return;
    }
    setState(() => _templateId = id);
    final template = _selectedTemplate;
    if (template == null) {
      setState(() {
        _templateId = null;
        _templateSnapshot = null;
      });
      return;
    }
    setState(() {
      _title.text = template['title']?.toString() ?? '';
      _body.text =
          (template['body'] ?? template['message'])?.toString() ?? '';
      final page = template['page']?.toString() ?? '';
      _page = _pages.any((p) => p.$1 == page) ? page : '';
      final audience = template['audience']?.toString() ?? '';
      if (_audiences.any((a) => a.$1 == audience)) _audience = audience;
      _selectedBusinessIds
        ..clear()
        ..addAll(
          (template['businessIds'] as List? ?? const [])
              .map((e) => int.tryParse(e.toString()))
              .whereType<int>(),
        );
      final single = int.tryParse('${template['businessId'] ?? ''}');
      if (single != null) _selectedBusinessIds.add(single);
      _setImageFromValues(
        template['imageData']?.toString(),
        template['imageUrl']?.toString(),
      );
      _templateSnapshot = _composeSnapshot();
    });
  }

  /// Cancel edit: discard unsaved changes by restoring the snapshot
  /// taken when the template was applied, then leave editing mode.
  /// The restored values stay in the compose form, so the
  /// notification can still be sent or saved as a new template.
  void _cancelTemplateEdit() {
    final snapshot = _templateSnapshot;
    setState(() {
      if (snapshot != null) {
        try {
          final saved = asMap(jsonDecode(snapshot));
          _title.text = saved['title']?.toString() ?? '';
          _body.text = saved['body']?.toString() ?? '';
          final audience = saved['audience']?.toString() ?? 'all';
          _audience =
              _audiences.any((a) => a.$1 == audience) ? audience : 'all';
          final page = saved['page']?.toString() ?? '';
          _page = _pages.any((p) => p.$1 == page) ? page : '';
          _selectedBusinessIds
            ..clear()
            ..addAll(
              (saved['businessIds'] as List? ?? const [])
                  .map((e) => int.tryParse(e.toString()))
                  .whereType<int>(),
            );
          _manualBusinessIds.text =
              saved['manualBusinessIds']?.toString() ?? '';
          _setImageFromValues(
            saved['imageData']?.toString(),
            saved['imageUrl']?.toString(),
          );
        } catch (_) {
          // A snapshot this screen wrote should always decode; if it
          // does not, leaving the form untouched is the safe fallback.
        }
      }
      _templateId = null;
      _templateSnapshot = null;
    });
  }

  /// Image state from a template/history item: data URI wins (it is
  /// what gets sent), otherwise a remote URL is previewed only.
  void _setImageFromValues(String? imageData, String? imageUrl) {
    _imageData = null;
    _imageBytes = null;
    _imageUrl = null;
    if (imageData != null && imageData.isNotEmpty) {
      _imageData = imageData;
      _imageBytes = _decodeDataUri(imageData);
    } else if (imageUrl != null && imageUrl.isNotEmpty) {
      _imageUrl = imageUrl;
    }
  }

  Uint8List? _decodeDataUri(String value) {
    try {
      final comma = value.indexOf(',');
      return base64Decode(comma >= 0 ? value.substring(comma + 1) : value);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _templatePayload(String name) {
    return <String, dynamic>{
      'name': name,
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'audience': _audience,
      if (_page.isNotEmpty) 'page': _page,
      if (_imageData != null) 'imageData': _imageData,
      if (_audience == 'business' && _selectedIds().isNotEmpty)
        'businessId': _selectedIds().first,
      if (_audience == 'businesses') 'businessIds': _selectedIds(),
    };
  }

  Future<String?> _askTemplateName(String initial) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Template name'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'For example, Festival offer',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text(
              'Save',
              style: TextStyle(
                color: AppColors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    return (name == null || name.isEmpty) ? null : name;
  }

  Future<void> _saveTemplate({required bool update}) async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showSnack(context, 'Enter a title and a message first.');
      return;
    }
    final existing = update ? _selectedTemplate : null;
    if (update && existing == null) return;
    final name = await _askTemplateName(
      existing != null ? _templateName(existing) : _title.text.trim(),
    );
    if (name == null || !mounted) return;
    setState(() => _savingTemplate = true);
    try {
      dynamic data;
      if (update) {
        final path = Endpoints.adminNotificationTemplate(_templateId);
        try {
          data = await ApiClient.instance.put(path, _templatePayload(name));
        } on ApiException catch (e) {
          if (e.statusCode != 404 && e.statusCode != 405) rethrow;
          data = await ApiClient.instance.patch(path, _templatePayload(name));
        }
      } else {
        data = await ApiClient.instance.post(
          Endpoints.adminNotificationTemplates,
          _templatePayload(name),
        );
      }
      if (!mounted) return;
      final saved = asMap(data);
      final savedId = _idOf(saved) ??
          _idOf(asMap(saved['template'])) ??
          _idOf(asMap(saved['data']));
      await _loadTemplates();
      if (!mounted) return;
      setState(() {
        // Updating keeps editing the same template; creating starts
        // editing the new one. Without an id from the backend there
        // is nothing to keep editing, so detach instead of pointing
        // at a different template.
        _templateId = savedId ?? (update ? _templateId : null);
        _templateSnapshot =
            _templateId == null ? null : _composeSnapshot();
      });
      showSnack(
        context,
        update
            ? 'Template "$name" updated.'
            : 'Template "$name" saved.',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not save the template.');
    } finally {
      if (mounted) setState(() => _savingTemplate = false);
    }
  }

  Future<void> _deleteTemplate() async {
    final template = _selectedTemplate;
    if (template == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete template?'),
        content: Text('"${_templateName(template)}" will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _savingTemplate = true);
    try {
      await ApiClient.instance
          .delete(Endpoints.adminNotificationTemplate(_templateId));
      if (!mounted) return;
      setState(() {
        _templateId = null;
        _templateSnapshot = null;
      });
      await _loadTemplates();
      if (mounted) showSnack(context, 'Template deleted.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not delete the template.');
    } finally {
      if (mounted) setState(() => _savingTemplate = false);
    }
  }

  // ── Image ──────────────────────────────────────────────────────

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxImageBytes) {
        showSnack(
          context,
          'Image is larger than 500 KB. Choose a smaller image.',
        );
        return;
      }
      final name = picked.name.toLowerCase();
      final mime = picked.mimeType?.toLowerCase();
      final type = (mime == 'image/png' || name.endsWith('.png'))
          ? 'image/png'
          : (mime == 'image/webp' || name.endsWith('.webp'))
              ? 'image/webp'
              : 'image/jpeg';
      setState(() {
        _imageBytes = bytes;
        _imageData = 'data:$type;base64,${base64Encode(bytes)}';
        _imageUrl = null;
      });
    } catch (_) {
      if (mounted) showSnack(context, 'Could not pick that image.');
    }
  }

  void _removeImage() {
    setState(() {
      _imageData = null;
      _imageBytes = null;
      _imageUrl = null;
    });
  }

  String _absoluteImageUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '${Endpoints.baseUrl}/${url.replaceAll(RegExp(r'^/+'), '')}';
  }

  Widget _imagePreview() {
    final Widget image;
    if (_imageBytes != null) {
      image = Image.memory(
        _imageBytes!,
        height: 170,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox(height: 170),
      );
    } else if (_imageUrl != null) {
      image = Image.network(
        _absoluteImageUrl(_imageUrl!),
        height: 170,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox(height: 170),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.green, width: 1.4),
              borderRadius: BorderRadius.circular(18),
            ),
            child: image,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                _imageBytes != null
                    ? 'Image attached (${(_imageBytes!.length / 1024).round()} KB)'
                    : 'Image from template',
                style: const TextStyle(color: AppColors.grey, fontSize: 12),
              ),
            ),
            TextButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Change'),
            ),
            TextButton.icon(
              onPressed: _removeImage,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Remove'),
            ),
          ],
        ),
      ],
    );
  }

  // ── Business selection ─────────────────────────────────────────

  List<int> _selectedIds() {
    if (_selectedBusinessIds.isNotEmpty) {
      return _selectedBusinessIds.toList()..sort();
    }
    return _manualBusinessIds.text
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .where((id) => id > 0)
        .toList();
  }

  Widget _businessSelector() {
    if (_businessesLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Loading businesses...',
          style: TextStyle(color: AppColors.grey),
        ),
      );
    }
    if (_businesses.isEmpty) {
      return TextField(
        controller: _manualBusinessIds,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: _audience == 'business'
              ? 'Business ID'
              : 'Business IDs (comma separated)',
          hintText: _audience == 'business' ? 'Enter the business ID' : '1, 2, 3',
        ),
      );
    }
    final query = _businessSearch.text.trim().toLowerCase();
    final filtered = _businesses.where((business) {
      if (query.isEmpty) return true;
      return _businessName(business).toLowerCase().contains(query) ||
          '${_idOf(business) ?? ''}'.contains(query);
    }).toList();
    final shown = filtered.take(50).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _businessSearch,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Search businesses',
            hintText: 'Search by name or ID',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                _audience == 'business'
                    ? 'Select one business'
                    : '${_selectedBusinessIds.length} selected',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (_selectedBusinessIds.isNotEmpty)
              TextButton(
                onPressed: () =>
                    setState(() => _selectedBusinessIds.clear()),
                child: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: SingleChildScrollView(
            child: Column(
              children: [
                if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No businesses match that search.',
                      style: TextStyle(color: AppColors.grey),
                    ),
                  ),
                for (final business in shown)
                  if (_idOf(business) != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _selectedBusinessIds
                                  .contains(_idOf(business))
                              ? AppColors.green
                              : AppColors.line,
                          width: _selectedBusinessIds
                                  .contains(_idOf(business))
                              ? 1.4
                              : 1,
                        ),
                      ),
                      child: CheckboxListTile(
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.black,
                        checkColor: AppColors.yellow,
                        value:
                            _selectedBusinessIds.contains(_idOf(business)),
                        title: Text(
                          _businessName(business),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          <String>[
                            '#${_idOf(business)}',
                            if (business['category'] != null)
                              business['category'].toString(),
                            if (business['ownerName'] != null)
                              business['ownerName'].toString(),
                          ].join(' · '),
                          style: const TextStyle(fontSize: 12),
                        ),
                        onChanged: (checked) {
                          final id = _idOf(business)!;
                          setState(() {
                            if (_audience == 'business') {
                              _selectedBusinessIds.clear();
                              if (checked == true) {
                                _selectedBusinessIds.add(id);
                              }
                            } else if (checked == true) {
                              _selectedBusinessIds.add(id);
                            } else {
                              _selectedBusinessIds.remove(id);
                            }
                          });
                        },
                      ),
                    ),
              ],
            ),
          ),
        ),
        if (filtered.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Showing first ${shown.length} of ${filtered.length}. '
              'Search to narrow the list.',
              style: const TextStyle(color: AppColors.grey, fontSize: 12),
            ),
          ),
      ],
    );
  }

  // ── Scheduling ─────────────────────────────────────────────────

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  /// Current Asia/Kolkata wall-clock time as a naive date-time.
  DateTime get _istNowWall {
    final now = DateTime.now().toUtc().add(_istOffset);
    return DateTime(now.year, now.month, now.day, now.hour, now.minute);
  }

  DateTime get _defaultSchedule =>
      _istNowWall.add(const Duration(hours: 1));

  /// The picked Asia/Kolkata wall time as a UTC instant, which is
  /// what the backend receives in scheduledAt.
  DateTime? get _scheduledAtUtc {
    final picked = _scheduledAt;
    if (picked == null) return null;
    return DateTime.utc(
      picked.year,
      picked.month,
      picked.day,
      picked.hour,
      picked.minute,
    ).subtract(_istOffset);
  }

  bool get _scheduleInFuture {
    final utc = _scheduledAtUtc;
    return utc != null && utc.isAfter(DateTime.now().toUtc());
  }

  String _formatIstWall(DateTime wall) =>
      DateFormat('d MMM yyyy, h:mm a').format(wall);

  /// Backend scheduledAt (ISO instant) shown in Asia/Kolkata time.
  String _scheduledLabelFor(Map<String, dynamic> item) {
    final parsed = DateTime.tryParse(item['scheduledAt']?.toString() ?? '');
    if (parsed == null) return '';
    final ist = parsed.toUtc().add(_istOffset);
    return _formatIstWall(
      DateTime(ist.year, ist.month, ist.day, ist.hour, ist.minute),
    );
  }

  void _setScheduleMode(bool schedule) {
    setState(() {
      _scheduleMode = schedule;
      if (schedule && !_scheduleInFuture) {
        _scheduledAt = _defaultSchedule;
      }
    });
  }

  Future<void> _pickScheduleDate() async {
    final today = _istNowWall;
    final first = DateTime(today.year, today.month, today.day);
    var initial = _scheduledAt ?? _defaultSchedule;
    if (initial.isBefore(first)) initial = first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: first.add(const Duration(days: 366)),
    );
    if (picked == null || !mounted) return;
    final base = _scheduledAt ?? _defaultSchedule;
    setState(() {
      _scheduledAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        base.hour,
        base.minute,
      );
    });
  }

  Future<void> _pickScheduleTime() async {
    final base = _scheduledAt ?? _defaultSchedule;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scheduledAt = DateTime(
        base.year,
        base.month,
        base.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Widget _timingOption({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.green : AppColors.line,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppColors.green : AppColors.grey,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.black : AppColors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whenSelector() {
    final picked = _scheduledAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'When to send',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _timingOption(
              label: 'Send now',
              icon: Icons.send_rounded,
              selected: !_scheduleMode,
              onTap: () => _setScheduleMode(false),
            ),
            const SizedBox(width: 10),
            _timingOption(
              label: 'Schedule',
              icon: Icons.schedule_rounded,
              selected: _scheduleMode,
              onTap: () => _setScheduleMode(true),
            ),
          ],
        ),
        if (_scheduleMode) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickScheduleDate,
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: Text(
                    picked == null
                        ? 'Pick date'
                        : DateFormat('d MMM yyyy').format(picked),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.black,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickScheduleTime,
                  icon: const Icon(Icons.access_time_rounded, size: 18),
                  label: Text(
                    picked == null
                        ? 'Pick time'
                        : DateFormat('h:mm a').format(picked),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.black,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (picked != null && _scheduleInFuture)
            Text(
              'Scheduled for ${_formatIstWall(picked)} (Asia/Kolkata)',
              style: const TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            )
          else
            const Text(
              'Choose a future date and time (Asia/Kolkata).',
              style: TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
        ],
      ],
    );
  }

  // ── Send ───────────────────────────────────────────────────────

  bool _validate({required bool requireText, bool checkBusiness = true}) {
    if (requireText &&
        (_title.text.trim().isEmpty || _body.text.trim().isEmpty)) {
      showSnack(context, 'Enter a title and a message.');
      return false;
    }
    if (checkBusiness && _needsBusiness && _selectedIds().isEmpty) {
      showSnack(
        context,
        _audience == 'business'
            ? 'Select a business.'
            : 'Select at least one business.',
      );
      return false;
    }
    return true;
  }

  String _resultMessage(String fallback, dynamic data) {
    final map = asMap(data);
    final sent = _count(map, const ['sentCount', 'successCount', 'sent']);
    final failed =
        _count(map, const ['failedCount', 'failureCount', 'failed']);
    if (sent == null && failed == null) return fallback;
    return '$fallback Sent ${sent ?? 0}, failed ${failed ?? 0}.';
  }

  Map<String, dynamic> _composeExtras() {
    return <String, dynamic>{
      if (_imageData != null) 'imageData': _imageData,
      if (_page.isNotEmpty) 'page': _page,
      if (_templateId != null) 'templateId': _templateId,
    };
  }

  Future<void> _send() async {
    if (!_validate(requireText: true)) return;
    final scheduling = _scheduleMode;
    if (scheduling && !_scheduleInFuture) {
      showSnack(
        context,
        'Choose a future date and time (Asia/Kolkata).',
      );
      return;
    }
    final scheduledLabel = scheduling && _scheduledAt != null
        ? '${_formatIstWall(_scheduledAt!)} (Asia/Kolkata)'
        : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          scheduling ? 'Schedule notification?' : 'Send notification?',
        ),
        content: Text(
          scheduling
              ? '"${_title.text.trim()}" will be scheduled for '
                  '$scheduledLabel and sent to '
                  '${_audienceLabel.toLowerCase()}'
                  '${_needsBusiness ? ' (${_selectedIds().length} selected)' : ''}'
                  '${_page.isNotEmpty ? ' and open ${_pageLabel(_page)} on tap' : ''}.'
              : '"${_title.text.trim()}" will be sent to '
                  '${_audienceLabel.toLowerCase()}'
                  '${_needsBusiness ? ' (${_selectedIds().length} selected)' : ''}'
                  '${_page.isNotEmpty ? ' and open ${_pageLabel(_page)} on tap' : ''}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              scheduling ? 'Schedule' : 'Send',
              style: const TextStyle(
                color: AppColors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // Re-check after the dialog: a time that was future when the
    // button was tapped may have passed while confirming.
    if (scheduling && !_scheduleInFuture) {
      showSnack(
        context,
        'That time has passed. Choose a future date and time '
        '(Asia/Kolkata).',
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final ids = _selectedIds();
      final data = await ApiClient.instance.post(
        Endpoints.adminNotifications,
        <String, dynamic>{
          'title': _title.text.trim(),
          'body': _body.text.trim(),
          'audience': _audience,
          if (_audience == 'business' && ids.isNotEmpty)
            'businessId': ids.first,
          if (_audience == 'businesses') 'businessIds': ids,
          if (scheduling && _scheduledAtUtc != null)
            'scheduledAt': _scheduledAtUtc!.toIso8601String(),
          ..._composeExtras(),
        },
      );
      if (!mounted) return;
      showSnack(
        context,
        scheduling
            ? 'Notification scheduled for $scheduledLabel.'
            : _resultMessage('Notification sent.', data),
      );
      _title.clear();
      _body.clear();
      setState(() {
        _templateId = null;
        _templateSnapshot = null;
        _scheduleMode = false;
        _scheduledAt = null;
        _imageData = null;
        _imageBytes = null;
        _imageUrl = null;
      });
      _historyPage = 1;
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          scheduling
              ? 'Could not schedule the notification.'
              : 'Could not send the notification.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Test-send to this device only, with the same image/page as the
  /// compose form so the deep link can be checked. The device is
  /// registered (and linked to the signed-in admin) first.
  Future<void> _testSend() async {
    if (!_validate(requireText: false, checkBusiness: false)) return;
    setState(() => _testing = true);
    try {
      await PushService.instance.registerDevice(force: true);
      final deviceId = await PushService.instance.currentDeviceId();
      final title =
          _title.text.trim().isEmpty ? 'inaai test' : _title.text.trim();
      final body = _body.text.trim().isEmpty
          ? 'This is a test notification.'
          : _body.text.trim();
      final data = await ApiClient.instance.post(
        Endpoints.adminNotificationTest,
        <String, dynamic>{
          'title': title,
          'body': body,
          if (deviceId != null) 'deviceId': deviceId,
          ..._composeExtras(),
        },
      );
      if (!mounted) return;
      showSnack(
        context,
        _resultMessage('Test sent to this device.', data),
      );
      _historyPage = 1;
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Could not send the test notification.');
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  int? _count(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is num) return value.toInt();
      final parsed = int.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  // ── History + devices ──────────────────────────────────────────

  String _statusOf(Map<String, dynamic> item) =>
      item['status']?.toString().trim().toUpperCase() ?? '';

  bool _isScheduled(Map<String, dynamic> item) =>
      _statusOf(item) == 'SCHEDULED';

  bool _isCancelled(Map<String, dynamic> item) {
    final status = _statusOf(item);
    return status == 'CANCELLED' || status == 'CANCELED';
  }

  Future<void> _cancelScheduled(Map<String, dynamic> item) async {
    final id = _idOf(item);
    if (id == null || _cancellingIds.contains(id)) return;
    final scheduledLabel = _scheduledLabelFor(item);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel scheduled notification?'),
        content: Text(
          '"${item['title']?.toString() ?? 'Notification'}"'
          '${scheduledLabel.isNotEmpty ? ' scheduled for $scheduledLabel (Asia/Kolkata)' : ''}'
          ' will be cancelled and will not be sent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Cancel notification',
              style: TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancellingIds.add(id));
    try {
      await ApiClient.instance.post(
        Endpoints.adminNotificationCancel(id),
        <String, dynamic>{},
      );
      if (!mounted) return;
      showSnack(context, 'Scheduled notification cancelled.');
      // Refresh the page being viewed so the row updates in place.
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Could not cancel the notification.');
      }
    } finally {
      if (mounted) setState(() => _cancellingIds.remove(id));
    }
  }

  String _historyAudience(Map<String, dynamic> item) {
    final audience = item['audience']?.toString() ?? '';
    for (final (value, label) in _audiences) {
      if (value == audience) {
        if (audience == 'business' && item['businessId'] != null) {
          return '$label #${item['businessId']}';
        }
        if (audience == 'businesses' && item['businessIds'] is List) {
          final ids = item['businessIds'] as List;
          return '$label (${ids.length})';
        }
        return label;
      }
    }
    return audience.isEmpty ? 'All devices' : audience;
  }

  String _historyDate(Map<String, dynamic> item) {
    final date = DateTime.tryParse(
      (item['sentAt'] ?? item['createdAt'])?.toString() ?? '',
    );
    return date == null
        ? ''
        : DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());
  }

  /// Status pill: coloured border and text only, no dot.
  Widget _statusPill(Map<String, dynamic> item) {
    final sent =
        _count(item, const ['sentCount', 'successCount', 'sent']) ?? 0;
    final failed =
        _count(item, const ['failedCount', 'failureCount', 'failed']) ?? 0;
    var status = _statusOf(item);
    if (status.isEmpty) {
      status = failed > 0 && sent == 0
          ? 'FAILED'
          : failed > 0
              ? 'PARTIAL'
              : 'SENT';
    }
    final (label, color) = switch (status) {
      'SENT' || 'SUCCESS' || 'COMPLETED' => ('Sent', AppColors.green),
      'FAILED' || 'FAILURE' => ('Failed', AppColors.red),
      'PARTIAL' => ('Partial', AppColors.amber),
      'PENDING' || 'QUEUED' || 'SENDING' => ('Sending', AppColors.amber),
      'SCHEDULED' => ('Scheduled', AppColors.amber),
      'CANCELLED' || 'CANCELED' => ('Cancelled', AppColors.grey),
      _ => (status, AppColors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1.4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget? _historyThumb(Map<String, dynamic> item) {
    final imageData = item['imageData']?.toString();
    final imageUrl =
        (item['imageUrl'] ?? item['image'])?.toString();
    Widget? image;
    if (imageData != null && imageData.isNotEmpty) {
      final bytes = _decodeDataUri(imageData);
      if (bytes != null) {
        image = Image.memory(
          bytes,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        );
      }
    }
    if (image == null && imageUrl != null && imageUrl.isNotEmpty) {
      image = imageUrl.startsWith('data:')
          ? Image.memory(
              _decodeDataUri(imageUrl) ?? Uint8List(0),
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            )
          : Image.network(
              _absoluteImageUrl(imageUrl),
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            );
    }
    if (image == null) return null;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: image,
      ),
    );
  }

  Widget _historyCard(Map<String, dynamic> item) {
    final sent =
        _count(item, const ['sentCount', 'successCount', 'sent']) ?? 0;
    final failed =
        _count(item, const ['failedCount', 'failureCount', 'failed']) ?? 0;
    final total = _count(
      item,
      const ['totalCount', 'recipientCount', 'recipients', 'total'],
    );
    final body = (item['body'] ?? item['message'])?.toString() ?? '';
    final page = item['page']?.toString() ?? '';
    final thumb = _historyThumb(item);
    final scheduled = _isScheduled(item);
    final cancelled = _isCancelled(item);
    final scheduledLabel = _scheduledLabelFor(item);
    final itemId = _idOf(item);
    final cancelling = itemId != null && _cancellingIds.contains(itemId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (thumb != null) thumb,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item['title']?.toString() ?? 'Notification',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _statusPill(item),
                    ],
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    <String>[
                      _historyAudience(item),
                      if (page.isNotEmpty) 'Opens ${_pageLabel(page)}',
                      if ((scheduled || cancelled) &&
                          scheduledLabel.isNotEmpty)
                        'Scheduled for $scheduledLabel (Asia/Kolkata)',
                      if (!scheduled && !cancelled) ...[
                        'Sent $sent',
                        'Failed $failed',
                        if (total != null) 'Total $total',
                        _historyDate(item),
                      ],
                      if ((scheduled || cancelled) &&
                          scheduledLabel.isEmpty)
                        _historyDate(item),
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 12,
                    ),
                  ),
                  if (scheduled) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: itemId == null || cancelling
                            ? null
                            : () => _cancelScheduled(item),
                        icon: const Icon(
                          Icons.cancel_outlined,
                          size: 18,
                        ),
                        label: Text(cancelling ? 'Cancelling...' : 'Cancel'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.red,
                          side: const BorderSide(color: AppColors.red),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paginationBar({
    required int page,
    required int totalPages,
    required int total,
    required String label,
    required bool busy,
    required ValueChanged<int> onPage,
  }) {
    if (total == 0) return const SizedBox.shrink();
    final from = (page - 1) * _pageSize + 1;
    final to = page * _pageSize > total ? total : page * _pageSize;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Showing $from-$to of $total $label',
            style: const TextStyle(color: AppColors.grey, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton(
                onPressed: busy || page <= 1 ? null : () => onPage(page - 1),
                child: const Text('Previous'),
              ),
              Expanded(
                child: Text(
                  'Page $page of $totalPages',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              OutlinedButton(
                onPressed:
                    busy || page >= totalPages ? null : () => onPage(page + 1),
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _deviceCard(Map<String, dynamic> item) {
    final user = asMap(item['user']);
    final business = asMap(item['business']);
    final name = (item['deviceName'] ?? item['model'])?.toString() ?? 'Device';
    final linked = (user['name'] ?? user['email'])?.toString();
    final lastSeen = DateTime.tryParse(item['lastSeenAt']?.toString() ?? '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.smartphone_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  item['isActive'] == false ? 'Inactive' : 'Active',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: item['isActive'] == false
                        ? AppColors.grey
                        : AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              <String>[
                item['platform']?.toString() ?? '',
                if (item['osVersion'] != null) 'OS ${item['osVersion']}',
                if (item['appVersion'] != null) 'App ${item['appVersion']}',
                linked ?? 'Not signed in',
                if (business['name'] != null) business['name'].toString(),
                if (lastSeen != null)
                  'Last seen ${DateFormat('d MMM yyyy, h:mm a').format(lastSeen.toLocal())}',
              ].where((s) => s.isNotEmpty).join(' · '),
              style: const TextStyle(color: AppColors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────

  Widget _templatePicker() {
    final editingName = _selectedTemplate == null
        ? ''
        : _templateName(_selectedTemplate!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InaaiDropdown<int?>(
          label: 'Template',
          value: _templateId,
          options: <(int?, String)>[
            (null, _templatesLoading ? 'Loading templates...' : 'No template'),
            for (final template in _templates)
              if (_idOf(template) != null)
                (_idOf(template), _templateName(template)),
          ],
          icon: Icons.bookmark_outline_rounded,
          onChanged: _applyTemplate,
        ),
        if (_editingTemplate) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'Editing "$editingName"',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color:
                        _templateDirty ? AppColors.amber : AppColors.green,
                    width: 1.4,
                  ),
                ),
                child: Text(
                  _templateDirty ? 'Unsaved changes' : 'No unsaved changes',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        _templateDirty ? AppColors.amber : AppColors.green,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: _savingTemplate
                  ? null
                  : () => _saveTemplate(update: _editingTemplate),
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(
                _editingTemplate ? 'Save changes' : 'Save template',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.black,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
            if (_editingTemplate) ...[
              OutlinedButton.icon(
                onPressed: _savingTemplate ? null : _cancelTemplateEdit,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Cancel edit'),
              ),
              OutlinedButton.icon(
                onPressed: _savingTemplate
                    ? null
                    : () => _saveTemplate(update: false),
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: const Text('Save as new template'),
              ),
              OutlinedButton.icon(
                onPressed: _savingTemplate ? null : _deleteTemplate,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete template'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _sending || _testing;
    final hasImage = _imageBytes != null || _imageUrl != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.black,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
            children: [
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'New notification',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _templatePicker(),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _title,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'Notification title',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _body,
                      maxLines: 4,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Message',
                        hintText: 'Notification message',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (hasImage)
                      _imagePreview()
                    else
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text('Add image (max 500 KB)'),
                      ),
                    const SizedBox(height: 14),
                    InaaiDropdown<String>(
                      label: 'Open on tap',
                      value: _page,
                      options: _pages,
                      icon: Icons.open_in_new_rounded,
                      onChanged: (value) => setState(() => _page = value),
                    ),
                    const SizedBox(height: 14),
                    InaaiDropdown<String>(
                      label: 'Audience',
                      value: _audience,
                      options: _audiences,
                      icon: Icons.people_rounded,
                      onChanged: (value) =>
                          setState(() => _audience = value),
                    ),
                    if (_needsBusiness) ...[
                      const SizedBox(height: 14),
                      _businessSelector(),
                    ],
                    const SizedBox(height: 18),
                    _whenSelector(),
                    const SizedBox(height: 20),
                    PremiumButton(
                      label: _scheduleMode
                          ? 'Schedule notification'
                          : 'Send notification',
                      loading: _sending,
                      onPressed: busy ? null : _send,
                    ),
                    const SizedBox(height: 12),
                    PremiumButton(
                      label: 'Test on my device',
                      yellow: true,
                      loading: _testing,
                      onPressed: busy ? null : _testSend,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              const SectionHeader(title: 'History'),
              const SizedBox(height: 12),
              if (_loading)
                const Column(
                  children: [
                    ShimmerBox(height: 96),
                    SizedBox(height: 12),
                    ShimmerBox(height: 96),
                  ],
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load history',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              else if (_history.isEmpty)
                const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  message:
                      'Sent and scheduled notifications will appear here.',
                )
              else ...[
                for (final item in _history) _historyCard(item),
                _paginationBar(
                  page: _historyPage,
                  totalPages: _historyTotalPages,
                  total: _historyTotal,
                  label: 'notifications',
                  busy: _historyPaging,
                  onPage: _historyToPage,
                ),
              ],
              const SizedBox(height: 26),
              const SectionHeader(title: 'Registered devices'),
              const SizedBox(height: 12),
              if (_devicesLoading)
                const Column(
                  children: [
                    ShimmerBox(height: 96),
                    SizedBox(height: 12),
                    ShimmerBox(height: 96),
                  ],
                )
              else if (_devicesError != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load devices',
                  message: _devicesError!,
                  actionLabel: 'Try again',
                  onAction: _loadDevices,
                )
              else if (_devices.isEmpty)
                const EmptyState(
                  icon: Icons.smartphone_rounded,
                  title: 'No devices yet',
                  message: 'A device appears here as soon as the app is opened.',
                )
              else ...[
                for (final item in _devices) _deviceCard(item),
                _paginationBar(
                  page: _devicesPage,
                  totalPages: _devicesTotalPages,
                  total: _devicesTotal,
                  label: 'devices',
                  busy: _devicesPaging,
                  onPage: _devicesToPage,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
