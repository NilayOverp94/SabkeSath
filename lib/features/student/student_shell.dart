import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';

class StudentShell extends ConsumerWidget {
  const StudentShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final idx = navigationShell.currentIndex.clamp(0, 2);
    final showCartBar = state.cartCount > 0 && idx < 2;
    final hasActiveOrder = state.orders.any(
      (o) => o.userId == state.profile?.id && o.isActive,
    );
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final navBottom = bottomInset + 10;

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            navigationShell,
            // Iconic emerald floating Cart Pill tucked cleanly above the floating nav capsule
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
                  duration: const Duration(milliseconds: 220),
                  opacity: showCartBar ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !showCartBar,
                    child: PressScale(
                      onTap: () => context.push('/checkout'),
                      child: Container(
                        height: 58,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          color: c.brand,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: c.floatingShadow,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: RollingInt(
                                  value: state.cartCount,
                                  duration: const Duration(milliseconds: 260),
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
                            ),
                            const SizedBox(width: 11),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RollingInt(
                                  value: state.cartSubtotalPaise,
                                  duration: const Duration(milliseconds: 320),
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
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Container(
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
                          ],
                        ),
                      ),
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
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AnimatedScale(
                                  duration: const Duration(milliseconds: 220),
                                  curve: AppMotion.easeOutExpo,
                                  scale: i == currentIndex ? 1.06 : 1.0,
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
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InstantFloatingButton extends StatelessWidget {
  const _InstantFloatingButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PressScale(
      scale: 0.94,
      onTap: onTap,
      child: Container(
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
    );
  }
}
