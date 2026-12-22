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
    final idx = navigationShell.currentIndex;
    final showCartBar = state.cartCount > 0 && idx < 2;
    final hasActiveOrder = state.orders.any(
      (o) => o.userId == state.profile?.id && o.isActive,
    );

    const tabs = [
      (Icons.home_rounded, Icons.home_outlined, 'Home'),
      (Icons.grid_view_rounded, Icons.grid_view_outlined, 'Browse'),
      (Icons.receipt_long_rounded, Icons.receipt_long_outlined, 'Orders'),
      (Icons.person_rounded, Icons.person_outline_rounded, 'Account'),
    ];

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            navigationShell,
            // Iconic emerald floating Cart Pill
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: AnimatedSlide(
                duration: AppMotion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 380),
                curve: AppMotion.easeOutExpo,
                offset: showCartBar ? Offset.zero : const Offset(0, 1.5),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: showCartBar ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !showCartBar,
                    child: PressScale(
                      onTap: () => context.push('/checkout'),
                      child: Container(
                        height: 60,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: c.brand,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: c.floatingShadow,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Center(
                                child: RollingInt(
                                  value: state.cartCount,
                                  duration: const Duration(milliseconds: 260),
                                  builder: (_, v) => Text(
                                    '$v',
                                    style: SabkeTheme.mono(
                                      context,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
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
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${state.cartCount} item${state.cartCount == 1 ? '' : 's'} · ${state.activeSlot.code} drop',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 13, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View Cart',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: c.brand,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(Icons.arrow_forward_rounded,
                                      size: 16, color: c.brand),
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
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border, width: 1)),
            boxShadow: c.isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 66,
              child: Row(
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
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: AppMotion.easeOutExpo,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 5),
                              decoration: BoxDecoration(
                                color: i == idx
                                    ? c.brandSoft
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    i == idx ? tabs[i].$1 : tabs[i].$2,
                                    size: 22,
                                    color: i == idx ? c.brand : c.inkMuted,
                                  ),
                                  if (i == 2 && hasActiveOrder && i != idx)
                                    Positioned(
                                      right: -2,
                                      top: -1,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: c.amberFill,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: c.surface, width: 1.2),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              tabs[i].$3,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: i == idx
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: i == idx ? c.ink : c.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
