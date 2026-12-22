import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// Black pill button with yellow circle arrow, like the reference.
class PremiumButton extends StatelessWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.yellow = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool yellow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: yellow ? AppColors.yellow : AppColors.black,
          foregroundColor: yellow ? AppColors.black : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.yellow,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: yellow ? AppColors.black : AppColors.yellow,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: yellow ? AppColors.yellow : AppColors.black,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.black = false,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final bool black;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: black ? AppColors.black : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: black ? null : Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: card,
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.black = false,
  });

  final String label;
  final String value;
  final String? caption;
  final bool black;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      black: black,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: black ? Colors.white54 : AppColors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: black ? Colors.white : AppColors.ink,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: TextStyle(
                fontSize: 12,
                color: black ? Colors.white60 : AppColors.grey,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Status badge: white pill, coloured border + text (no dot).
class StatusDotBadge extends StatelessWidget {
  const StatusDotBadge({super.key, required this.status});

  final String status;

  static String labelFor(String status) {
    switch (status.toUpperCase()) {
      case 'CHECKED_IN':
      case 'COMPLETED':
        return 'Checked in';
      case 'UPCOMING':
        return 'Upcoming';
      case 'CANCELLED':
        return 'Cancelled';
      case 'NO_SHOW':
        return 'No show';
      case 'ACTIVE':
      case 'VALID':
        return 'Active';
      case 'INACTIVE':
        return 'Inactive';
      case 'USED':
        return 'Used';
      case 'EXPIRED':
        return 'Expired';
      case 'DONE':
        return 'Done';
      case 'PENDING':
        return 'Pending';
      default:
        return status;
    }
  }

  static Color colorFor(String status) {
    switch (status.toUpperCase()) {
      case 'CHECKED_IN':
      case 'COMPLETED':
      case 'ACTIVE':
      case 'VALID':
      case 'DONE':
        return AppColors.green;
      case 'CANCELLED':
      case 'NO_SHOW':
      case 'INACTIVE':
      case 'EXPIRED':
      case 'INVALID':
        return AppColors.red;
      case 'UPCOMING':
      case 'PENDING':
        return AppColors.amber;
      default:
        return AppColors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1.4),
      ),
      child: Text(
        labelFor(status),
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

typedef StatusBadge = StatusDotBadge;

class ShimmerBox extends StatelessWidget {
  const ShimmerBox({super.key, this.height = 90, this.radius = 28});
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
      ),
    )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 1200.ms, color: Colors.white);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.black),
          ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack),
          const SizedBox(height: 18),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            PremiumButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: const TextStyle(
                color: AppColors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

/// Staggered entrance for list children.
extension StaggerList on List<Widget> {
  List<Widget> staggered() {
    return [
      for (var i = 0; i < length; i++)
        this[i]
            .animate()
            .fadeIn(duration: 420.ms, delay: (60 * i).ms)
            .slideY(begin: 0.08, end: 0, duration: 420.ms, delay: (60 * i).ms),
    ];
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.black,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}


/// inaai wordmark: lowercase text + yellow dot.
class InaaiLogo extends StatelessWidget {
  const InaaiLogo({super.key, this.size = 26, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'inaai',
          style: TextStyle(
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: onDark ? Colors.white : AppColors.black,
          ),
        ),
        Container(
          width: size * 0.22,
          height: size * 0.22,
          margin: EdgeInsets.only(left: size * 0.06, bottom: size * 0.08),
          decoration: const BoxDecoration(
            color: AppColors.yellow,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}

class PoweredByInaai extends StatelessWidget {
  const PoweredByInaai({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Powered by ',
          style: TextStyle(
            fontSize: 11,
            color: onDark ? Colors.white54 : AppColors.grey,
          ),
        ),
        InaaiLogo(size: 13, onDark: onDark),
      ],
    );
  }
}

/// Custom dropdown (bottom sheet) — never the native Material menu.
class InaaiDropdown<T> extends StatelessWidget {
  const InaaiDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final T value;

  /// (value, display label) pairs.
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final IconData? icon;

  String get _current {
    for (final (v, text) in options) {
      if (v == value) return text;
    }
    return label;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<(T,)>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.7),
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (v, text) in options)
                      ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        tileColor:
                            v == value ? AppColors.yellow : Colors.transparent,
                        title: Text(text,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700)),
                        trailing: v == value
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => Navigator.pop(sheetContext, (v,)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: AppColors.grey),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.grey)),
                  Text(_current,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded,
                color: AppColors.grey),
          ],
        ),
      ),
    );
  }
}

/// Segmented pill tabs (black active, yellow text).
class InaaiTabs extends StatelessWidget {
  const InaaiTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: index == i ? AppColors.black : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: index == i ? AppColors.yellow : AppColors.grey,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
