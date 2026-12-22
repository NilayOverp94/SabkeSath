import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/data/seed_catalog.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final slot = state.activeSlot;
    final remaining = slot.cutoffAt.difference(_now);
    final isUrgent = remaining.inMinutes < 2 && !remaining.isNegative;
    final isClosed = remaining.isNegative || slot.status != SlotStatus.open;

    final myActiveOrders = state.orders
        .where((o) =>
            o.userId == state.profile?.id && o.isActive)
        .toList();

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          state.cartCount > 0 ? 92 : 28,
        ),
        children: [
          // Top editorial bar
          StaggerReveal(
            index: 0,
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.brand,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Text(
                      'S',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.settings.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(height: 1.1),
                      ),
                      Text(
                        state.profile != null
                            ? '${state.profile!.roomTag} · Exact MRP'
                            : 'Hostel pooled drops',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (AppConfig.isDemoMode)
                  StatusPill(
                    label: 'Demo',
                    bg: c.surfaceSunken,
                    fg: c.inkSecondary,
                  ),
                const SizedBox(width: 6),
                PressScale(
                  onTap: () => ref.read(sabkeProvider.notifier).toggleThemeMode(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.border, width: 1),
                    ),
                    child: Icon(
                      c.isDark
                          ? Icons.wb_sunny_outlined
                          : Icons.dark_mode_outlined,
                      size: 18,
                      color: c.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Hero live drop card
          StaggerReveal(
            index: 1,
            child: SabkeCard(
              padding: const EdgeInsets.all(18),
              borderColor: isUrgent ? c.amber.withValues(alpha: 0.45) : c.border,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusPill(
                        label: isClosed
                            ? 'Slot locked'
                            : (isUrgent ? 'Closing soon' : 'Pool open'),
                        bg: isClosed
                            ? c.surfaceSunken
                            : (isUrgent ? c.amberSoft : c.brandSoft),
                        fg: isClosed
                            ? c.inkSecondary
                            : (isUrgent ? c.amber : c.brand),
                        dotColor: isClosed
                            ? c.inkMuted
                            : (isUrgent ? c.amberFill : c.brand),
                        pulse: !isClosed,
                      ),
                      const Spacer(),
                      Text(
                        'Locks ${formatIstTime(slot.cutoffAt)}',
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: c.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              slot.label,
                              style: context.text.headlineSmall,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'No delivery fee · No surge · Zero handling',
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'FREEZES IN',
                            style: context.text.labelSmall?.copyWith(fontSize: 9.5),
                          ),
                          const SizedBox(height: 2),
                          FlipText(
                            text: isClosed ? '00:00' : formatCountdown(remaining),
                            style: SabkeTheme.mono(
                              context,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: isClosed
                                  ? c.inkMuted
                                  : (isUrgent ? c.amber : c.ink),
                              letterSpacing: -0.8,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Divider(color: c.border, height: 1),
                  const SizedBox(height: 16),
                  SlotProgressBar(slot: slot),
                  const SizedBox(height: 16),
                  SabkeButton(
                    label: isClosed
                        ? 'Browse for Next Drop'
                        : 'Add Items to ${slot.code} Drop',
                    icon: Icons.add_shopping_cart_rounded,
                    onPressed: () => context.go('/catalog'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Today's 3-slot schedule strip
          StaggerReveal(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TODAY’S DROPS',
                  style: context.text.labelSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < state.slots.length; i++) ...[
                      Expanded(
                        child: _SlotMiniTile(
                          slot: state.slots[i],
                          isActive: state.slots[i].id == slot.id,
                        ),
                      ),
                      if (i < state.slots.length - 1) const SizedBox(width: 8),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Active order quick pulse card
          if (myActiveOrders.isNotEmpty) ...[
            const SizedBox(height: 18),
            StaggerReveal(
              index: 3,
              child: PressScale(
                onTap: () => context.go('/orders'),
                child: SabkeCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  color: c.surface,
                  child: Row(
                    children: [
                      BreathingDot(
                        color: orderStatusColors(context, myActiveOrders.first.status).$3,
                        size: 8,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              myActiveOrders.first.status.label,
                              style: context.text.titleSmall,
                            ),
                            Text(
                              '${myActiveOrders.first.orderCode} · ${formatRupees(myActiveOrders.first.totalPayablePaise)}',
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: c.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.inkMuted),
                    ],
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 22),

          // 6 Categories editorial grid
          StaggerReveal(
            index: 4,
            child: Row(
              children: [
                Text('SHOP BY AISLE', style: context.text.labelSmall),
                const Spacer(),
                Text(
                  '${state.products.length} SKUs',
                  style: SabkeTheme.mono(
                    context,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: c.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.05,
            ),
            itemCount: kCategories.length,
            itemBuilder: (context, i) {
              final cat = kCategories[i];
              final count = state.products
                  .where((p) => p.categorySlug == cat.slug && p.inStock)
                  .length;
              return StaggerReveal(
                index: i + 3,
                stepMs: 32,
                child: PressScale(
                  onTap: () => context.go('/catalog?cat=${cat.slug}'),
                  child: SabkeCard(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleSmall?.copyWith(fontSize: 13),
                              ),
                            ),
                            Icon(Icons.arrow_outward_rounded,
                                size: 15, color: c.inkMuted),
                          ],
                        ),
                        Text(
                          '$count in stock',
                          style: SabkeTheme.mono(
                            context,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: c.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Admin shortcut banner when logged in as admin
          if (state.profile?.isAdmin == true)
            StaggerReveal(
              index: 6,
              child: PressScale(
                onTap: () => context.push('/admin'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: c.ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.dashboard_outlined,
                          size: 18, color: Colors.white),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Open 10-Min Admin Console',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (state.pendingVerifyCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.amberFill,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${state.pendingVerifyCount} pending',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF161614),
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded,
                          size: 17, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SlotMiniTile extends StatelessWidget {
  const _SlotMiniTile({required this.slot, required this.isActive});

  final DeliverySlot slot;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final stateLabel = switch (slot.status) {
      SlotStatus.open => 'OPEN',
      SlotStatus.scheduled => 'NEXT',
      SlotStatus.locked || SlotStatus.ordered || SlotStatus.delivering => 'LOCKED',
      SlotStatus.completed => 'DONE',
      SlotStatus.cancelled => 'CANCELLED',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isActive ? c.surface : c.surfaceSunken,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? c.ink : c.border,
          width: isActive ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            slot.code,
            style: SabkeTheme.mono(
              context,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isActive ? c.ink : c.inkSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            stateLabel,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: slot.status == SlotStatus.open
                  ? c.brand
                  : c.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
