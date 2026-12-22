import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../billing/billing_screen.dart';
import 'business_card_editor.dart';
import 'pass_preview.dart';

/// Templates gallery + My passes.
/// - Gallery: platform templates in the owner's plan.
/// - My passes: owner's own designs + business-card pass (if created).
/// Selected pass = green border + "Selected" (no dot). Others get
/// "Use this pass". Selection goes through PATCH /api/templates/my/select
/// {type: 'template'|'own'|'business-card', templateId}.
/// Create popup offers exactly 2 options: Create own design /
/// Use my business card.

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _templates = const [];
  Map<String, dynamic> _design = const {};
  Map<String, dynamic> _card = const {};
  String? _selectingKey;
  String _tab = 'gallery'; // gallery | mine

  bool get _canBrand =>
      asMap(_design['plan'])['hasCustomBranding'] == true ||
      (Session.user?.features.customBranding ?? false);
  bool get _canCard => _card['hasBusinessCard'] == true;
  bool get _cardSelected => _card['enabled'] == true;
  bool get _hasCard => _card['imageUrl']?.toString().trim().isNotEmpty == true;

  List<Map<String, dynamic>> get _platform =>
      _templates.where((t) => t['isCustom'] != true).toList();
  List<Map<String, dynamic>> get _own =>
      _templates.where((t) => t['isCustom'] == true).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get(Endpoints.templatesAvailable),
        ApiClient.instance.get(Endpoints.templateDesign),
        ApiClient.instance.get(Endpoints.businessCard),
      ]);
      if (!mounted) return;
      setState(() {
        _templates = asMapList(results[0]);
        _design = asMap(results[1]);
        _card = asMap(results[2]);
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

  Future<void> _select({
    required String key,
    required String type,
    Object? templateId,
    required String label,
  }) async {
    setState(() => _selectingKey = key);
    try {
      await ApiClient.instance.patch(Endpoints.templateSelectMine, {
        'businessId': Session.user?.businessId,
        'type': type,
        if (templateId != null) 'templateId': templateId,
      });
      if (!mounted) return;
      showSnack(context, '$label is now your visitor pass.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _selectingKey = null);
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(PremiumPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  void _locked(String feature) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.lock_rounded, size: 34),
              const SizedBox(height: 12),
              Text(
                '$feature is not in your plan',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Upgrade your plan to unlock $feature.',
                style: const TextStyle(color: AppColors.grey),
              ),
              const SizedBox(height: 18),
              PremiumButton(
                label: 'View plans',
                yellow: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _open(const BillingScreen());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Create popup — exactly two options.
  void _showCreatePopup() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        Widget option({
          required IconData icon,
          required String title,
          required String subtitle,
          required bool locked,
          required VoidCallback onTap,
        }) {
          return PremiumCard(
            onTap: () {
              Navigator.of(sheetContext).pop();
              onTap();
            },
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppColors.yellow,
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
                Icon(
                  locked
                      ? Icons.lock_rounded
                      : Icons.chevron_right_rounded,
                  color: AppColors.grey,
                ),
              ],
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Create a pass',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Design your own, or use the business card you already have.',
                  style: TextStyle(color: AppColors.grey),
                ),
                const SizedBox(height: 18),
                option(
                  icon: Icons.design_services_rounded,
                  title: 'Create own design',
                  subtitle: 'Layout, colours and corner curve',
                  locked: !_canBrand,
                  onTap: () => _canBrand
                      ? _open(const CreatePassScreen())
                      : _locked('Custom Branding'),
                ),
                const SizedBox(height: 12),
                option(
                  icon: Icons.credit_card_rounded,
                  title: 'Use my business card',
                  subtitle: 'Upload your card, place the QR on it',
                  locked: !_canCard,
                  onTap: () => _open(const BusinessCardEditorScreen()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tabBar() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (final (value, label) in const <(String, String)>[
            ('gallery', 'Templates'),
            ('mine', 'My passes'),
          ])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color:
                        _tab == value ? AppColors.black : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color:
                          _tab == value ? AppColors.yellow : AppColors.grey,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _passCard({
    required String key,
    required Widget preview,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onUse,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        // Selected = green border, no dot.
        border: Border.all(
          color: selected ? AppColors.green : AppColors.line,
          width: selected ? 2.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          preview,
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(subtitle,
                        style: const TextStyle(
                            color: AppColors.grey, fontSize: 13)),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit',
                ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.red),
                  tooltip: 'Delete',
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (selected)
            Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.green),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: AppColors.green, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Selected',
                    style: TextStyle(
                      color: AppColors.green,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            )
          else
            PremiumButton(
              label: 'Use this pass',
              loading: _selectingKey == key,
              onPressed: onUse,
            ),
        ],
      ),
    );
  }

  Widget _templatePassCard(Map<String, dynamic> template) {
    final id = template['id'];
    final isOwn = template['isCustom'] == true;
    final selected = template['selected'] == true && !_cardSelected;
    final business = asMap(_design['business']);
    final branding = asMap(business['branding']);
    return _passCard(
      key: 'template-$id',
      preview: PassPreview(
        design: asMap(template['designConfig']),
        businessName: branding['displayName']?.toString() ??
            business['name']?.toString() ??
            Session.user?.businessName,
        tagline: branding['tagline']?.toString(),
        phone: branding['phone']?.toString(),
        address: branding['address']?.toString(),
        logoUrl: business['logoUrl']?.toString(),
      ),
      title: template['name']?.toString() ?? 'Template',
      subtitle: [
        if (isOwn) 'My design',
        if (template['category'] != null) template['category'].toString(),
      ].join(' · '),
      selected: selected,
      onUse: () => _select(
        key: 'template-$id',
        type: isOwn ? 'own' : 'template',
        templateId: id,
        label: template['name']?.toString() ?? 'Template',
      ),
      onEdit: isOwn
          ? () => _open(CreatePassScreen(existing: template))
          : () => _open(const CustomizePassScreen()),
      onDelete: isOwn ? () => _deleteOwn(template) : null,
    );
  }

  Future<void> _deleteOwn(Map<String, dynamic> template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this design?'),
        content: Text(
            '"${template['name']}" will be deleted. This cannot be undone.'),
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
      await ApiClient.instance.delete(Endpoints.templateOwn(template['id']));
      if (!mounted) return;
      showSnack(context, 'Design deleted.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Widget _businessCardPassCard() {
    final show = asMap(_card['showDetails']);
    return _passCard(
      key: 'business-card',
      preview: FlipPass(
        front: BusinessCardFront(
          imageUrl: _card['imageUrl']?.toString(),
          qrX: (_card['qrX'] as num?)?.toDouble() ?? 76,
          qrY: (_card['qrY'] as num?)?.toDouble() ?? 52,
          qrSize: (_card['qrSize'] as num?)?.toDouble() ?? 20,
          qrStyle: _card['qrStyle']?.toString() ?? 'classic',
          radius: (_card['radius'] as num?)?.toDouble() ?? 24,
        ),
        back: BusinessCardBack(
          businessName:
              _card['businessName']?.toString() ?? Session.user?.businessName,
          logoUrl: _card['logoUrl']?.toString(),
          showDetails: <String, bool>{
            for (final key in cardDetailLabels.keys) key: show[key] != false,
          },
          qrStyle: _card['qrStyle']?.toString() ?? 'classic',
          backColor: hexColor(_card['backColor'], AppColors.yellow),
          textColor: _card['textColor']?.toString() ?? 'auto',
          textSize: (_card['textSize'] as num?)?.toDouble() ?? 3.2,
          radius: (_card['radius'] as num?)?.toDouble() ?? 24,
          address: _card['businessAddress']?.toString(),
        ),
      ),
      title: 'My business card',
      subtitle: 'Business card pass',
      selected: _cardSelected,
      onUse: () => _select(
        key: 'business-card',
        type: 'business-card',
        label: 'Business card',
      ),
      onEdit: () => _open(const BusinessCardEditorScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gallery = _platform;
    final mine = _own;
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
                  Expanded(
                    child: Text('Templates',
                        style: Theme.of(context).textTheme.headlineMedium),
                  ),
                  IconButton(
                    onPressed: () => _open(const CustomizePassScreen()),
                    icon: const Icon(Icons.tune_rounded),
                    tooltip: 'Edit pass details',
                  ),
                ],
              ).animate().fadeIn(duration: 450.ms),
              const SizedBox(height: 6),
              const Text(
                'Your visitor pass design. The QR space stays fixed, footer is always Powered by inaai.',
                style: TextStyle(color: AppColors.grey),
              ),
              const SizedBox(height: 18),
              PremiumButton(
                label: 'Create a pass',
                yellow: true,
                onPressed: _showCreatePopup,
              ),
              const SizedBox(height: 10),
              PremiumButton(
                label: 'Edit pass details',
                onPressed: () => _open(const CustomizePassScreen()),
              ),
              const SizedBox(height: 20),
              _tabBar(),
              const SizedBox(height: 20),
              if (_loading)
                const Column(
                  children: [
                    ShimmerBox(height: 210),
                    SizedBox(height: 16),
                    ShimmerBox(height: 210),
                  ],
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not load templates',
                  message: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              else if (_tab == 'gallery') ...[
                if (gallery.isEmpty)
                  const EmptyState(
                    icon: Icons.style_outlined,
                    title: 'No templates yet',
                    message:
                        'Templates included in your plan will appear here.',
                  )
                else
                  ...[
                    for (final template in gallery)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _templatePassCard(template),
                      ),
                  ].staggered(),
              ] else ...[
                if (!_hasCard && mine.isEmpty)
                  EmptyState(
                    icon: Icons.credit_card_rounded,
                    title: 'No passes of your own yet',
                    message:
                        'Create your own design, or use your business card as the pass.',
                    actionLabel: 'Create a pass',
                    onAction: _showCreatePopup,
                  )
                else
                  ...[
                    if (_hasCard)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _businessCardPassCard(),
                      ),
                    for (final template in mine)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _templatePassCard(template),
                      ),
                  ].staggered(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Edit details / customize the selected template pass.
/// Footer is locked: "Powered by inaai" (shown, never editable).
class CustomizePassScreen extends StatefulWidget {
  const CustomizePassScreen({super.key});

  @override
  State<CustomizePassScreen> createState() => _CustomizePassScreenState();
}

class _CustomizePassScreenState extends State<CustomizePassScreen> {
  final TextEditingController _displayName = TextEditingController();
  final TextEditingController _tagline = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _canBrand = false;
  bool _showLogo = true;
  double _radius = 16;
  String? _logoUrl;
  Map<String, dynamic> _design = const {};
  Map<String, dynamic> _editable = const {};
  final Map<String, Color> _colors = <String, Color>{
    'headerBg': AppColors.black,
    'headerText': Colors.white,
    'bodyBg': Colors.white,
    'bodyText': AppColors.ink,
    'accent': AppColors.yellow,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_displayName, _tagline, _phone, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data =
          asMap(await ApiClient.instance.get(Endpoints.templateDesign));
      final business = asMap(data['business']);
      final branding = asMap(business['branding']);
      final template = asMap(data['template']);
      _design = asMap(template['designConfig']);
      _editable = asMap(_design['editable']);
      _canBrand = asMap(data['plan'])['hasCustomBranding'] == true;
      _logoUrl = business['logoUrl']?.toString();
      _showLogo = branding['showLogo'] != false;
      _radius = (branding['radius'] as num?)?.toDouble() ??
          (asMap(_design['style'])['radius'] as num?)?.toDouble() ??
          16;
      _displayName.text =
          branding['displayName']?.toString() ?? business['name']?.toString() ?? '';
      _tagline.text = branding['tagline']?.toString() ??
          asMap(_design['defaults'])['tagline']?.toString() ??
          '';
      _phone.text =
          branding['phone']?.toString() ?? business['phone']?.toString() ?? '';
      _address.text = branding['address']?.toString() ??
          business['address']?.toString() ??
          '';
      final saved = asMap(branding['colors']);
      final base = asMap(_design['colors']);
      for (final key in _colors.keys.toList()) {
        _colors[key] = hexColor(saved[key] ?? base[key], _colors[key]!);
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _allowed(String key) => _editable[key] != false;

  Map<String, dynamic> get _previewDesign => <String, dynamic>{
        ..._design,
        'colors': <String, dynamic>{
          for (final e in _colors.entries) e.key: toHex(e.value),
        },
      };

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ApiClient.instance.patch(Endpoints.templateDesign, {
        'businessId': Session.user?.businessId,
        'branding': {
          if (_allowed('businessName'))
            'displayName': _displayName.text.trim(),
          if (_allowed('tagline')) 'tagline': _tagline.text.trim(),
          if (_allowed('contact')) 'phone': _phone.text.trim(),
          if (_allowed('contact')) 'address': _address.text.trim(),
          'showLogo': _showLogo,
          'radius': _radius.round(),
          if (_canBrand && _allowed('colors'))
            'colors': {
              for (final e in _colors.entries) e.key: toHex(e.value),
            },
        },
      });
      if (!mounted) return;
      showSnack(context, 'Pass details saved.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          helperText: enabled ? null : 'Locked in this template',
        ),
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
        title: const Text('Edit pass details',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
          children: [
            if (_loading)
              const ShimmerBox(height: 220)
            else ...[
              FlipPass(
                front: PassPreview(
                  design: _previewDesign,
                  businessName: _displayName.text.trim().isEmpty
                      ? Session.user?.businessName
                      : _displayName.text.trim(),
                  tagline: _tagline.text,
                  phone: _phone.text,
                  address: _address.text,
                  logoUrl: _logoUrl,
                  showLogo: _showLogo,
                  radiusOverride: _radius,
                ),
                back: PassBackPreview(
                  design: _previewDesign,
                  businessName: _displayName.text.trim().isEmpty
                      ? Session.user?.businessName
                      : _displayName.text.trim(),
                  logoUrl: _showLogo ? _logoUrl : null,
                  phone: _phone.text,
                  address: _address.text,
                  radiusOverride: _radius,
                ),
              ).animate().fadeIn(duration: 450.ms),
              const SizedBox(height: 24),
              _field(_displayName, 'Display name',
                  enabled: _allowed('businessName')),
              _field(_tagline, 'Tagline', enabled: _allowed('tagline')),
              _field(_phone, 'Phone shown on pass',
                  keyboard: TextInputType.phone,
                  enabled: _allowed('contact')),
              _field(_address, 'Address shown on pass',
                  enabled: _allowed('contact')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show business logo',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                    'Logo is uploaded in Profile & Settings / business card editor'),
                value: _showLogo,
                activeThumbColor: AppColors.black,
                activeTrackColor: AppColors.yellow,
                onChanged: _allowed('logo')
                    ? (v) => setState(() => _showLogo = v)
                    : null,
              ),
              const SizedBox(height: 8),
              CurveSlider(
                value: _radius,
                onChanged: (v) => setState(() => _radius = v),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_rounded, size: 18, color: AppColors.grey),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Footer: Powered by inaai (fixed on every pass)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(title: 'Colours'),
              const SizedBox(height: 14),
              if (!_canBrand || !_allowed('colors'))
                PremiumCard(
                  black: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        !_allowed('colors')
                            ? 'Colour editing is locked in this template.'
                            : 'Custom colours need a plan with Custom Branding.',
                        style: const TextStyle(color: Colors.white),
                      ),
                      if (_allowed('colors')) ...[
                        const SizedBox(height: 14),
                        PremiumButton(
                          label: 'View plans',
                          yellow: true,
                          onPressed: () => Navigator.of(context).push(
                            PremiumPageRoute(
                                builder: (_) => const BillingScreen()),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else ...[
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
              ],
              const SizedBox(height: 20),
              PremiumButton(
                label: 'Save pass details',
                yellow: true,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Create-own designer (also edits an existing own design when
/// [existing] is passed). Layout + colours + corner curve; footer locked.
class CreatePassScreen extends StatefulWidget {
  const CreatePassScreen({super.key, this.existing});

  final Map<String, dynamic>? existing;

  @override
  State<CreatePassScreen> createState() => _CreatePassScreenState();
}

class _CreatePassScreenState extends State<CreatePassScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _tagline = TextEditingController(text: 'Welcome');
  String _layout = 'corner-qr';
  double _radius = 20;
  bool _showLogo = true;
  bool _showPassCode = true;
  bool _saving = false;
  final Map<String, Color> _colors = <String, Color>{
    'headerBg': AppColors.black,
    'headerText': Colors.white,
    'bodyBg': Colors.white,
    'bodyText': AppColors.ink,
    'accent': AppColors.yellow,
  };

  static const List<(String, String)> _layouts = <(String, String)>[
    ('corner-qr', 'Corner QR'),
    ('center-qr', 'Center QR'),
    ('side-qr', 'Side QR'),
  ];

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _name.text = existing['name']?.toString() ?? '';
      final design = asMap(existing['designConfig']);
      _layout = design['layout']?.toString() ?? 'corner-qr';
      final style = asMap(design['style']);
      _radius = (style['radius'] as num?)?.toDouble() ?? 20;
      _showLogo = style['showLogo'] != false;
      _showPassCode = style['showPassCode'] != false;
      _tagline.text =
          asMap(design['defaults'])['tagline']?.toString() ?? 'Welcome';
      final colors = asMap(design['colors']);
      for (final key in _colors.keys.toList()) {
        _colors[key] = hexColor(colors[key], _colors[key]!);
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _tagline.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _design => <String, dynamic>{
        'layout': _layout,
        'colors': <String, dynamic>{
          for (final e in _colors.entries) e.key: toHex(e.value),
        },
        'style': <String, dynamic>{
          'radius': _radius.round(),
          'showLogo': _showLogo,
          'showPassCode': _showPassCode,
        },
        'defaults': <String, dynamic>{
          'tagline':
              _tagline.text.trim().isEmpty ? 'Welcome' : _tagline.text.trim(),
          'footerText': 'Powered by inaai',
        },
      };

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Give your design a name.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await ApiClient.instance
            .patch(Endpoints.templateOwn(widget.existing!['id']), {
          'businessId': Session.user?.businessId,
          'name': _name.text.trim(),
          'designConfig': _design,
        });
      } else {
        await ApiClient.instance.post(Endpoints.templateCreateOwn, {
          'businessId': Session.user?.businessId,
          'name': _name.text.trim(),
          'designConfig': _design,
          'select': true,
        });
      }
      if (!mounted) return;
      showSnack(
        context,
        _isEdit
            ? 'Design saved.'
            : 'Your pass design is ready and selected.',
      );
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
          _isEdit ? 'Edit my design' : 'Create own design',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
          children: [
            FlipPass(
              front: PassPreview(
                design: _design,
                businessName: Session.user?.businessName,
                tagline: _tagline.text,
                showLogo: _showLogo,
                radiusOverride: _radius,
              ),
              back: PassBackPreview(
                design: _design,
                businessName: Session.user?.businessName,
                radiusOverride: _radius,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Design name'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _tagline,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Tagline'),
            ),
            const SizedBox(height: 22),
            const SectionHeader(title: 'Layout'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              children: [
                for (final (value, label) in _layouts)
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
            const SizedBox(height: 22),
            const SectionHeader(title: 'Colours'),
            const SizedBox(height: 14),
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
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show logo',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              value: _showLogo,
              activeThumbColor: AppColors.black,
              activeTrackColor: AppColors.yellow,
              onChanged: (v) => setState(() => _showLogo = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show pass code',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              value: _showPassCode,
              activeThumbColor: AppColors.black,
              activeTrackColor: AppColors.yellow,
              onChanged: (v) => setState(() => _showPassCode = v),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_rounded, size: 18, color: AppColors.grey),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Footer: Powered by inaai (fixed on every pass)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PremiumButton(
              label: _isEdit ? 'Save design' : 'Create and use this pass',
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
