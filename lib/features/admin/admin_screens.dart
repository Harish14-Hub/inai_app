import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../../core/file_export.dart';
import '../templates/pass_preview.dart';

/// Super Admin screens: Users, Plans (CRUD), Templates, Payments,
/// To-Do Insights + export. Dashboard lives in admin_home.dart.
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
                                activeThumbColor: AppColors.black,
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
                      activeThumbColor: AppColors.black,
                      activeTrackColor: AppColors.yellow,
                      onChanged: (v) => setState(() => _features[field] = v),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Popular plan',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    value: _isPopular,
                    activeThumbColor: AppColors.black,
                    activeTrackColor: AppColors.yellow,
                    onChanged: (v) => setState(() => _isPopular = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active on pricing',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    value: _isActive,
                    activeThumbColor: AppColors.black,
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
                              activeThumbColor: AppColors.black,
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
