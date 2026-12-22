import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/app_theme.dart';

/// Shared pass-design helpers + previews for templates / business card.
/// Design shape matches backend design.utils.js:
/// { layout, colors:{headerBg,headerText,bodyBg,bodyText,accent},
///   style:{radius,showLogo,showPassCode}, editable:{...},
///   defaults:{tagline, footerText:'Powered by inaai'} }
/// The footer is always "Powered by inaai" — never editable anywhere.

Map<String, dynamic> asMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> asMapList(dynamic value) => value is List
    ? value.whereType<Map>().map(asMap).toList()
    : const <Map<String, dynamic>>[];

Color hexColor(dynamic value, Color fallback) {
  final s = value?.toString().replaceAll('#', '').trim() ?? '';
  if (s.length == 6) {
    final n = int.tryParse(s, radix: 16);
    if (n != null) return Color(0xFF000000 | n);
  }
  if (s.length == 3) {
    final expanded = s.split('').map((c) => '$c$c').join();
    final n = int.tryParse(expanded, radix: 16);
    if (n != null) return Color(0xFF000000 | n);
  }
  return fallback;
}

String toHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

const List<Color> passPalette = <Color>[
  Color(0xFF111827),
  Color(0xFF0A0A0A),
  Color(0xFFFFD60A),
  Color(0xFFFFFFFF),
  Color(0xFF14532D),
  Color(0xFF16A34A),
  Color(0xFF1E3A8A),
  Color(0xFF2563EB),
  Color(0xFF7C2D12),
  Color(0xFFF97316),
  Color(0xFF581C87),
  Color(0xFF831843),
  Color(0xFFDB2777),
  Color(0xFF134E4A),
  Color(0xFF0F766E),
  Color(0xFFF7F7F5),
  Color(0xFF737373),
  Color(0xFFDC2626),
];

/// Renders an uploaded image that may be a data URL (backend stores logo /
/// card images as data URLs) or an https URL.
class PassImage extends StatelessWidget {
  const PassImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  final String? source;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final value = source?.trim() ?? '';
    if (value.isEmpty) return const SizedBox.shrink();
    if (value.startsWith('data:image/')) {
      final comma = value.indexOf(',');
      if (comma > 0) {
        try {
          return Image.memory(
            base64Decode(value.substring(comma + 1)),
            fit: fit,
            alignment: alignment,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          );
        } catch (_) {
          return const SizedBox.shrink();
        }
      }
      return const SizedBox.shrink();
    }
    return Image.network(
      value,
      fit: fit,
      alignment: alignment,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}

/// QR in one of the 5 backend cardQrStyle values:
/// classic | rounded | dots | diamond | frame.
class StyledQrBox extends StatelessWidget {
  const StyledQrBox({
    super.key,
    required this.value,
    this.style = 'classic',
    this.size = 76,
  });

  final String value;
  final String style;
  final double size;

  static const List<(String, String)> styles = <(String, String)>[
    ('classic', 'Classic'),
    ('rounded', 'Rounded'),
    ('dots', 'Dots'),
    ('diamond', 'Diamond'),
    ('frame', 'Frame'),
  ];

  @override
  Widget build(BuildContext context) {
    final circleEyes = style == 'rounded' || style == 'dots';
    final circleModules = style == 'dots' || style == 'diamond';
    final radius = switch (style) {
      'rounded' => size * 0.22,
      'dots' => size * 0.16,
      'frame' => size * 0.08,
      _ => size * 0.04,
    };
    final qr = QrImageView(
      data: value.isEmpty ? 'INA-SAMPLE' : value,
      version: QrVersions.auto,
      size: size,
      padding: EdgeInsets.all(size * 0.06),
      backgroundColor: Colors.white,
      eyeStyle: QrEyeStyle(
        eyeShape: circleEyes ? QrEyeShape.circle : QrEyeShape.square,
        color: AppColors.black,
      ),
      dataModuleStyle: QrDataModuleStyle(
        dataModuleShape:
            circleModules ? QrDataModuleShape.circle : QrDataModuleShape.square,
        color: AppColors.black,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: style == 'frame' ? AppColors.black : AppColors.line,
          width: style == 'frame' ? math.max(2.5, size * 0.045) : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: style == 'diamond'
          ? Stack(
              children: [
                Positioned.fill(child: qr),
                // Diamond accents in the corners; QR itself stays upright
                // and scannable, exactly like the web StyledQr.
                for (final align in const <Alignment>[
                  Alignment.topLeft,
                  Alignment.topRight,
                  Alignment.bottomLeft,
                  Alignment.bottomRight,
                ])
                  Align(
                    alignment: align,
                    child: Transform.rotate(
                      angle: math.pi / 4,
                      child: Container(
                        width: size * 0.09,
                        height: size * 0.09,
                        margin: EdgeInsets.all(size * 0.035),
                        color: AppColors.yellow,
                      ),
                    ),
                  ),
              ],
            )
          : qr,
    );
  }
}

/// Template / own-design pass preview (front). Layouts: corner-qr,
/// center-qr, side-qr. Footer is locked to "Powered by inaai".
class PassPreview extends StatelessWidget {
  const PassPreview({
    super.key,
    required this.design,
    this.businessName,
    this.tagline,
    this.phone,
    this.address,
    this.logoUrl,
    this.showLogo = true,
    this.radiusOverride,
    this.visitorName = 'Visitor name',
    this.purpose = 'Purpose of visit',
  });

  final Map<String, dynamic> design;
  final String? businessName;
  final String? tagline;
  final String? phone;
  final String? address;
  final String? logoUrl;
  final bool showLogo;
  final double? radiusOverride;
  final String visitorName;
  final String purpose;

  @override
  Widget build(BuildContext context) {
    final colors = asMap(design['colors']);
    final headerBg = hexColor(colors['headerBg'], AppColors.black);
    final headerText = hexColor(colors['headerText'], Colors.white);
    final bodyBg = hexColor(colors['bodyBg'], Colors.white);
    final bodyText = hexColor(colors['bodyText'], AppColors.ink);
    final accent = hexColor(colors['accent'], AppColors.yellow);
    final layout = design['layout']?.toString() ?? 'corner-qr';
    final radius = radiusOverride ??
        (asMap(design['style'])['radius'] as num?)?.toDouble() ??
        16;
    final defaults = asMap(design['defaults']);
    final tag = (tagline?.trim().isNotEmpty == true
            ? tagline!.trim()
            : defaults['tagline']?.toString()) ??
        'Welcome';

    Widget logo(double box, Color fg) {
      if (showLogo && (logoUrl?.trim().isNotEmpty ?? false)) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(box * 0.28),
          child: SizedBox(
            width: box,
            height: box,
            child: PassImage(source: logoUrl),
          ),
        );
      }
      return Container(
        width: box,
        height: box,
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(box * 0.28),
        ),
        alignment: Alignment.center,
        child: Text(
          (businessName?.trim().isNotEmpty == true
                  ? businessName!.trim()[0]
                  : 'I')
              .toUpperCase(),
          style: TextStyle(
            color: accent.computeLuminance() > 0.5
                ? AppColors.black
                : Colors.white,
            fontSize: box * 0.44,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    Widget details({bool center = false}) {
      final align =
          center ? CrossAxisAlignment.center : CrossAxisAlignment.start;
      final textAlign = center ? TextAlign.center : TextAlign.start;
      return Column(
        crossAxisAlignment: align,
        children: [
          Text(
            tag.toUpperCase(),
            textAlign: textAlign,
            style: TextStyle(
              color: bodyText.withValues(alpha: 0.55),
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            visitorName,
            textAlign: textAlign,
            style: TextStyle(
              color: bodyText,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            purpose,
            textAlign: textAlign,
            style: TextStyle(color: bodyText.withValues(alpha: 0.72), fontSize: 13),
          ),
          if (phone?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 3),
            Text(
              phone!.trim(),
              textAlign: textAlign,
              style:
                  TextStyle(color: bodyText.withValues(alpha: 0.6), fontSize: 12),
            ),
          ],
          if (address?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 2),
            Text(
              address!.trim(),
              textAlign: textAlign,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  TextStyle(color: bodyText.withValues(alpha: 0.6), fontSize: 12),
            ),
          ],
        ],
      );
    }

    Widget footer(Color fg) => Row(
          children: [
            Container(
              width: 22,
              height: 3,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Powered by inaai',
              style: TextStyle(
                color: fg.withValues(alpha: 0.65),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );

    Widget header() => Container(
          color: headerBg,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Row(
            children: [
              logo(42, headerText),
              const SizedBox(width: 12),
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
                        color: headerText,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Visitor pass',
                      style: TextStyle(
                        color: headerText.withValues(alpha: 0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    final Widget body;
    if (layout == 'center-qr') {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              children: [
                details(center: true),
                const SizedBox(height: 14),
                const StyledQrBox(value: 'INA-SAMPLE', size: 104),
                const SizedBox(height: 12),
                footer(bodyText),
              ],
            ),
          ),
        ],
      );
    } else if (layout == 'side-qr') {
      body = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 104,
              color: headerBg,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  logo(44, headerText),
                  const SizedBox(height: 12),
                  Text(
                    businessName?.trim().isNotEmpty == true
                        ? businessName!.trim()
                        : 'Business name',
                    style: TextStyle(
                      color: headerText,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Visitor pass',
                    style: TextStyle(
                      color: headerText.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  footer(headerText),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details(),
                    const SizedBox(height: 14),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: StyledQrBox(value: 'INA-SAMPLE', size: 82),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      // corner-qr (default)
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: details()),
                    const SizedBox(width: 12),
                    const StyledQrBox(value: 'INA-SAMPLE', size: 84),
                  ],
                ),
                const SizedBox(height: 12),
                footer(bodyText),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bodyBg,
        borderRadius: BorderRadius.circular(radius + 6),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
  }
}

/// Back of a template pass: business logo + ticked details + QR + footer.
/// Business logo only — never the inaai logo as the business mark.
class PassBackPreview extends StatelessWidget {
  const PassBackPreview({
    super.key,
    required this.design,
    this.businessName,
    this.logoUrl,
    this.phone,
    this.address,
    this.radiusOverride,
  });

  final Map<String, dynamic> design;
  final String? businessName;
  final String? logoUrl;
  final String? phone;
  final String? address;
  final double? radiusOverride;

  @override
  Widget build(BuildContext context) {
    final colors = asMap(design['colors']);
    final bodyBg = hexColor(colors['bodyBg'], Colors.white);
    final bodyText = hexColor(colors['bodyText'], AppColors.ink);
    final accent = hexColor(colors['accent'], AppColors.yellow);
    final radius = radiusOverride ??
        (asMap(design['style'])['radius'] as num?)?.toDouble() ??
        16;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: bodyText.withValues(alpha: 0.5),
                  fontSize: 10,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: bodyText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: bodyBg,
        borderRadius: BorderRadius.circular(radius + 6),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  businessName?.trim().isNotEmpty == true
                      ? businessName!.trim()
                      : 'Business name',
                  style: TextStyle(
                    color: bodyText,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (logoUrl?.trim().isNotEmpty == true)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 52,
                    height: 40,
                    child: PassImage(source: logoUrl, fit: BoxFit.contain),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 3, color: accent),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    row('Visitor', 'Visitor name'),
                    row('Purpose', 'Purpose of visit'),
                    if (phone?.trim().isNotEmpty == true)
                      row('Phone', phone!.trim()),
                    if (address?.trim().isNotEmpty == true)
                      row('Address', address!.trim()),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const StyledQrBox(value: 'INA-SAMPLE', size: 84),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Powered by inaai',
            style: TextStyle(
              color: bodyText.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tap-to-flip front/back preview (rotateY, back mirrored correctly).
class FlipPass extends StatefulWidget {
  const FlipPass({
    super.key,
    required this.front,
    required this.back,
    this.hint = 'Tap card to flip',
  });

  final Widget front;
  final Widget back;
  final String? hint;

  @override
  State<FlipPass> createState() => _FlipPassState();
}

class _FlipPassState extends State<FlipPass>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  bool _showBack = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _flip() {
    setState(() => _showBack = !_showBack);
    if (_showBack) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: _flip,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final angle = _controller.value * math.pi;
              final isBack = angle > math.pi / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(angle),
                child: isBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(math.pi),
                        child: widget.back,
                      )
                    : widget.front,
              );
            },
          ),
        ),
        if (widget.hint != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.flip_rounded,
                  size: 15, color: AppColors.grey),
              const SizedBox(width: 5),
              Text(
                _showBack ? 'Back · ${widget.hint}' : 'Front · ${widget.hint}',
                style: const TextStyle(color: AppColors.grey, fontSize: 12),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Colour swatch row + custom colour picker (HSV sliders, no extra dep).
class ColorRow extends StatelessWidget {
  const ColorRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String label;
  final Color value;
  final ValueChanged<Color> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                toHex(value),
                style: const TextStyle(color: AppColors.grey, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in passPalette)
                  GestureDetector(
                    onTap: enabled ? () => onChanged(color) : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: value.toARGB32() == color.toARGB32()
                              ? AppColors.black
                              : AppColors.line,
                          width: value.toARGB32() == color.toARGB32() ? 3 : 1,
                        ),
                      ),
                      child: value.toARGB32() == color.toARGB32()
                          ? Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: color.computeLuminance() > 0.5
                                  ? AppColors.black
                                  : Colors.white,
                            )
                          : null,
                    ),
                  ),
                GestureDetector(
                  onTap: enabled
                      ? () async {
                          final picked =
                              await showCustomColorPicker(context, value);
                          if (picked != null) onChanged(picked);
                        }
                      : null,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.black, width: 1.4),
                      gradient: const SweepGradient(
                        colors: <Color>[
                          Color(0xFFFF0000),
                          Color(0xFFFFFF00),
                          Color(0xFF00FF00),
                          Color(0xFF00FFFF),
                          Color(0xFF0000FF),
                          Color(0xFFFF00FF),
                          Color(0xFFFF0000),
                        ],
                      ),
                    ),
                    child: const Icon(Icons.add_rounded,
                        size: 18, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<Color?> showCustomColorPicker(BuildContext context, Color initial) {
  var hsv = HSVColor.fromColor(initial);
  return showModalBottomSheet<Color>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final color = hsv.toColor();
          Widget slider(
            String label,
            double value,
            double max,
            ValueChanged<double> onChanged,
          ) {
            return Row(
              children: [
                SizedBox(
                  width: 86,
                  child: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Slider(
                    value: value.clamp(0, max),
                    max: max,
                    activeColor: AppColors.black,
                    inactiveColor: AppColors.line,
                    onChanged: (v) => setSheetState(() => onChanged(v)),
                  ),
                ),
              ],
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Custom colour',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 64,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.line),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      toHex(color),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: color.computeLuminance() > 0.5
                            ? AppColors.black
                            : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  slider('Hue', hsv.hue, 360,
                      (v) => hsv = hsv.withHue(v)),
                  slider('Saturation', hsv.saturation, 1,
                      (v) => hsv = hsv.withSaturation(v)),
                  slider('Brightness', hsv.value, 1,
                      (v) => hsv = hsv.withValue(v)),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.of(sheetContext).pop(hsv.toColor()),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.black,
                        foregroundColor: AppColors.yellow,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: const Text(
                        'Use this colour',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// Corner-curve slider. [max] is 48 for template designs, 80 for the
/// business card (backend clamps card radius 0..80 on a 1050px card).
class CurveSlider extends StatelessWidget {
  const CurveSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 48,
    this.label = 'Corner curve',
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double max;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${value.round()}',
              style: const TextStyle(color: AppColors.grey, fontSize: 12),
            ),
          ],
        ),
        Slider(
          value: value.clamp(0, max),
          max: max,
          divisions: max.round(),
          activeColor: AppColors.black,
          inactiveColor: AppColors.line,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
