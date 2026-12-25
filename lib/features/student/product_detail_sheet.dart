import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/data/seed_catalog.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';

/// Opens the Blinkit / BigBasket-inspired Product Detail bottom sheet.
void showProductDetailSheet(BuildContext context, Product product) {
  HapticFeedback.selectionClick();
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ProductDetailSheet(initialProduct: product),
  );
}

class _ProductDetailSheet extends ConsumerStatefulWidget {
  const _ProductDetailSheet({required this.initialProduct});
  final Product initialProduct;

  @override
  ConsumerState<_ProductDetailSheet> createState() =>
      _ProductDetailSheetState();
}

class _ProductDetailSheetState extends ConsumerState<_ProductDetailSheet> {
  late Product _product;

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    Future.microtask(() {
      if (!mounted) return;
      ref.read(sabkeProvider.notifier).recordRecentlyViewed(_product.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);

    // Stay synced with live stock updates
    final liveProduct = state.products.firstWhere(
      (p) => p.id == _product.id,
      orElse: () => _product,
    );
    final qty = state.qtyOf(liveProduct.id);
    final slot = state.activeSlot;

    // Sibling variants / flavors from same brand (Blinkit/BigBasket pack switcher)
    final brandSiblings = state.products
        .where((p) =>
            p.brand.isNotEmpty &&
            p.brand.toLowerCase() == liveProduct.brand.toLowerCase())
        .toList();

    // Similar items in same aisle (excluding current brand)
    final similar = state.products
        .where((p) =>
            p.categorySlug == liveProduct.categorySlug &&
            p.id != liveProduct.id &&
            p.brand.toLowerCase() != liveProduct.brand.toLowerCase())
        .take(6)
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(SabkeRadii.sheet),
            ),
            border: Border(top: BorderSide(color: c.border, width: 1)),
          ),
          child: Column(
            children: [
              // Drag handle + favorite heart + close bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Row(
                  children: [
                    PopOnChange(
                      trigger: state.favoriteProductIds.contains(liveProduct.id),
                      peakScale: 1.32,
                      child: PressScale(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ctrl.toggleFavorite(liveProduct.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: AppMotion.easeOutExpo,
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: state.favoriteProductIds.contains(liveProduct.id)
                                ? c.dangerSoft
                                : c.surfaceSunken,
                            shape: BoxShape.circle,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Icon(
                              state.favoriteProductIds.contains(liveProduct.id)
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              key: ValueKey(
                                state.favoriteProductIds.contains(liveProduct.id),
                              ),
                              size: 19,
                              color: state.favoriteProductIds.contains(liveProduct.id)
                                  ? c.danger
                                  : c.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.borderStrong,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ),
                    PressScale(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c.surfaceSunken,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close_rounded, size: 18, color: c.ink),
                      ),
                    ),
                  ],
                ),
              ),

              // Scrollable body
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    // Hero pure-white photo showcase
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: AppMotion.easeOutExpo,
                      child: Stack(
                        key: ValueKey<String>(liveProduct.id),
                        children: [
                          ProductArtwork(
                            product: liveProduct,
                            size: 232,
                            expandWidth: true,
                          ),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Builder(builder: (context) {
                              final activeSlot = ref.watch(
                                sabkeProvider.select((s) => s.activeSlot),
                              );
                              final shopOnlyLocked = liveProduct.inStock &&
                                  activeSlot.isOnlineSlot &&
                                  liveProduct.isShopOnly;
                              return StatusPill(
                                label: !liveProduct.inStock
                                    ? 'Out of Stock'
                                    : (shopOnlyLocked
                                        ? '6–7 PM Shop Run Only'
                                        : 'In Stock'),
                                bg: !liveProduct.inStock
                                    ? c.dangerSoft
                                    : (shopOnlyLocked
                                        ? c.amberSoft
                                        : c.brandSoft),
                                fg: !liveProduct.inStock
                                    ? c.danger
                                    : (shopOnlyLocked ? c.amber : c.brand),
                                dotColor: !liveProduct.inStock
                                    ? c.danger
                                    : (shopOnlyLocked ? c.amber : c.brand),
                              );
                            }),
                          ),
                          Positioned(
                            bottom: 12,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xF5FFFFFF),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: const Color(0xFFE2DFD7), width: 1),
                              ),
                              child: Text(
                                liveProduct.variantLabel,
                                style: SabkeTheme.mono(
                                  context,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF161614),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Brand + Product Title
                    Text(
                      liveProduct.brand.toUpperCase(),
                      style: context.text.labelSmall?.copyWith(
                        color: c.brand,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      liveProduct.name,
                      style: context.text.headlineSmall?.copyWith(height: 1.18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${liveProduct.variantLabel} · ${categoryNameOf(liveProduct.categorySlug)}',
                      style: context.text.bodySmall,
                    ),

                    const SizedBox(height: 14),

                    // MRP & Zero-Fee Promise
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          formatRupees(liveProduct.mrpPaise),
                          style: SabkeTheme.mono(
                            context,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: c.brandSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Exact MRP · ₹0 fees',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.brand,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Delivery Slot Info Strip
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 18, color: c.inkSecondary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Drops in ${slot.label}',
                                  style: context.text.titleSmall,
                                ),
                                Text(
                                  'Delivered to your room via hostel lift · locks ${formatIstTime(slot.cutoffAt)}',
                                  style: context.text.bodySmall
                                      ?.copyWith(fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Brand variants / flavors switcher (Blinkit style)
                    if (brandSiblings.length > 1) ...[
                      const SizedBox(height: 20),
                      Text(
                        'OTHER ${liveProduct.brand.toUpperCase()} OPTIONS',
                        style: context.text.labelSmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: brandSiblings.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final sib = brandSiblings[i];
                            final active = sib.id == liveProduct.id;
                            return PressScale(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _product = sib);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 150,
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: active ? c.brandSoft : c.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: active ? c.brand : c.border,
                                    width: active ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    ProductArtwork(product: sib, size: 46),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sib.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              height: 1.15,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${sib.variantLabel} · ${formatRupees(sib.mrpPaise)}',
                                            style: SabkeTheme.mono(
                                              context,
                                              fontSize: 10.5,
                                              color: c.inkSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Product Details Grid
                    Text('PRODUCT DETAILS', style: context.text.labelSmall),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        children: [
                          _detailRow(context, 'Brand', liveProduct.brand),
                          const Divider(height: 16),
                          _detailRow(
                              context, 'Pack / Size', liveProduct.variantLabel),
                          const Divider(height: 16),
                          _detailRow(context, 'SKU Code', liveProduct.skuCode,
                              mono: true),
                          const Divider(height: 16),
                          _detailRow(context, 'Pricing',
                              'Printed MRP (Zero Markup)'),
                        ],
                      ),
                    ),

                    // Similar items row
                    if (similar.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('SIMILAR IN THIS AISLE',
                          style: context.text.labelSmall),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 138,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: similar.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 9),
                          itemBuilder: (_, i) {
                            final item = similar[i];
                            return PressScale(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _product = item);
                              },
                              child: Container(
                                width: 108,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: c.canvas,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ProductArtwork(
                                      product: item,
                                      size: 62,
                                      expandWidth: true,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        height: 1.15,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      formatRupees(item.mrpPaise),
                                      style: SabkeTheme.mono(
                                        context,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Sticky Bottom Action Bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  18,
                  12,
                  18,
                  MediaQuery.of(context).padding.bottom + 14,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border, width: 1)),
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          qty > 0 ? 'ITEM TOTAL' : 'MRP',
                          style: context.text.labelSmall
                              ?.copyWith(fontSize: 9.5),
                        ),
                        RollingInt(
                          value: (qty > 0 ? qty : 1) * liveProduct.mrpPaise,
                          duration: const Duration(milliseconds: 240),
                          builder: (_, val) => Text(
                            formatRupees(val),
                            style: SabkeTheme.mono(
                              context,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: !liveProduct.inStock
                          ? const SabkeButton(
                              label: 'Out of Stock',
                              variant: SabkeButtonVariant.secondary,
                              onPressed: null,
                            )
                          : (ref.watch(sabkeProvider.select((s) => s.activeSlot)).isOnlineSlot &&
                                  liveProduct.isShopOnly)
                              ? const SabkeButton(
                                  label: 'Only 6–7 PM Slot',
                                  variant: SabkeButtonVariant.secondary,
                                  onPressed: null,
                                )
                              : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: AppMotion.easeOutExpo,
                              child: qty == 0
                                  ? SabkeButton(
                                      key: const ValueKey('add-big'),
                                      label: 'Add to Cart',
                                      icon: Icons.add_rounded,
                                      onPressed: () {
                                        HapticFeedback.mediumImpact();
                                        ctrl.increment(liveProduct.id);
                                      },
                                    )
                                  : Container(
                                      key: const ValueKey('step-big'),
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: c.brand,
                                        borderRadius: BorderRadius.circular(
                                            SabkeRadii.control),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                ctrl.decrement(liveProduct.id);
                                              },
                                              child: const Center(
                                                child: Icon(
                                                  Icons.remove_rounded,
                                                  color: Colors.white,
                                                  size: 22,
                                                ),
                                              ),
                                            ),
                                          ),
                                          FlipText(
                                            text: '$qty in cart',
                                            style: SabkeTheme.mono(
                                              context,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                          Expanded(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                ctrl.increment(liveProduct.id);
                                              },
                                              child: const Center(
                                                child: Icon(
                                                  Icons.add_rounded,
                                                  color: Colors.white,
                                                  size: 22,
                                                ),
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
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(BuildContext context, String label, String val,
      {bool mono = false}) {
    final c = context.colors;
    return Row(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 12.5,
                color: c.inkSecondary,
                fontWeight: FontWeight.w500)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: mono
                ? SabkeTheme.code(context, fontSize: 12, color: c.ink)
                : TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700, color: c.ink),
          ),
        ),
      ],
    );
  }
}
