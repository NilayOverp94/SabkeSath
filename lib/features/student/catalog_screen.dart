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
import '../../core/utils/semantic_search.dart';
import '../../core/widgets/sabke_widgets.dart';
import 'product_detail_sheet.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key, this.initialCategory});
  final String? initialCategory;

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _searchCtrl = TextEditingController();
  late String _selectedCategory;
  String _sortMode = 'default'; // default | price_asc | price_desc
  bool _inStockOnly = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? 'all';
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != null &&
        widget.initialCategory != oldWidget.initialCategory) {
      _selectedCategory = widget.initialCategory!;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openCustomItemSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _CustomItemSheet(),
    );
  }

  Product? _catThumb(List<Product> products, String slug) {
    final m = products.where((p) => p.categorySlug == slug).toList();
    return m.isEmpty ? null : m.first;
  }

  void _openSortSheet() {
    final c = context.colors;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 14, 20, MediaQuery.of(ctx).padding.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.borderStrong,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Sort & filter', style: ctx.text.headlineSmall),
              const SizedBox(height: 12),
              for (final (key, label) in const [
                ('default', 'Recommended'),
                ('price_asc', 'Price: Low to High'),
                ('price_desc', 'Price: High to Low'),
              ]) ...[
                SabkeButton(
                  label: label,
                  icon: _sortMode == key ? Icons.check_rounded : null,
                  variant: _sortMode == key
                      ? SabkeButtonVariant.ink
                      : SabkeButtonVariant.secondary,
                  height: 44,
                  onPressed: () {
                    setState(() => _sortMode = key);
                    Navigator.pop(ctx);
                  },
                ),
                const SizedBox(height: 8),
              ],
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text('Hide out-of-stock items',
                        style: ctx.text.titleSmall),
                  ),
                  Switch(
                    value: _inStockOnly,
                    activeThumbColor: c.brand,
                    onChanged: (v) {
                      setModal(() => _inStockOnly = v);
                      setState(() => _inStockOnly = v);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final query = _searchCtrl.text.trim();

    final categoryScoped = state.products.where((p) {
      if (_inStockOnly && !p.inStock) return false;
      if (_selectedCategory == 'saved') {
        return state.favoriteProductIds.contains(p.id);
      }
      if (_selectedCategory != 'all' && p.categorySlug != _selectedCategory) {
        return false;
      }
      return true;
    }).toList();

    final searched = query.isEmpty
        ? categoryScoped
        : SemanticCatalogSearch.filter(
            _selectedCategory == 'all'
                ? state.products
                    .where((p) => !_inStockOnly || p.inStock)
                    .toList()
                : categoryScoped,
            query,
          );

    final activeSlot = state.activeSlot;
    final originalIdx = {
      for (var i = 0; i < searched.length; i++) searched[i].id: i,
    };
    final filtered = List<Product>.from(searched);
    int availabilityRank(Product p) {
      if (p.isAvailableForSlot(activeSlot)) return 0; // orderable right now
      if (p.inStock) return 1; // 6–7 PM only (locked on online slot)
      return 2; // out of stock
    }

    filtered.sort((a, b) {
      final cmp = availabilityRank(a).compareTo(availabilityRank(b));
      if (cmp != 0) return cmp;
      if (_sortMode == 'price_asc') {
        final pCmp = a.mrpPaise.compareTo(b.mrpPaise);
        if (pCmp != 0) return pCmp;
      } else if (_sortMode == 'price_desc') {
        final pCmp = b.mrpPaise.compareTo(a.mrpPaise);
        if (pCmp != 0) return pCmp;
      }
      return (originalIdx[a.id] ?? 0).compareTo(originalIdx[b.id] ?? 0);
    });

    return SafeArea(
      child: Column(
        children: [
          // Crisp elevated white header
          Container(
            color: c.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Text('Categories', style: context.text.headlineSmall),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: c.surfaceSunken,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${filtered.length}',
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 11,
                          color: c.inkSecondary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    PressScale(
                      onTap: _openCustomItemSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: c.brandSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, size: 15, color: c.brand),
                            const SizedBox(width: 3),
                            Text(
                              'Request item',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.brand,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: context.text.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Try "spicy", "all nighter", "under 30"...',
                    prefixIcon:
                        Icon(Icons.search_rounded, size: 20, color: c.inkMuted),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close_rounded,
                                size: 18, color: c.inkMuted),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                ),
                if (query.isEmpty) ...[
                  const SizedBox(height: 9),
                  SizedBox(
                    height: 30,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final (label, intentQuery)
                            in SemanticCatalogSearch.quickIntents)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: PressScale(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _searchCtrl.text = intentQuery;
                                _searchCtrl.selection =
                                    TextSelection.fromPosition(
                                  TextPosition(offset: intentQuery.length),
                                );
                                setState(() => _selectedCategory = 'all');
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 11),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: c.canvas,
                                  borderRadius: BorderRadius.circular(999),
                                  border:
                                      Border.all(color: c.border, width: 0.9),
                                ),
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.inkSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const Divider(height: 1),

          // Blinkit-style horizontally scrollable icon-above-label category strip
          Container(
            height: 86,
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(
                bottom: BorderSide(color: c.border, width: 1),
              ),
            ),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                _catChip('all', 'All', null),
                if (state.favoriteProductIds.isNotEmpty ||
                    _selectedCategory == 'saved')
                  _catChip('saved', 'Saved', null),
                for (final cat in kCategories)
                  _catChip(
                    cat.slug,
                    cat.shortLabel,
                    _catThumb(state.products, cat.slug),
                  ),
                // Sort / filter tab tucked cleanly at the end of the rail
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: PressScale(
                    onTap: _openSortSheet,
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (_sortMode != 'default' || _inStockOnly)
                                  ? c.brandSoft
                                  : c.canvas,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (_sortMode != 'default' || _inStockOnly)
                                    ? c.brand
                                    : c.border,
                              ),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: (_sortMode != 'default' || _inStockOnly)
                                  ? c.brand
                                  : c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sort',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: (_sortMode != 'default' || _inStockOnly)
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: (_sortMode != 'default' || _inStockOnly)
                                  ? c.brand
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
          ),
          const SizedBox(height: 8),

          if (state.customItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.brandSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 15, color: c.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${state.customItems.length} custom request(s) added to cart',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.brand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 2-column flagship quick-commerce grid
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: c.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.border),
                            ),
                            child: Icon(Icons.search_off_rounded,
                                size: 26, color: c.inkMuted),
                          ),
                          const SizedBox(height: 12),
                          Text('Couldn’t find that item',
                              style: context.text.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            'Add it as a custom request with your max budget.',
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          SabkeButton(
                            label: 'Request Custom Item',
                            expand: false,
                            onPressed: _openCustomItemSheet,
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: c.brand,
                    onRefresh: () =>
                        ref.read(sabkeProvider.notifier).refreshLiveData(),
                    child: GridView.builder(
                      key: ValueKey<String>(
                          '${_selectedCategory}_${query}_${_sortMode}_$_inStockOnly'),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        state.cartCount > 0 ? 174 : 102,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 11,
                        mainAxisSpacing: 11,
                        childAspectRatio: 0.67,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        return StaggerReveal(
                          index: index,
                          stepMs: 24,
                          offsetY: 10,
                          child: _ProductTile(product: filtered[index]),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _catChip(String slug, String label, Product? thumb) {
    final c = context.colors;
    final selected = _selectedCategory == slug;
    final reduced = AppMotion.reduced(context);

    Widget buildIcon() {
      if (thumb != null) {
        return Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: selected ? c.surface : c.canvas,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? c.brand.withValues(alpha: 0.25) : c.border,
              width: 0.9,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ProductArtwork(product: thumb, size: 42, radius: 12),
        );
      }
      final isSaved = slug == 'saved';
      return Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: selected ? c.brand.withValues(alpha: 0.14) : c.canvas,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? c.brand.withValues(alpha: 0.25) : c.border,
            width: 0.9,
          ),
        ),
        child: Icon(
          isSaved ? Icons.favorite_rounded : Icons.shopping_basket_rounded,
          size: 22,
          color: isSaved ? c.danger : c.brand,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: PressScale(
        scale: 0.94,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedCategory = slug);
        },
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
          curve: AppMotion.easeOutExpo,
          width: 72,
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          decoration: BoxDecoration(
            color: selected ? c.brandSoft.withValues(alpha: 0.75) : Colors.transparent,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AnimatedScale(
                duration:
                    reduced ? Duration.zero : const Duration(milliseconds: 240),
                curve: Curves.easeOutBack,
                scale: selected ? 1.08 : 1.0,
                child: buildIcon(),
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
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? c.brand : c.inkSecondary,
                ),
              ),
              const SizedBox(height: 7),
              AnimatedContainer(
                duration:
                    reduced ? Duration.zero : const Duration(milliseconds: 220),
                curve: AppMotion.easeOutExpo,
                height: 3,
                width: selected ? 44 : 0,
                decoration: BoxDecoration(
                  color: c.brand,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductTile extends ConsumerWidget {
  const _ProductTile({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final qty = ref.watch(sabkeProvider.select((s) => s.qtyOf(product.id)));
    final activeSlot = ref.watch(sabkeProvider.select((s) => s.activeSlot));
    final ctrl = ref.read(sabkeProvider.notifier);
    final shopOnlyLocked = product.inStock && activeSlot.isOnlineSlot && product.isShopOnly;
    final canOrder = product.inStock && !shopOnlyLocked;

    return AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: canOrder ? 1.0 : 0.58,
      child: PopOnChange(
        trigger: qty,
        peakScale: 1.035,
        child: PressScale(
          scale: 0.96,
          enableHaptics: false,
          onTap: () => showProductDetailSheet(context, product),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: AppMotion.easeOutExpo,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: qty > 0 ? c.brand.withValues(alpha: 0.55) : c.border,
                width: qty > 0 ? 1.5 : 1,
              ),
              boxShadow: c.cardShadow,
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Studio photo stage + floating pack size & tucked ADD pill
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ProductArtwork(
                    product: product,
                    size: 124,
                    expandWidth: true,
                    radius: 13,
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6.5, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xF5FFFFFF),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: const Color(0xFFE5E7EB), width: 0.8),
                      ),
                      child: Text(
                        product.variantLabel,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ),
                  if (!canOrder)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: shopOnlyLocked ? c.amber : c.danger,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              shopOnlyLocked ? '6–7 PM ONLY' : 'OUT OF STOCK',
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                product.brand.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.45,
                  color: c.inkMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall
                    ?.copyWith(height: 1.2, fontSize: 13),
              ),
              const Spacer(),
              Row(
                children: [
                  Text(
                    formatRupees(product.mrpPaise),
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (canOrder)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: AppMotion.easeOutExpo,
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: qty == 0
                          ? PressScale(
                              key: const ValueKey('add'),
                              onTap: () => ctrl.increment(product.id),
                              child: Container(
                                height: 33,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: c.brandSoft,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: c.brand,
                                    width: 1.3,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'ADD',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                      color: c.brand,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              key: const ValueKey('stepper'),
                              height: 33,
                              decoration: BoxDecoration(
                                color: c.brand,
                                borderRadius: BorderRadius.circular(10),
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
                                      width: 28,
                                      height: 33,
                                      child: Icon(Icons.remove_rounded,
                                          size: 16, color: Colors.white),
                                    ),
                                  ),
                                  FlipText(
                                    text: '$qty',
                                    style: SabkeTheme.mono(
                                      context,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      ctrl.increment(product.id);
                                    },
                                    child: const SizedBox(
                                      width: 28,
                                      height: 33,
                                      child: Icon(Icons.add_rounded,
                                          size: 16, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                ],
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _CustomItemSheet extends ConsumerStatefulWidget {
  const _CustomItemSheet();

  @override
  ConsumerState<_CustomItemSheet> createState() => _CustomItemSheetState();
}

class _CustomItemSheetState extends ConsumerState<_CustomItemSheet> {
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  int _qty = 1;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _budgetCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final budget = double.tryParse(_budgetCtrl.text.trim()) ?? 0;
    final url = _urlCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Enter the item name.');
      return;
    }
    if (budget <= 0 || budget > 5000) {
      setState(() => _error = 'Enter a max budget between ₹1 and ₹5000.');
      return;
    }
    if (url.isNotEmpty &&
        !url.startsWith('http://') &&
        !url.startsWith('https://')) {
      setState(() => _error = 'Link must start with https://');
      return;
    }
    ref.read(sabkeProvider.notifier).addCustomItem(
          itemName: name,
          brandDetails: _brandCtrl.text,
          quantity: _qty,
          maxBudgetPaise: (budget * 100).round(),
          productUrl: url,
        );
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Request a custom item', style: context.text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Not listed here? Share the details & max budget — we’ll grab it on Zepto/Blinkit if available.',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('ITEM NAME *', style: context.text.labelSmall),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              decoration:
                  const InputDecoration(hintText: 'e.g. Amul Dark Chocolate 150g'),
            ),
            const SizedBox(height: 12),
            Text('BRAND / FLAVOR DETAILS', style: context.text.labelSmall),
            const SizedBox(height: 6),
            TextField(
              controller: _brandCtrl,
              decoration:
                  const InputDecoration(hintText: 'e.g. 55% cocoa, single bar'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('MAX BUDGET (₹) *', style: context.text.labelSmall),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _budgetCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(hintText: '180'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('QTY', style: context.text.labelSmall),
                    const SizedBox(height: 6),
                    Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: c.surfaceSunken,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_rounded, size: 18),
                            onPressed:
                                _qty > 1 ? () => setState(() => _qty--) : null,
                          ),
                          Text('$_qty',
                              style: SabkeTheme.mono(context, fontSize: 15)),
                          IconButton(
                            icon: const Icon(Icons.add_rounded, size: 18),
                            onPressed: () => setState(() => _qty++),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('OPTIONAL ZEPTO / BLINKIT LINK',
                style: context.text.labelSmall),
            const SizedBox(height: 6),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'https://...'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: c.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            SabkeButton(
              label: 'Add Request to Cart',
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
