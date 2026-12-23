import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/data/seed_catalog.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/services/update_checker.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';
import 'product_detail_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  AppUpdateInfo? _update;
  bool _dismissedUpdate = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    UpdateChecker.checkForUpdate().then((info) {
      if (mounted && info != null) {
        setState(() => _update = info);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Product? _representativeFor(List<Product> products, String slug) {
    final matching = products.where((p) => p.categorySlug == slug).toList();
    return matching.isEmpty ? null : matching.first;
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
        .where((o) => o.userId == state.profile?.id && o.isActive)
        .toList();

    // Curated "Popular in Hostel" merchandising shelf
    const featuredSkus = [
      'LAYS-MM-48G',
      'MAGI-MS-70G',
      'COKE-CAN-300ML',
      'OREO-VN-120G',
      'REDB-ORG-250ML',
      'CDBY-SK-60G',
      'KURK-MM-75G',
      'MDEW-PET-750ML',
    ];
    final favorites = [
      for (final sku in featuredSkus)
        ...state.products.where((p) => p.skuCode == sku && p.inStock),
    ];

    final byId = {for (final p in state.products) p.id: p};

    // Order Again shelf from signed-in student's previous orders (Blinkit-style)
    final buyAgainIds = <String>{};
    if (state.profile != null) {
      for (final o in state.orders) {
        if (o.userId != state.profile!.id) continue;
        for (final it in o.items) {
          if (!it.isCustom && byId[it.productId]?.inStock == true) {
            buyAgainIds.add(it.productId);
          }
        }
      }
    }
    final buyAgain = buyAgainIds.take(8).map((id) => byId[id]!).toList();

    // Recently Viewed shelf (local SharedPreferences memory)
    final recentlyViewed = state.recentlyViewedIds
        .map((id) => byId[id])
        .whereType<Product>()
        .where((p) => p.inStock)
        .toList();

    return SafeArea(
      child: RefreshIndicator(
        color: c.brand,
        onRefresh: () => ref.read(sabkeProvider.notifier).refreshLiveData(),
        child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          state.cartCount > 0 ? 174 : 102,
        ),
        children: [
          // Top delivery address & utility header
          StaggerReveal(
            index: 0,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'DROP TO ROOM',
                            style: context.text.labelSmall?.copyWith(
                              fontSize: 9.5,
                              color: c.brand,
                              letterSpacing: 0.7,
                            ),
                          ),
                          if (AppConfig.isDemoMode) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: c.amberSoft,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'DEMO',
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.amber,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        state.profile != null
                            ? '${state.profile!.hostelBlock} · Room ${state.profile!.roomNumber}'
                            : state.settings.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(height: 1.15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (state.profile == null) ...[
                  PressScale(
                    onTap: () => context.push('/login'),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.borderStrong, width: 1),
                      ),
                      child: Center(
                        child: Text(
                          'Sign in',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ] else if (state.profile?.isAdmin == true) ...[
                  PressScale(
                    onTap: () => ref
                        .read(sabkeProvider.notifier)
                        .setAdminViewMode(true),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield_outlined,
                              size: 15, color: c.surface),
                          const SizedBox(width: 4),
                          Text(
                            'Admin',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.surface,
                            ),
                          ),
                          if (state.pendingVerifyCount > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: c.amberFill,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${state.pendingVerifyCount}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                PressScale(
                  onTap: () => context.push('/profile'),
                  child: Tooltip(
                    message: 'Profile & Settings',
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border, width: 1),
                        boxShadow: c.cardShadow,
                      ),
                      child: Center(
                        child: state.profile != null &&
                                state.profile!.fullName.trim().isNotEmpty
                            ? Text(
                                state.profile!.fullName
                                    .trim()[0]
                                    .toUpperCase(),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.brand,
                                ),
                              )
                            : Icon(
                                Icons.person_outline_rounded,
                                size: 20,
                                color: c.ink,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          if (_update != null && !_dismissedUpdate) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: c.brandSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.brand.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.system_update_rounded, size: 20, color: c.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Update available · ${_update!.tagName}',
                          style: context.text.titleSmall?.copyWith(color: c.brand),
                        ),
                        Text(
                          'Tap to download latest APK',
                          style: TextStyle(
                            fontSize: 11,
                            color: c.brand.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(_update!.downloadUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Update'),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 17, color: c.brand),
                    onPressed: () => setState(() => _dismissedUpdate = true),
                  ),
                ],
              ),
            ),
          ],

          // Instant quick-commerce search trigger pill
          StaggerReveal(
            index: 1,
            child: PressScale(
              scale: 0.985,
              onTap: () => context.go('/catalog'),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.border, width: 1),
                  boxShadow: c.cardShadow,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: c.inkMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search "spicy", "all nighter", "maggi"...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: c.inkMuted,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'EXACT MRP',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: c.brand,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Flagship dark Hero Drop Card (bold contrast, zero gradients)
          StaggerReveal(
            index: 2,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.heroSurface,
                borderRadius: BorderRadius.circular(SabkeRadii.hero),
                boxShadow: c.floatingShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: isClosed
                              ? Colors.white.withValues(alpha: 0.12)
                              : (isUrgent
                                  ? const Color(0xFFF97316).withValues(alpha: 0.22)
                                  : const Color(0xFF22C55E).withValues(alpha: 0.2)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BreathingDot(
                              color: isClosed
                                  ? const Color(0xFF9CA3AF)
                                  : (isUrgent
                                      ? const Color(0xFFFB923C)
                                      : const Color(0xFF22C55E)),
                              size: 6,
                              active: !isClosed,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isClosed
                                  ? 'Locked'
                                  : (isUrgent ? 'Closing soon' : 'Pool live'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isClosed
                                    ? const Color(0xFFD1D5DB)
                                    : (isUrgent
                                        ? const Color(0xFFFB923C)
                                        : const Color(0xFF4ADE80)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Locks ${formatIstTime(slot.cutoffAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.heroMuted,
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
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: c.heroInk,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '₹0 delivery · ₹0 handling · ₹0 surge',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.heroMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'TIME LEFT',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: c.heroMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FlipText(
                            text:
                                isClosed ? '00:00' : formatCountdown(remaining),
                            style: SabkeTheme.mono(
                              context,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              color: isClosed
                                  ? c.heroMuted
                                  : (isUrgent
                                      ? const Color(0xFFFB923C)
                                      : Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SlotProgressBar(slot: slot, onDark: true),
                  const SizedBox(height: 16),
                  PressScale(
                    onTap: () => context.go('/catalog'),
                    child: Container(
                      height: 46,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isClosed
                                ? 'Browse for Next Drop'
                                : 'Shop ${slot.code} Drop',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: Color(0xFF111827),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // "Complete the Drop" smart cart nudge when slot is still below minimum
          if (!isClosed && slot.remainingPaise > 0) ...[
            Builder(builder: (context) {
              final fillers = state.products
                  .where((p) => p.inStock && p.mrpPaise <= slot.remainingPaise)
                  .take(6)
                  .toList();
              if (fillers.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.amberSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: c.amber.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bolt_rounded, size: 17, color: c.amber),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${formatRupees(slot.remainingPaise)} left to unlock free drop',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: c.amber,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      SizedBox(
                        height: 62,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: fillers.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final p = fillers[i];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ProductArtwork(
                                      product: p, size: 42, radius: 9),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 88,
                                        child: Text(
                                          p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        formatRupees(p.mrpPaise),
                                        style: SabkeTheme.mono(
                                          context,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: c.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 6),
                                  PressScale(
                                    onTap: () => ref
                                        .read(sabkeProvider.notifier)
                                        .increment(p.id),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: c.brand,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'ADD',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],

          // Active Order Live Card
          if (myActiveOrders.isNotEmpty) ...[
            const SizedBox(height: 14),
            StaggerReveal(
              index: 3,
              child: PressScale(
                onTap: () => context.go('/orders'),
                child: SabkeCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderColor: c.brand.withValues(alpha: 0.3),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: c.brandSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(Icons.local_shipping_outlined,
                            size: 19, color: c.brand),
                      ),
                      const SizedBox(width: 11),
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
                              style: context.text.bodySmall
                                  ?.copyWith(fontSize: 11.5),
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

          // Visual 3-Column Aisle Grid with REAL product photos!
          StaggerReveal(
            index: 4,
            child: Row(
              children: [
                Text('Shop by category', style: context.text.titleMedium),
                const Spacer(),
                Text(
                  '${state.products.length} items',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 12,
              childAspectRatio: 0.86,
            ),
            itemCount: kCategories.length,
            itemBuilder: (context, i) {
              final cat = kCategories[i];
              final rep = _representativeFor(state.products, cat.slug);
              return StaggerReveal(
                index: i + 2,
                stepMs: 30,
                child: PressScale(
                  onTap: () => context.go('/catalog?cat=${cat.slug}'),
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.border, width: 1),
                            boxShadow: c.cardShadow,
                          ),
                          child: rep != null
                              ? ProductArtwork(
                                  product: rep,
                                  size: 80,
                                  expandWidth: true,
                                  radius: 12,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Popular right now merchandising strip
          if (favorites.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Text('Hostel favorites', style: context.text.titleMedium),
                const Spacer(),
                GestureDetector(
                  onTap: () => context.go('/catalog'),
                  child: Text(
                    'See all',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.brand,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: favorites.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final p = favorites[i];
                  return _HomeFavoriteCard(product: p);
                },
              ),
            ),
          ],

          // Order Again strip (Blinkit-style personalized reorder!)
          if (buyAgain.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Text('Order again', style: context.text.titleMedium),
                const Spacer(),
                Text(
                  'From past drops',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: buyAgain.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) =>
                    _HomeFavoriteCard(product: buyAgain[i]),
              ),
            ),
          ],

          // Recently Viewed strip
          if (recentlyViewed.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('Recently viewed', style: context.text.titleMedium),
            const SizedBox(height: 11),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentlyViewed.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) =>
                    _HomeFavoriteCard(product: recentlyViewed[i]),
              ),
            ),
          ],

          const SizedBox(height: 22),

          // Today's 3-slot schedule strip (show only the next 3 daily slots, never 6!)
          Builder(builder: (context) {
            final todaySlots = state.slots.take(3).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Today’s drop schedule', style: context.text.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < todaySlots.length; i++) ...[
                      Expanded(
                        child: _SlotMiniTile(
                          slot: todaySlots[i],
                          isActive: todaySlots[i].id == slot.id,
                        ),
                      ),
                      if (i < todaySlots.length - 1) const SizedBox(width: 9),
                    ],
                  ],
                ),
              ],
            );
          }),
        ],
        ),
      ),
    );
  }
}

class _HomeFavoriteCard extends ConsumerWidget {
  const _HomeFavoriteCard({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final qty = ref.watch(sabkeProvider.select((s) => s.qtyOf(product.id)));
    final ctrl = ref.read(sabkeProvider.notifier);

    return PressScale(
      scale: 0.98,
      enableHaptics: false,
      onTap: () => showProductDetailSheet(context, product),
      child: Container(
        width: 132,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: qty > 0 ? c.brand.withValues(alpha: 0.5) : c.border,
          ),
          boxShadow: c.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ProductArtwork(
                    product: product, size: 96, expandWidth: true, radius: 12),
                Positioned(
                  bottom: 5,
                  right: 5,
                  child: qty == 0
                      ? GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ctrl.increment(product.id);
                          },
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: c.brand,
                              borderRadius: BorderRadius.circular(9),
                              boxShadow: [
                                BoxShadow(
                                  color: c.brand.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.add_rounded,
                                size: 18, color: Colors.white),
                          ),
                        )
                      : Container(
                          height: 30,
                          decoration: BoxDecoration(
                            color: c.brand,
                            borderRadius: BorderRadius.circular(9),
                            boxShadow: [
                              BoxShadow(
                                color: c.brand.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.decrement(product.id);
                                },
                                child: const SizedBox(
                                  width: 26,
                                  height: 30,
                                  child: Icon(Icons.remove_rounded,
                                      size: 14, color: Colors.white),
                                ),
                              ),
                              Text(
                                '$qty',
                                style: SabkeTheme.mono(
                                  context,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  ctrl.increment(product.id);
                                },
                                child: const SizedBox(
                                  width: 26,
                                  height: 30,
                                  child: Icon(Icons.add_rounded,
                                      size: 14, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.18,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Text(
                  formatRupees(product.mrpPaise),
                  style: SabkeTheme.mono(context,
                      fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  product.variantLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: c.inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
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
      SlotStatus.open => 'Open now',
      SlotStatus.scheduled => 'Upcoming',
      SlotStatus.locked ||
      SlotStatus.ordered ||
      SlotStatus.delivering =>
        'Locked',
      SlotStatus.completed => 'Done',
      SlotStatus.cancelled => 'Cancelled',
    };
    final isOpen = slot.status == SlotStatus.open;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
      decoration: BoxDecoration(
        color: isActive ? c.brandSoft : c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? c.brand : c.border,
          width: isActive ? 1.4 : 1,
        ),
        boxShadow: isActive ? null : c.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatIstTime(slot.dropAt),
              maxLines: 1,
              softWrap: false,
              style: SabkeTheme.mono(
                context,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: isActive ? c.brand : c.ink,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOpen ? c.brand : c.inkMuted,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  stateLabel,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isOpen ? c.brand : c.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Locks ${formatIstTime(slot.cutoffAt)}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: c.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
