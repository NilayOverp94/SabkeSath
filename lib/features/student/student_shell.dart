import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/motion/app_motion.dart';
import '../../core/motion/fly_to_cart.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';

class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  final _cartPillKey = GlobalKey();
  int _arrivalTick = 0;

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final idx = navigationShell.currentIndex.clamp(0, 2);
    final showCartBar = state.cartCount > 0 && idx < 2;
    final hasActiveOrder = state.orders.any(
      (o) => o.userId == state.profile?.id && o.isActive,
    );
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final navBottom = bottomInset + 10;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (idx != 0) {
          HapticFeedback.selectionClick();
          navigationShell.goBranch(0);
          return;
        }
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (ctx) {
            final dc = ctx.colors;
            return AlertDialog(
              backgroundColor: dc.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Exit SabkeSath?',
                style: ctx.text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Text(
                'Are you sure you want to close the app?',
                style: ctx.text.bodyMedium?.copyWith(
                  color: dc.inkSecondary,
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(
                    'Stay',
                    style: TextStyle(
                      color: dc.inkSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: dc.ink,
                    foregroundColor: dc.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text(
                    'Exit',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            );
          },
        );
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: ResponsiveFrame(
      maxWidth: 480,
      child: FlyToCartHost(
        targetKey: _cartPillKey,
        onArrive: () {
          if (!mounted) return;
          HapticFeedback.lightImpact();
          setState(() => _arrivalTick++);
        },
        child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            navigationShell,
            // Pinned opaque/translucent status-bar backdrop so scrolled cards
            // never bleed behind the clock, signal, or battery indicators.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.of(context).padding.top,
              child: IgnorePointer(
                child: ColoredBox(
                  color: c.canvas.withValues(alpha: 0.92),
                ),
              ),
            ),
            // BigBasket-style unlock strip + floating emerald Cart Pill
            Positioned(
              left: 16,
              right: 16,
              bottom: navBottom + 74,
              child: AnimatedSlide(
                duration: AppMotion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 360),
                curve: AppMotion.easeOutExpo,
                offset: showCartBar ? Offset.zero : const Offset(0, 1.8),
                child: AnimatedOpacity(
                  duration: AppMotion.reduced(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  opacity: showCartBar ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !showCartBar,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Subtle animated FREE delivery / hostel pool status pill
                        Builder(builder: (context) {
                          final slot = state.activeSlot;
                          final isOnline = slot.minPoolPaise > 0;
                          final combined =
                              slot.verifiedTotalPaise + state.cartSubtotalPaise;
                          final remaining =
                              (slot.minPoolPaise - combined).clamp(0, slot.minPoolPaise);
                          final unlocked = !isOnline || remaining == 0;
                          final progress = !isOnline
                              ? 1.0
                              : (combined / slot.minPoolPaise).clamp(0.0, 1.0);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: PopOnChange(
                              trigger: unlocked,
                              peakScale: 1.03,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: unlocked
                                        ? c.brand.withValues(alpha: 0.35)
                                        : c.border,
                                  ),
                                  boxShadow: c.cardShadow,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          unlocked
                                              ? Icons.check_circle_rounded
                                              : Icons.groups_rounded,
                                          size: 15,
                                          color: unlocked ? c.brand : c.amber,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            !isOnline
                                                ? 'You’ve unlocked ₹0 delivery · ${slot.code} shop run'
                                                : (unlocked
                                                    ? 'Hostel pool unlocked! ₹0 extra fee'
                                                    : '${formatRupees(remaining)} more in hostel pool (order any amount)'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.2,
                                              fontWeight: FontWeight.w700,
                                              color: c.ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isOnline && !unlocked) ...[
                                      const SizedBox(height: 5),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(99),
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(
                                              begin: 0, end: progress),
                                          duration:
                                              const Duration(milliseconds: 380),
                                          curve: AppMotion.easeOutExpo,
                                          builder: (_, v, _) =>
                                              LinearProgressIndicator(
                                            value: v,
                                            minHeight: 3.5,
                                            backgroundColor: c.surfaceSunken,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                    c.brand),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        PopOnChange(
                          trigger: state.cartCount + _arrivalTick * 1000,
                          peakScale: 1.055,
                          child: PressScale(
                            onTap: () => context.push('/checkout'),
                            child: Container(
                              key: _cartPillKey,
                              height: 58,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13),
                              decoration: BoxDecoration(
                                color: c.brand,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: c.floatingShadow,
                              ),
                              child: Row(
                                children: [
                                  // Overlapping mini product thumbnails for live tactile feedback
                                  Builder(builder: (context) {
                                    final thumbs = state.cartItems
                                        .take(3)
                                        .toList()
                                        .reversed
                                        .toList();
                                    if (thumbs.isEmpty) {
                                      return Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Center(
                                          child: RollingInt(
                                            value: state.cartCount,
                                            duration: const Duration(
                                                milliseconds: 260),
                                            builder: (_, v) => Text(
                                              '$v',
                                              style: SabkeTheme.mono(
                                                context,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    final width =
                                        34.0 + (thumbs.length - 1) * 16.0;
                                    return AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      curve: AppMotion.easeOutExpo,
                                      width: width,
                                      height: 34,
                                      child: Stack(
                                        children: [
                                          for (var i = 0;
                                              i < thumbs.length;
                                              i++)
                                            Positioned(
                                              left: i * 16.0,
                                              child: Container(
                                                width: 32,
                                                height: 32,
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: c.brand,
                                                    width: 1.8,
                                                  ),
                                                ),
                                                child: ClipOval(
                                                  child: thumbs[i]
                                                                  .product
                                                                  .imagePath !=
                                                              null &&
                                                          thumbs[i]
                                                              .product
                                                              .imagePath!
                                                              .startsWith(
                                                                  'http')
                                                      ? CachedNetworkImage(
                                                          imageUrl: thumbs[i]
                                                              .product
                                                              .imagePath!,
                                                          memCacheWidth: 96,
                                                          fit: BoxFit.contain,
                                                          errorWidget: (_, _,
                                                                  _) =>
                                                              Icon(
                                                            Icons
                                                                .shopping_bag_rounded,
                                                            size: 14,
                                                            color: c.brand,
                                                          ),
                                                        )
                                                      : Icon(
                                                          Icons
                                                              .shopping_bag_rounded,
                                                          size: 14,
                                                          color: c.brand,
                                                        ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  }),
                                  const SizedBox(width: 10),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      RollingInt(
                                        value: state.cartSubtotalPaise,
                                        duration:
                                            const Duration(milliseconds: 320),
                                        builder: (_, v) => Text(
                                          formatRupees(v),
                                          style: SabkeTheme.mono(
                                            context,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${state.cartCount} item${state.cartCount == 1 ? '' : 's'} · ${state.activeSlot.code} drop',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  PopOnChange(
                                    trigger: state.cartCount,
                                    peakScale: 1.09,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'View Cart',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: c.brand,
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          Icon(Icons.arrow_forward_rounded,
                                              size: 15, color: c.brand),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Blinkit-inspired floating pill nav bar + separate circular Instant button
            Positioned(
              left: 14,
              right: 14,
              bottom: navBottom,
              child: Row(
                children: [
                  Expanded(
                    child: _FloatingNavCapsule(
                      currentIndex: idx,
                      hasActiveOrder: hasActiveOrder,
                      onSelect: (i) {
                        HapticFeedback.selectionClick();
                        navigationShell.goBranch(
                          i,
                          initialLocation: i == idx,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  _InstantFloatingButton(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            margin: EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              showCartBar ? 148 : 86,
                            ),
                            content: const Row(
                              children: [
                                Icon(Icons.bolt_rounded,
                                    color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Instant drops coming soon! Use scheduled slots for ₹0 fees.',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    ),
    );
  }
}

class _FloatingNavCapsule extends StatelessWidget {
  const _FloatingNavCapsule({
    required this.currentIndex,
    required this.hasActiveOrder,
    required this.onSelect,
  });

  final int currentIndex;
  final bool hasActiveOrder;
  final ValueChanged<int> onSelect;

  static const _tabs = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.grid_view_rounded, Icons.grid_view_outlined, 'Categories'),
    (Icons.receipt_long_rounded, Icons.receipt_long_outlined, 'Orders'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activePillColor =
        c.isDark ? const Color(0xFF252C38) : const Color(0xFFECEEF2);
    final reduced = AppMotion.reduced(context);

    return Container(
      height: 62,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: c.isDark ? c.borderStrong : const Color(0xFFE6E8EC),
          width: 1,
        ),
        boxShadow: c.floatingShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / _tabs.length;
          return Stack(
            children: [
              // Wide full-height neutral gliding active pill
              AnimatedPositioned(
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                curve: AppMotion.easeOutExpo,
                left: tabWidth * currentIndex,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: activePillColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < _tabs.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == currentIndex,
                        label: _tabs[i].$3,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(i),
                          child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // Choreographed Blinkit-style icon pop per tab
                                AnimatedRotation(
                                  duration: reduced
                                      ? Duration.zero
                                      : const Duration(milliseconds: 340),
                                  curve: AppMotion.easeOutExpo,
                                  turns: (i == 1 && i == currentIndex)
                                      ? 0.25
                                      : (i == 2 && i == currentIndex
                                          ? -0.04
                                          : 0.0),
                                  child: AnimatedScale(
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 280),
                                    curve: Curves.easeOutBack,
                                    scale: i == currentIndex ? 1.18 : 1.0,
                                    child: Icon(
                                      i == currentIndex
                                          ? _tabs[i].$1
                                          : _tabs[i].$2,
                                      size: 22,
                                      color: i == currentIndex
                                          ? c.ink
                                          : c.inkSecondary,
                                    ),
                                  ),
                                ),
                                if (i == 2 &&
                                    hasActiveOrder &&
                                    i != currentIndex)
                                  Positioned(
                                    right: -3,
                                    top: -2,
                                    child: Container(
                                      width: 7.5,
                                      height: 7.5,
                                      decoration: BoxDecoration(
                                        color: c.amberFill,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: c.surface,
                                          width: 1.3,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _tabs[i].$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: -0.1,
                                fontWeight: i == currentIndex
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: i == currentIndex
                                    ? c.ink
                                    : c.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InstantFloatingButton extends StatefulWidget {
  const _InstantFloatingButton({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_InstantFloatingButton> createState() => _InstantFloatingButtonState();
}

class _InstantFloatingButtonState extends State<_InstantFloatingButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduced = AppMotion.reduced(context);

    return PressScale(
      scale: 0.92,
      onTap: widget.onTap,
      child: SizedBox(
        width: 66,
        height: 66,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!reduced)
              AnimatedBuilder(
                animation: _pulse,
                builder: (_, _) {
                  final t = _pulse.value;
                  final scale = 0.96 + 0.24 * t;
                  final alpha = (1.0 - t) * 0.32;
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c.brand.withValues(alpha: alpha),
                          width: 2.2,
                        ),
                      ),
                    ),
                  );
                },
              ),
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: c.brand,
                shape: BoxShape.circle,
                border: Border.all(
                  color: c.isDark ? c.surface : Colors.white,
                  width: 2.4,
                ),
                boxShadow: c.floatingShadow,
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
                  SizedBox(height: 0.5),
                  Text(
                    'Instant',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
