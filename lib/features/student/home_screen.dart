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
  AppUpdateInfo? _update;
  bool _dismissedUpdate = false;

  @override
  void initState() {
    super.initState();
    UpdateChecker.checkForUpdate().then((info) {
      if (mounted && info != null) {
        setState(() => _update = info);
      }
    });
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
        ...state.products.where((p) => p.skuCode == sku && p.isAvailableForSlot(slot)),
    ];

    final byId = {for (final p in state.products) p.id: p};

    // Order Again shelf from signed-in student's previous orders (Blinkit-style)
    final buyAgainIds = <String>{};
    if (state.profile != null) {
      for (final o in state.orders) {
        if (o.userId != state.profile!.id) continue;
        for (final it in o.items) {
          if (!it.isCustom && byId[it.productId]?.isAvailableForSlot(slot) == true) {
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
        .where((p) => p.isAvailableForSlot(slot))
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
                      child: CyclingSearchHint(
                        hints: const [
                          'Search "spicy chips"...',
                          'Search "midnight maggi"...',
                          'Search "cold coffee"...',
                          'Search "under ₹30"...',
                          'Search "all nighter"...',
                        ],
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

          // Subtle Upcoming Drops strip (no black hero box, no timer, no min-order bar)
          StaggerReveal(
            index: 2,
            child: Builder(builder: (context) {
              // Show upcoming unique drop times cleanly without clutter.
              final seen = <String>{};
              final upcoming = <DeliverySlot>[];
              for (final s in state.slots) {
                if (seen.add(s.code)) upcoming.add(s);
                if (upcoming.length >= 4) break;
              }
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border, width: 1),
                  boxShadow: c.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        BreathingDot(
                          color: c.brand,
                          size: 6,
                          active: true,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'UPCOMING DROPS',
                          style: context.text.labelSmall?.copyWith(
                            fontSize: 10,
                            letterSpacing: 0.7,
                            color: c.inkSecondary,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: slot.minPoolPaise > 0
                                ? c.amberSoft
                                : c.brandSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            slot.minPoolPaise > 0
                                ? '${formatRupees(slot.minPoolPaise)} hostel pool · Online'
                                : 'No min · Shop run',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color:
                                  slot.minPoolPaise > 0 ? c.amber : c.brand,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 58,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.hardEdge,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 2, vertical: 3),
                        itemCount: upcoming.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 9),
                        itemBuilder: (_, i) {
                          final s = upcoming[i];
                          final selected = s.id == slot.id;
                          final capTag = s.minPoolPaise > 0
                              ? '${formatRupees(s.minPoolPaise)} pool'
                              : 'No min';
                          return PressScale(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(sabkeProvider.notifier)
                                  .selectSlot(s.id);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: AppMotion.easeOutExpo,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: selected ? c.brandSoft : c.canvas,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: selected ? c.brand : c.border,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatIstTime(s.dropAt),
                                    style: SabkeTheme.mono(
                                      context,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: selected ? c.brand : c.ink,
                                    ),
                                  ),
                                  Text(
                                    'Locks ${formatIstTime(s.cutoffAt)} · $capTag',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? c.brand.withValues(alpha: 0.85)
                                          : c.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (slot.minPoolPaise > 0) ...[
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 13,
                            color: c.amber,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              slot.isUnlocked
                                  ? 'Hostel pool unlocked (${formatRupees(slot.verifiedTotalPaise)} combined) — order any amount!'
                                  : 'Combined hostel pool: ${formatRupees(slot.verifiedTotalPaise)} / ${formatRupees(slot.minPoolPaise)} (${formatRupees(slot.remainingPaise)} left · order any amount)',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: c.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
          ),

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

          const SizedBox(height: 18),

          // Blinkit-style horizontally scrollable icon-top category strip (no orphan grid slots)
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
          const SizedBox(height: 10),
          StaggerReveal(
            index: 5,
            child: Container(
              height: 92,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border, width: 1),
                boxShadow: c.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                itemCount: kCategories.length + 1,
                itemBuilder: (context, i) {
                  final isAll = i == 0;
                  final cat = isAll ? null : kCategories[i - 1];
                  final rep =
                      isAll ? null : _representativeFor(state.products, cat!.slug);
                  final label = isAll ? 'All' : cat!.shortLabel;
                  return PressScale(
                    scale: 0.94,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      context.go(isAll ? '/catalog' : '/catalog?cat=${cat!.slug}');
                    },
                    child: Container(
                      width: 76,
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                      decoration: BoxDecoration(
                        color: isAll
                            ? c.brandSoft.withValues(alpha: 0.7)
                            : Colors.transparent,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(14)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isAll
                                  ? c.brand.withValues(alpha: 0.14)
                                  : c.canvas,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isAll
                                    ? c.brand.withValues(alpha: 0.25)
                                    : c.border,
                                width: 0.9,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: isAll
                                ? Icon(
                                    Icons.shopping_basket_rounded,
                                    size: 22,
                                    color: c.brand,
                                  )
                                : (rep != null
                                    ? ProductArtwork(
                                        product: rep,
                                        size: 44,
                                        radius: 12,
                                      )
                                    : const SizedBox.shrink()),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              letterSpacing: -0.1,
                              fontWeight:
                                  isAll ? FontWeight.w800 : FontWeight.w600,
                              color: isAll ? c.brand : c.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Container(
                            height: 3,
                            width: isAll ? 42 : 0,
                            decoration: BoxDecoration(
                              color: c.brand,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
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

    return PopOnChange(
      trigger: qty,
      peakScale: 1.045,
      child: PressScale(
        scale: 0.95,
        enableHaptics: false,
        onTap: () => showProductDetailSheet(context, product),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: AppMotion.easeOutExpo,
          width: 132,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: qty > 0 ? c.brand.withValues(alpha: 0.6) : c.border,
              width: qty > 0 ? 1.5 : 1,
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
      ),
    );
  }
}
