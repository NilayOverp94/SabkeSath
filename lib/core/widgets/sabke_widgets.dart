import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../motion/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../utils/formatters.dart';

/// Soft elevated pure-white card — crisp consumer quick-commerce depth.
class SabkeCard extends StatelessWidget {
  const SabkeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.radius = SabkeRadii.card,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border, width: 1),
        boxShadow: elevated ? c.cardShadow : null,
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
      opacity: disabled ? 0.45 : 1,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 18),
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
                    strokeWidth: 2.3,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: fg),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.15,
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
      padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SabkeRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            BreathingDot(color: dotColor!, size: 6, active: pulse),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.05,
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
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.valueToCopy));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(milliseconds: 1600), () {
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: _copied ? c.brandSoft : c.surface,
          borderRadius: BorderRadius.circular(SabkeRadii.pill),
          border: Border.all(
            color: _copied ? c.brand.withValues(alpha: 0.45) : c.borderStrong,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_copied)
              AnimatedCheckPath(checked: true, color: c.brand, size: 13, strokeWidth: 2.2)
            else
              Icon(Icons.copy_rounded, size: 12.5, color: c.inkSecondary),
            const SizedBox(width: 5),
            Text(
              _copied ? widget.copiedLabel : widget.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _copied ? c.brand : c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dual-segment spring-animated live pool progress bar (emerald verified + tangerine pending).
class SlotProgressBar extends StatelessWidget {
  const SlotProgressBar({
    super.key,
    required this.slot,
    this.onDark = false,
  });

  final DeliverySlot slot;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final verifiedFrac = slot.verifiedProgress;
    final combinedFrac = slot.combinedProgress;
    final fg = onDark ? c.heroInk : c.ink;
    final muted = onDark ? c.heroMuted : c.inkSecondary;
    final track = onDark ? Colors.white.withValues(alpha: 0.14) : c.surfaceSunken;
    final verifiedColor = onDark ? const Color(0xFF22C55E) : c.brand;
    final pendingColor = const Color(0xFFFB923C);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            RollingInt(
              value: slot.verifiedTotalPaise,
              builder: (_, val) => Text(
                formatRupees(val),
                style: SabkeTheme.mono(
                  context,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: slot.isUnlocked ? verifiedColor : fg,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'of ${formatRupees(slot.minPoolPaise)} pool',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const Spacer(),
            if (slot.isUnlocked)
              StatusPill(
                label: 'Unlocked',
                bg: verifiedColor.withValues(alpha: onDark ? 0.2 : 0.12),
                fg: verifiedColor,
                dotColor: verifiedColor,
              )
            else
              Text(
                '${formatRupees(slot.remainingPaise)} to go',
                style: SabkeTheme.mono(
                  context,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: onDark ? pendingColor : c.amber,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 9,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                return Stack(
                  children: [
                    Container(width: w, color: track),
                    AnimatedContainer(
                      duration: AppMotion.reduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 580),
                      curve: AppMotion.easeOutExpo,
                      width: w * combinedFrac,
                      height: 9,
                      color: pendingColor.withValues(alpha: onDark ? 0.55 : 0.42),
                    ),
                    AnimatedContainer(
                      duration: AppMotion.reduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 620),
                      curve: AppMotion.easeOutExpo,
                      width: w * verifiedFrac,
                      height: 9,
                      color: verifiedColor,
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
            _legendDot(verifiedColor, '${slot.verifiedOrderCount} verified', muted),
            const SizedBox(width: 14),
            if (slot.pendingTotalPaise > 0)
              _legendDot(
                pendingColor,
                '${formatRupees(slot.pendingTotalPaise)} checking',
                muted,
              ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String text, Color textColor) {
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
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textColor),
        ),
      ],
    );
  }
}

/// Real product studio photo served from Supabase Storage (`product-images`).
/// Clean crisp white stage with subtle padding so pack artwork never clips.
class ProductArtwork extends StatelessWidget {
  const ProductArtwork({
    super.key,
    required this.product,
    this.size = 64,
    this.expandWidth = false,
    this.radius = 14,
  });

  final Product product;
  final double size;
  final bool expandWidth;
  final double radius;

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
    final br = BorderRadius.circular(radius);

    if (url != null) {
      return Container(
        width: expandWidth ? double.infinity : size,
        height: size,
        padding: EdgeInsets.all(expandWidth ? 8 : 5),
        decoration: BoxDecoration(
          color: c.isDark ? const Color(0xFFEAECEF) : Colors.white,
          borderRadius: br,
          border: Border.all(
            color: c.isDark ? c.border : const Color(0xFFF0F1F3),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 4),
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
            memCacheWidth: (size * 2.5).round().clamp(160, 480),
            fadeInDuration: const Duration(milliseconds: 140),
            fadeOutDuration: const Duration(milliseconds: 80),
            fadeInCurve: AppMotion.easeOutExpo,
            filterQuality: FilterQuality.medium,
            placeholder: (_, _) => _blankSkeleton(context),
            errorWidget: (_, _, _) => _staticBlank(context),
          ),
        ),
      );
    }

    return SizedBox(
      width: expandWidth ? double.infinity : size,
      height: size,
      child: _staticBlank(context),
    );
  }

  Widget _blankSkeleton(BuildContext context) {
    final c = context.colors;
    return SkeletonBox(
      width: expandWidth ? double.infinity : size,
      height: size,
      radius: (radius - 4).clamp(4.0, 20.0),
      baseColor: c.isDark ? c.surfaceSunken : const Color(0xFFF3F4F6),
      highlightColor: c.isDark ? c.border : const Color(0xFFFAFAFB),
    );
  }

  Widget _staticBlank(BuildContext context) {
    final c = context.colors;
    return Container(
      width: expandWidth ? double.infinity : size,
      height: size,
      decoration: BoxDecoration(
        color: c.isDark ? c.surfaceSunken : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular((radius - 4).clamp(4.0, 20.0)),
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
          color: c.isDark ? const Color(0xFF06080A) : const Color(0xFFE7EAEE),
          child: Center(
            child: Container(
              width: maxWidth,
              decoration: BoxDecoration(
                color: c.canvas,
                boxShadow: c.floatingShadow,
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

/// BigBasket-inspired morphing circular `+` button that smoothly expands
/// horizontally into a full-pill emerald `−  1  +` stepper (and shrinks back
/// to a circle when decremented to 0).
class MorphingCartStepper extends StatelessWidget {
  const MorphingCartStepper({
    super.key,
    required this.qty,
    required this.onAdd,
    required this.onRemove,
    this.size = 34,
    this.expandedWidth = 94,
  });

  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final double size;
  final double expandedWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduced = AppMotion.reduced(context);
    final expanded = qty > 0;

    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 260),
      curve: AppMotion.easeOutExpo,
      width: expanded ? expandedWidth : size,
      height: size,
      decoration: BoxDecoration(
        color: c.brand,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 1.6),
        boxShadow: [
          BoxShadow(
            color: c.brand.withValues(alpha: 0.34),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: expanded
          ? Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onRemove();
                  },
                  child: SizedBox(
                    width: size - 4,
                    height: size,
                    child: const Icon(
                      Icons.remove_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: FlipText(
                      text: '$qty',
                      style: SabkeTheme.mono(
                        context,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onAdd();
                  },
                  child: SizedBox(
                    width: size - 4,
                    height: size,
                    child: const Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            )
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                onAdd();
              },
              child: const Center(
                child: Icon(
                  Icons.add_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
    );
  }
}

/// High-contrast `SabkeSath` wordmark: `"Sabke"` renders `#FFFFFF` in Dark Mode
/// (`#111827` in Light Mode) while `"Sath"` stays crisp emerald `#22C55E`.
class SabkeWordmark extends StatelessWidget {
  const SabkeWordmark({
    super.key,
    this.fontSize = 24,
    this.forceDark = false,
  });

  final double fontSize;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark || context.colors.isDark;
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          height: 1.1,
        ),
        children: [
          TextSpan(
            text: 'Sabke',
            style: TextStyle(color: isDark ? Colors.white : const Color(0xFF111827)),
          ),
          TextSpan(
            text: 'Sath',
            style: TextStyle(color: isDark ? const Color(0xFF22C55E) : const Color(0xFF0C831F)),
          ),
        ],
      ),
    );
  }
}
