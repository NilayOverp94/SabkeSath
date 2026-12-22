import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    final idx = navigationShell.currentIndex;
    final showCartBar = state.cartCount > 0 && idx < 2;

    const tabs = [
      (Icons.bolt_rounded, 'Drops'),
      (Icons.grid_view_rounded, 'Catalog'),
      (Icons.receipt_long_rounded, 'Orders'),
      (Icons.person_outline_rounded, 'Profile'),
    ];

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            navigationShell,
            // Spring-rising floating Cart bar
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: AnimatedSlide(
                duration: AppMotion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 380),
                curve: AppMotion.easeOutExpo,
                offset: showCartBar ? Offset.zero : const Offset(0, 1.4),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: showCartBar ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !showCartBar,
                    child: PressScale(
                      onTap: () => context.push('/checkout'),
                      child: Container(
                        height: 58,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: c.ink,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: c.isDark ? c.borderStrong : c.ink,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: c.brand,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: RollingInt(
                                value: state.cartCount,
                                duration: const Duration(milliseconds: 260),
                                builder: (_, v) => Text(
                                  '$v',
                                  style: SabkeTheme.mono(
                                    context,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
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
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: c.surface,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Exact MRP · ${state.activeSlot.code} drop',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.surface.withValues(alpha: 0.72),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              'Checkout',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: c.surface,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.arrow_forward_rounded,
                                size: 17, color: c.surface),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border, width: 1)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 62,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tabW = constraints.maxWidth / tabs.length;
                  return Stack(
                    children: [
                      // Framer layoutId-style sliding top hairline indicator
                      AnimatedPositioned(
                        duration: AppMotion.reduced(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: AppMotion.easeOutExpo,
                        left: math.max(0, idx) * tabW + tabW * 0.28,
                        top: 0,
                        width: tabW * 0.44,
                        height: 2.5,
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.brand,
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < tabs.length; i++)
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  navigationShell.goBranch(
                                    i,
                                    initialLocation: i == idx,
                                  );
                                },
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      tabs[i].$1,
                                      size: 21,
                                      color: i == idx ? c.ink : c.inkMuted,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      tabs[i].$2,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: i == idx
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: i == idx ? c.ink : c.inkMuted,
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
            ),
          ),
        ),
      ),
    );
  }
}
