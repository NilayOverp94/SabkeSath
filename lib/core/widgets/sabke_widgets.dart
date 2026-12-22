import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../motion/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../utils/formatters.dart';

/// Flat tactile hairline surface card — zero gradients, zero blur slop.
class SabkeCard extends StatelessWidget {
  const SabkeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = SabkeRadii.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border, width: 1),
      ),
      child: child,
    );
  }
}

enum SabkeButtonVariant { primary, ink, secondary, danger }

class SabkeButton extends StatelessWidget {
  const SabkeButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = SabkeButtonVariant.primary,
    this.icon,
    this.height = 50,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final SabkeButtonVariant variant;
  final IconData? icon;
  final double height;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final disabled = onPressed == null || loading;

    final (bg, fg, border) = switch (variant) {
      SabkeButtonVariant.primary => (c.brand, c.brandInk, c.brand),
      SabkeButtonVariant.ink => (c.ink, c.surface, c.ink),
      SabkeButtonVariant.secondary => (c.surface, c.ink, c.borderStrong),
      SabkeButtonVariant.danger => (c.danger, Colors.white, c.danger),
    };

    final child = AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: disabled ? 0.48 : 1,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          border: Border.all(color: border, width: 1),
        ),
        child: Center(
          widthFactor: expand ? null : 1,
          child: loading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 17, color: fg),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                        color: fg,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    return PressScale(
      onTap: disabled ? null : onPressed,
      child: child,
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.dotColor,
    this.pulse = false,
  });

  final String label;
  final Color bg;
  final Color fg;
  final Color? dotColor;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SabkeRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            BreathingDot(color: dotColor!, size: 6, active: pulse),
            const SizedBox(width: 4),
          ],
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.55,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Morphing `Copy -> Copied` button with stroke-drawn checkmark.
class CopyPill extends StatefulWidget {
  const CopyPill({
    super.key,
    required this.valueToCopy,
    this.label = 'Copy',
    this.copiedLabel = 'Copied',
  });

  final String valueToCopy;
  final String label;
  final String copiedLabel;

  @override
  State<CopyPill> createState() => _CopyPillState();
}

class _CopyPillState extends State<CopyPill> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.valueToCopy));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PressScale(
      onTap: _copy,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: AppMotion.easeOutExpo,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _copied ? c.brandSoft : c.surfaceSunken,
          borderRadius: BorderRadius.circular(SabkeRadii.chip),
          border: Border.all(
            color: _copied ? c.brand.withValues(alpha: 0.35) : c.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_copied)
              AnimatedCheckPath(checked: true, color: c.brand, size: 13, strokeWidth: 2)
            else
              Icon(Icons.copy_rounded, size: 12.5, color: c.inkSecondary),
            const SizedBox(width: 5),
            Text(
              _copied ? widget.copiedLabel : widget.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: _copied ? c.brand : c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dual-segment spring-animated live pool progress bar (pine verified + amber pending).
class SlotProgressBar extends StatelessWidget {
  const SlotProgressBar({
    super.key,
    required this.slot,
  });

  final DeliverySlot slot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final verifiedFrac = slot.verifiedProgress;
    final combinedFrac = slot.combinedProgress;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RollingInt(
              value: slot.verifiedTotalPaise,
              builder: (_, val) => Text(
                formatRupees(val),
                style: SabkeTheme.mono(
                  context,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: slot.isUnlocked ? c.brand : c.ink,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(bottom: 2.5),
              child: Text(
                '/ ${formatRupees(slot.minPoolPaise)} pooled',
                style: SabkeTheme.mono(
                  context,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: c.inkSecondary,
                ),
              ),
            ),
            const Spacer(),
            if (slot.isUnlocked)
              StatusPill(
                label: 'Free drop unlocked',
                bg: c.brandSoft,
                fg: c.brand,
                dotColor: c.brand,
              )
            else
              Text(
                '${formatRupees(slot.remainingPaise)} left',
                style: SabkeTheme.mono(
                  context,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.amber,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 10,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                return Stack(
                  children: [
                    Container(width: w, color: c.surfaceSunken),
                    // Pending amber segment behind verified pine segment
                    AnimatedContainer(
                      duration: AppMotion.reduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 580),
                      curve: AppMotion.easeOutExpo,
                      width: w * combinedFrac,
                      height: 10,
                      color: c.amberFill.withValues(alpha: 0.42),
                    ),
                    // Verified pine segment
                    AnimatedContainer(
                      duration: AppMotion.reduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 620),
                      curve: AppMotion.easeOutExpo,
                      width: w * verifiedFrac,
                      height: 10,
                      color: c.brand,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _legendDot(c.brand, '${slot.verifiedOrderCount} verified'),
            const SizedBox(width: 14),
            if (slot.pendingTotalPaise > 0)
              _legendDot(
                c.amberFill,
                '${formatRupees(slot.pendingTotalPaise)} pending check',
              ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: color),
        ),
      ],
    );
  }
}

/// Real product studio photo served from Supabase Storage (`product-images`).
/// Smoothly fades in on load and falls back cleanly to an editorial monogram
/// tile when offline or before an image is uploaded.
class ProductArtwork extends StatelessWidget {
  const ProductArtwork({
    super.key,
    required this.product,
    this.size = 64,
    this.expandWidth = false,
  });

  final Product product;
  final double size;
  final bool expandWidth;

  String? get _publicImageUrl {
    final path = product.imagePath?.trim();
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = AppConfig.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
    if (base.isEmpty) return null;
    return '$base/storage/v1/object/public/product-images/$path';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = _publicImageUrl;
    final radius = BorderRadius.circular(12);

    if (url != null) {
      return Container(
        width: expandWidth ? double.infinity : size,
        height: size,
        padding: EdgeInsets.all(expandWidth ? 8 : 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(color: c.border, width: 1),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            url,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 240),
                curve: AppMotion.easeOutExpo,
                child: child,
              );
            },
            errorBuilder: (_, _, _) => _monogramFallback(context),
          ),
        ),
      );
    }

    return SizedBox(
      width: expandWidth ? double.infinity : size,
      height: size,
      child: _monogramFallback(context),
    );
  }

  Widget _monogramFallback(BuildContext context) {
    final c = context.colors;
    final (tint, label) = switch (product.categorySlug) {
      'chips-namkeen' => (const Color(0xFFB45309), 'CHIPS'),
      'biscuits-chocolates' => (const Color(0xFF7C4A21), 'SWEET'),
      'cold-drinks-energy' => (const Color(0xFF0E5A3E), 'COLD'),
      'instant-food-midnight' => (const Color(0xFFB43422), 'HOT'),
      'stationery' => (const Color(0xFF3A4F41), 'DESK'),
      _ => (const Color(0xFF47504A), 'HOME'),
    };
    final initials = product.brand.isNotEmpty
        ? product.brand
            .replaceAll(RegExp(r'[^A-Za-z]'), '')
            .toUpperCase()
            .padRight(2, 'S')
            .substring(0, 2)
        : 'SS';

    return Container(
      decoration: BoxDecoration(
        color: c.isDark ? c.surfaceSunken : tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: c.isDark ? c.border : tint.withValues(alpha: 0.16),
          width: 1,
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Text(
              initials,
              style: SabkeTheme.mono(
                context,
                fontSize: (size * 0.28).clamp(13.0, 26.0),
                fontWeight: FontWeight.w700,
                color: c.isDark ? c.ink : tint,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (size >= 48)
            Positioned(
              bottom: 5,
              left: 0,
              right: 0,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: (c.isDark ? c.inkMuted : tint).withValues(alpha: 0.72),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centers mobile app view cleanly on desktop Web browsers with hairline framing.
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({
    super.key,
    required this.child,
    this.maxWidth = 480,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= maxWidth + 40) return child;
        return ColoredBox(
          color: c.isDark ? const Color(0xFF0A0A09) : const Color(0xFFECEAE3),
          child: Center(
            child: Container(
              width: maxWidth,
              decoration: BoxDecoration(
                color: c.canvas,
                border: Border.symmetric(
                  vertical: BorderSide(color: c.border, width: 1),
                ),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Clean subtle status tone helper for order badges.
(Color bg, Color fg, Color dot) orderStatusColors(
  BuildContext context,
  OrderStatus status,
) {
  final c = context.colors;
  return switch (status) {
    OrderStatus.pendingVerification => (c.amberSoft, c.amber, c.amberFill),
    OrderStatus.verifiedQueued ||
    OrderStatus.slotLocked ||
    OrderStatus.orderedOnPlatform ||
    OrderStatus.outForDelivery ||
    OrderStatus.delivered =>
      (c.brandSoft, c.brand, c.brand),
    OrderStatus.rejected || OrderStatus.cancelledRefundPending => (
        c.dangerSoft,
        c.danger,
        c.danger,
      ),
    OrderStatus.rolledOver ||
    OrderStatus.oosRefunded ||
    OrderStatus.refunded =>
      (c.surfaceSunken, c.inkSecondary, c.inkMuted),
  };
}
