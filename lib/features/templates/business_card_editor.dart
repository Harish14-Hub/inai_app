import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../billing/billing_screen.dart';
import 'pass_preview.dart';

/// Business-card pass (plan feature hasBusinessCard).
/// Front = owner's uploaded card image + QR only (drag to place).
/// Back = ticked details + business logo (compulsory) + QR + footer.
/// Backend: GET/PUT/DELETE /api/templates/my/business-card,
/// select via PATCH /api/templates/my/select {type:'business-card'}.

const Map<String, String> cardDetailLabels = <String, String>{
  'name': 'Visitor name',
  'purpose': 'Purpose',
  'date': 'Date',
  'time': 'Time',
  'status': 'Status',
  'address': 'Address',
};

const Map<String, String> _sampleDetails = <String, String>{
  'name': 'Visitor name',
  'purpose': 'Meeting',
  'date': '21 Dec 2026',
  'time': '10:30 AM',
  'status': 'Upcoming',
  'address': 'Business address',
};

class BusinessCardFront extends StatelessWidget {
  const BusinessCardFront({
    super.key,
    required this.imageUrl,
    required this.qrX,
    required this.qrY,
    required this.qrSize,
    this.qrStyle = 'classic',
    this.radius = 24,
    this.onQrMoved,
  });

  final String? imageUrl;
  final double qrX; // % of card width (top-left)
  final double qrY; // % of card height (top-left)
  final double qrSize; // % of card width
  final String qrStyle;
  final double radius; // 0..80 on a 1050px-wide card
  final void Function(double x, double y)? onQrMoved;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width * 600 / 1050;
        final qrSide = width * qrSize / 100;
        final corner = radius / 1050 * width;
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(corner),
            border: Border.all(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: (imageUrl?.trim().isNotEmpty ?? false)
                    ? PassImage(source: imageUrl)
                    : const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.credit_card_rounded,
                                size: 40, color: AppColors.grey),
                            SizedBox(height: 8),
                            Text(
                              'Upload your business card front',
                              style: TextStyle(
                                  color: AppColors.grey,
                                  fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '1050 × 600 recommended · PNG/JPG · max 2 MB',
                              style: TextStyle(
                                  color: AppColors.grey, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
              ),
              Positioned(
                left: (width * qrX / 100).clamp(0, width - qrSide),
                top: (height * qrY / 100).clamp(0, height - qrSide),
                child: GestureDetector(
                  onPanUpdate: onQrMoved == null
                      ? null
                      : (details) {
                          final nextX =
                              (qrX + details.delta.dx / width * 100)
                                  .clamp(0.0, 95.0);
                          final nextY =
                              (qrY + details.delta.dy / height * 100)
                                  .clamp(0.0, 95.0);
                          onQrMoved!(nextX, nextY);
                        },
                  child: Container(
                    decoration: onQrMoved == null
                        ? null
                        : BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(qrSide * 0.1),
                            border: Border.all(
                                color: AppColors.yellow, width: 2.5),
                          ),
                    child: StyledQrBox(
                      value: 'INA-SAMPLE',
                      style: qrStyle,
                      size: qrSide,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class BusinessCardBack extends StatelessWidget {
  const BusinessCardBack({
    super.key,
    required this.businessName,
    required this.logoUrl,
    required this.showDetails,
    this.qrStyle = 'classic',
    this.backColor = AppColors.yellow,
    this.textColor = 'auto',
    this.textSize = 3.2,
    this.radius = 24,
    this.address,
  });

  final String? businessName;
  final String? logoUrl;
  final Map<String, bool> showDetails;
  final String qrStyle;
  final Color backColor;
  final String textColor; // auto | black | white (backend values)
  final double textSize; // 2..5
  final double radius;
  final String? address;

  @override
  Widget build(BuildContext context) {
    final dark = textColor == 'black';
    final fg = dark ? Colors.white : AppColors.ink;
    final muted = dark ? Colors.white60 : AppColors.grey;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width * 600 / 1050;
        final base = (width * textSize / 100).clamp(9.0, 20.0);
        final corner = radius / 1050 * width;
        final visible = cardDetailLabels.keys
            .where((key) => showDetails[key] != false)
            .toList();
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: dark ? AppColors.black : Colors.white,
            borderRadius: BorderRadius.circular(corner),
            border: Border.all(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 5,
                child: ColoredBox(color: backColor),
              ),
              Positioned(
                top: -width * 0.16,
                right: -width * 0.16,
                child: Container(
                  width: width * 0.42,
                  height: width * 0.42,
                  decoration: BoxDecoration(
                    color: backColor.withValues(alpha: dark ? 0.12 : 0.18),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    width * 0.055, height * 0.07, width * 0.055, height * 0.06),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                businessName?.trim().isNotEmpty == true
                                    ? businessName!.trim()
                                    : 'Business name',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: base * 1.45,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    width: base * 1.6,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: backColor,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    'VISITOR PASS',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: base * 0.72,
                                      letterSpacing: 1.6,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Business's own logo only — never the inaai logo.
                        if (logoUrl?.trim().isNotEmpty == true)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: width * 0.2,
                              height: base * 2.4,
                              child: PassImage(
                                  source: logoUrl, fit: BoxFit.contain),
                            ),
                          )
                        else
                          Container(
                            width: base * 2.4,
                            height: base * 2.4,
                            decoration: BoxDecoration(
                              color: dark ? Colors.white : AppColors.black,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              (businessName?.trim().isNotEmpty == true
                                      ? businessName!.trim()[0]
                                      : 'V')
                                  .toUpperCase(),
                              style: TextStyle(
                                color: backColor,
                                fontSize: base * 1.1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Divider(color: dark ? Colors.white12 : AppColors.line),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              child: Wrap(
                                spacing: 18,
                                runSpacing: 7,
                                children: [
                                  for (final key in visible)
                                    SizedBox(
                                      width: key == 'name' ||
                                              key == 'purpose' ||
                                              key == 'address'
                                          ? width * 0.58
                                          : width * 0.26,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            cardDetailLabels[key]!
                                                .toUpperCase(),
                                            style: TextStyle(
                                              color: muted,
                                              fontSize: base * 0.68,
                                              letterSpacing: 1.2,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            key == 'address' &&
                                                    (address
                                                            ?.trim()
                                                            .isNotEmpty ??
                                                        false)
                                                ? address!.trim()
                                                : _sampleDetails[key]!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: fg,
                                              fontSize: key == 'name'
                                                  ? base * 1.5
                                                  : base * 1.02,
                                              fontWeight: FontWeight.w800,
                                              height: 1.15,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            children: [
                              StyledQrBox(
                                value: 'INA-SAMPLE',
                                style: qrStyle,
                                size: width * 0.17,
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: dark
                                      ? Colors.white12
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'INA-SAMPLE',
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: base * 0.72,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Powered by inaai',
                      style: TextStyle(
                        color: muted,
                        fontSize: base * 0.78,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class BusinessCardEditorScreen extends StatefulWidget {
  const BusinessCardEditorScreen({super.key});

  @override
  State<BusinessCardEditorScreen> createState() =>
      _BusinessCardEditorScreenState();
}

class _BusinessCardEditorScreenState extends State<BusinessCardEditorScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool _hasFeature = false;
  bool _enabled = false;
  String _planName = '';
  String? _businessName;
  String? _businessAddress;
  String? _imageUrl;
  String? _logoUrl;
  bool _imageChanged = false;
  bool _logoChanged = false;
  double _qrX = 76;
  double _qrY = 52;
  double _qrSize = 20;
  String _qrStyle = 'classic';
  Map<String, bool> _showDetails = <String, bool>{
    for (final key in cardDetailLabels.keys) key: true,
  };
  String _textColor = 'auto';
  double _textSize = 3.2;
  Color _backColor = AppColors.yellow;
  double _radius = 24;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = asMap(await ApiClient.instance.get(
        Endpoints.businessCard,
        query: <String, dynamic>{
          if (Session.user?.businessId != null)
            'businessId': Session.user!.businessId,
        },
      ));
      if (!mounted) return;
      final show = asMap(data['showDetails']);
      setState(() {
        _hasFeature = data['hasBusinessCard'] == true;
        _enabled = data['enabled'] == true;
        _planName = data['planName']?.toString() ?? '';
        _businessName =
            data['businessName']?.toString() ?? Session.user?.businessName;
        _businessAddress = data['businessAddress']?.toString();
        _imageUrl = data['imageUrl']?.toString();
        _logoUrl = data['logoUrl']?.toString();
        _qrX = (data['qrX'] as num?)?.toDouble() ?? 76;
        _qrY = (data['qrY'] as num?)?.toDouble() ?? 52;
        _qrSize = (data['qrSize'] as num?)?.toDouble() ?? 20;
        _qrStyle = data['qrStyle']?.toString() ?? 'classic';
        _showDetails = <String, bool>{
          for (final key in cardDetailLabels.keys) key: show[key] != false,
        };
        _textColor = data['textColor']?.toString() ?? 'auto';
        _textSize = (data['textSize'] as num?)?.toDouble() ?? 3.2;
        _backColor = hexColor(data['backColor'], AppColors.yellow);
        _radius = (data['radius'] as num?)?.toDouble() ?? 24;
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

  Future<String?> _pickAsDataUrl({
    required int maxBytes,
    required String tooBigMessage,
    required bool cardImage,
  }) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: cardImage ? 1600 : 800,
      imageQuality: cardImage ? 92 : 85,
    );
    if (picked == null) return null;
    final name = picked.name.toLowerCase();
    final mime = picked.mimeType?.toLowerCase();
    final isPng = mime == 'image/png' || name.endsWith('.png');
    final isJpeg = mime == 'image/jpeg' ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg');
    if (cardImage && !isPng && !isJpeg) {
      if (mounted) {
        showSnack(context, 'Card image must be a PNG or JPG file.');
      }
      return null;
    }
    final bytes = await picked.readAsBytes();
    if (bytes.length > maxBytes) {
      if (mounted) showSnack(context, tooBigMessage);
      return null;
    }
    final type = isPng ? 'image/png' : 'image/jpeg';
    return 'data:$type;base64,${base64Encode(bytes)}';
  }

  Future<void> _pickCard() async {
    final dataUrl = await _pickAsDataUrl(
      maxBytes: 2 * 1024 * 1024,
      tooBigMessage:
          'Card image is larger than 2 MB. Compress it and upload again.',
      cardImage: true,
    );
    if (dataUrl != null && mounted) {
      setState(() {
        _imageUrl = dataUrl;
        _imageChanged = true;
      });
    }
  }

  Future<void> _pickLogo() async {
    final dataUrl = await _pickAsDataUrl(
      maxBytes: 500 * 1024,
      tooBigMessage: 'Logo image is too large. Use an image under 500 KB.',
      cardImage: false,
    );
    if (dataUrl != null && mounted) {
      setState(() {
        _logoUrl = dataUrl;
        _logoChanged = true;
      });
    }
  }

  Future<void> _save({required bool useAsPass}) async {
    if (!_hasFeature) {
      showSnack(
        context,
        'Business Card Pass is not in your plan. Upgrade to unlock it.',
      );
      return;
    }
    if (_imageUrl?.trim().isNotEmpty != true) {
      showSnack(context, 'Upload your business card front first.');
      return;
    }
    if (_logoUrl?.trim().isNotEmpty != true) {
      showSnack(
        context,
        'Upload your business logo first — it is required and shows on the back of your card pass.',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiClient.instance.put(Endpoints.businessCard, <String, dynamic>{
        'businessId': Session.user?.businessId,
        if (_imageChanged) 'imageUrl': _imageUrl,
        if (_logoChanged) 'logoUrl': _logoUrl,
        'qrX': _qrX,
        'qrY': _qrY,
        'qrSize': _qrSize,
        'qrStyle': _qrStyle,
        'showDetails': _showDetails,
        'textColor': _textColor,
        'textSize': _textSize,
        'backColor': toHex(_backColor),
        'radius': _radius,
        'enabled': useAsPass ? true : _enabled,
      });
      if (useAsPass) {
        await ApiClient.instance.patch(Endpoints.templateSelectMine,
            <String, dynamic>{
              'businessId': Session.user?.businessId,
              'type': 'business-card',
            });
      }
      if (!mounted) return;
      showSnack(
        context,
        useAsPass
            ? 'Business card is now your visitor pass.'
            : 'Business card saved.',
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteCard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove business card?'),
        content: const Text(
            'Your uploaded card will be removed and the selected template pass will be used again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove',
                style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.delete(Endpoints.businessCard);
      if (!mounted) return;
      showSnack(context, 'Business card removed.');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(String title, String? caption) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            if (caption != null) ...[
              const SizedBox(height: 3),
              Text(caption,
                  style: const TextStyle(color: AppColors.grey, fontSize: 13)),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('Business card pass',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _loading
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Column(children: [
                  ShimmerBox(height: 210),
                  SizedBox(height: 14),
                  ShimmerBox(height: 140),
                ]),
              )
            : _error != null
                ? EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load business card',
                    message: _error!,
                    actionLabel: 'Try again',
                    onAction: () {
                      setState(() => _loading = true);
                      _load();
                    },
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
                    children: [
                      if (!_hasFeature) ...[
                        PremiumCard(
                          black: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.lock_rounded,
                                  color: AppColors.yellow, size: 30),
                              const SizedBox(height: 12),
                              const Text(
                                'Business Card Pass is locked',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Using your own business card as the pass needs a plan with Business Card Pass${_planName.isEmpty ? '' : ' — your $_planName plan does not include it'}.',
                                style: const TextStyle(color: Colors.white60),
                              ),
                              const SizedBox(height: 16),
                              PremiumButton(
                                label: 'View plans',
                                yellow: true,
                                onPressed: () => Navigator.of(context).push(
                                  PremiumPageRoute(
                                      builder: (_) => const BillingScreen()),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      FlipPass(
                        front: BusinessCardFront(
                          imageUrl: _imageUrl,
                          qrX: _qrX,
                          qrY: _qrY,
                          qrSize: _qrSize,
                          qrStyle: _qrStyle,
                          radius: _radius,
                          onQrMoved: _hasFeature
                              ? (x, y) => setState(() {
                                    _qrX = x;
                                    _qrY = y;
                                  })
                              : null,
                        ),
                        back: BusinessCardBack(
                          businessName: _businessName,
                          logoUrl: _logoUrl,
                          showDetails: _showDetails,
                          qrStyle: _qrStyle,
                          backColor: _backColor,
                          textColor: _textColor,
                          textSize: _textSize,
                          radius: _radius,
                          address: _businessAddress,
                        ),
                        hint: 'Tap card to flip · drag the QR on the front',
                      ),
                      _section('Front image',
                          'Landscape visiting card, about 1050 × 600 px, PNG/JPG, max 2 MB. The front shows only your card + QR.'),
                      PremiumButton(
                        label: _imageUrl == null
                            ? 'Upload card front'
                            : 'Change card front',
                        yellow: true,
                        onPressed: _hasFeature ? _pickCard : null,
                      ),
                      _section('QR on the front',
                          'Drag the QR on the preview to place it, then set its size and style.'),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('QR size',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          Text('${_qrSize.round()}%',
                              style: const TextStyle(color: AppColors.grey)),
                        ],
                      ),
                      Slider(
                        value: _qrSize.clamp(8, 45),
                        min: 8,
                        max: 45,
                        divisions: 37,
                        activeColor: AppColors.black,
                        inactiveColor: AppColors.line,
                        onChanged: _hasFeature
                            ? (v) => setState(() => _qrSize = v)
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final (value, label) in StyledQrBox.styles)
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: _hasFeature
                                      ? () => setState(() => _qrStyle = value)
                                      : null,
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 9),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: _qrStyle == value
                                            ? AppColors.black
                                            : AppColors.line,
                                        width: _qrStyle == value ? 2.2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        StyledQrBox(
                                            value: 'INA-SAMPLE',
                                            style: value,
                                            size: 42),
                                        const SizedBox(height: 6),
                                        Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: _qrStyle == value
                                                ? AppColors.black
                                                : AppColors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      _section('Back of the card',
                          'Only the details you tick show on the back. Your business logo is compulsory and shows on the back.'),
                      Row(
                        children: [
                          Container(
                            width: 76,
                            height: 58,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            alignment: Alignment.center,
                            child: _logoUrl?.trim().isNotEmpty == true
                                ? PassImage(
                                    source: _logoUrl, fit: BoxFit.contain)
                                : const Icon(Icons.image_outlined,
                                    color: AppColors.grey),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _logoUrl?.trim().isNotEmpty == true
                                      ? 'Business logo added'
                                      : 'Business logo required',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                                const Text(
                                  'PNG/JPG under 500 KB. Shown on the back only.',
                                  style: TextStyle(
                                      color: AppColors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _hasFeature ? _pickLogo : null,
                            child: Text(
                              _logoUrl == null ? 'Upload' : 'Change',
                              style: const TextStyle(
                                color: AppColors.black,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      PremiumCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 6),
                        child: Column(
                          children: [
                            for (final entry in cardDetailLabels.entries)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(entry.value,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                value: _showDetails[entry.key] != false,
                                activeThumbColor: AppColors.black,
                                activeTrackColor: AppColors.yellow,
                                onChanged: _hasFeature
                                    ? (v) => setState(
                                        () => _showDetails[entry.key] = v)
                                    : null,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      ColorRow(
                        label: 'Back colour',
                        value: _backColor,
                        enabled: _hasFeature,
                        onChanged: (c) => setState(() => _backColor = c),
                      ),
                      const Text('Back text',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        children: [
                          for (final (value, label) in const <(
                            String,
                            String
                          )>[
                            ('auto', 'Light back'),
                            ('black', 'Dark back'),
                            ('white', 'White back'),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: _textColor == value,
                              showCheckmark: false,
                              selectedColor: AppColors.yellow,
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.line),
                              labelStyle: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black),
                              onSelected: _hasFeature
                                  ? (_) =>
                                      setState(() => _textColor = value)
                                  : null,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Detail text size',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          Text(_textSize.toStringAsFixed(1),
                              style: const TextStyle(color: AppColors.grey)),
                        ],
                      ),
                      Slider(
                        value: _textSize.clamp(2, 5),
                        min: 2,
                        max: 5,
                        divisions: 30,
                        activeColor: AppColors.black,
                        inactiveColor: AppColors.line,
                        onChanged: _hasFeature
                            ? (v) => setState(() => _textSize = v)
                            : null,
                      ),
                      CurveSlider(
                        value: _radius,
                        max: 80,
                        onChanged: (v) => setState(() => _radius = v),
                      ),
                      const SizedBox(height: 18),
                      PremiumButton(
                        label: _enabled
                            ? 'Save card pass'
                            : 'Save and use this pass',
                        yellow: true,
                        loading: _saving,
                        onPressed: _hasFeature
                            ? () => _save(useAsPass: true)
                            : null,
                      ),
                      const SizedBox(height: 10),
                      PremiumButton(
                        label: 'Save only',
                        loading: _saving,
                        onPressed: _hasFeature
                            ? () => _save(useAsPass: false)
                            : null,
                      ),
                      if (_imageUrl != null && _hasFeature) ...[
                        const SizedBox(height: 14),
                        TextButton(
                          onPressed: _saving ? null : _deleteCard,
                          child: const Text(
                            'Remove business card',
                            style: TextStyle(
                              color: AppColors.red,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
      ),
    );
  }
}
