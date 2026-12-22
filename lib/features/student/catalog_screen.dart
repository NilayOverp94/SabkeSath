import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      isScrollControlled: true,
      builder: (_) => const _CustomItemSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final query = _searchCtrl.text.trim();
    final categoryScoped = state.products.where((p) {
      if (_selectedCategory != 'all' && p.categorySlug != _selectedCategory) {
        return false;
      }
      return true;
    }).toList();
    final filtered = query.isEmpty
        ? categoryScoped
        : SemanticCatalogSearch.filter(
            // Semantic search scans all aisles when user searches by intent!
            _selectedCategory == 'all' ? state.products : categoryScoped,
            query,
          );

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Text('Catalog', style: context.text.headlineSmall),
                const Spacer(),
                PressScale(
                  onTap: _openCustomItemSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.borderStrong, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 15, color: c.ink),
                        const SizedBox(width: 4),
                        Text(
                          'Custom item',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Search input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: context.text.bodyMedium,
              decoration: InputDecoration(
                hintText: 'Try "spicy", "all nighter", "under 30", "maggi"...',
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.inkMuted),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded, size: 18, color: c.inkMuted),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Quick semantic intent chips
          if (query.isEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 30,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (label, intentQuery) in SemanticCatalogSearch.quickIntents)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: PressScale(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _searchCtrl.text = intentQuery;
                          _searchCtrl.selection = TextSelection.fromPosition(
                            TextPosition(offset: intentQuery.length),
                          );
                          setState(() => _selectedCategory = 'all');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.surfaceSunken,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.border, width: 0.9),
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

          const SizedBox(height: 10),

          // Category chips rail
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _catChip('all', 'All (${state.products.length})'),
                for (final cat in kCategories)
                  _catChip(cat.slug, cat.shortLabel),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Custom items indicator if any added
          if (state.customItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        '${state.customItems.length} custom request(s) in your cart',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.brand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Product grid
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_off_rounded,
                              size: 32, color: c.inkMuted),
                          const SizedBox(height: 10),
                          Text(
                            'Not in our curated catalog yet.',
                            style: context.text.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Add it as a Custom Item Request with your max budget.',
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
                : GridView.builder(
                    key: ValueKey<String>(_selectedCategory),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      2,
                      16,
                      state.cartCount > 0 ? 92 : 24,
                    ),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.68,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final product = filtered[index];
                      return StaggerReveal(
                        index: index,
                        stepMs: 28,
                        offsetY: 10,
                        child: _ProductTile(product: product),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _catChip(String slug, String label) {
    final c = context.colors;
    final selected = _selectedCategory == slug;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PressScale(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedCategory = slug);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: AppMotion.easeOutExpo,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.ink : c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? c.ink : c.border,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? c.surface : c.inkSecondary,
            ),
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
    final ctrl = ref.read(sabkeProvider.notifier);

    return AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: product.inStock ? 1.0 : 0.52,
      child: PressScale(
        scale: 0.985,
        enableHaptics: false,
        onTap: () => showProductDetailSheet(context, product),
        child: SabkeCard(
        padding: const EdgeInsets.all(10),
        borderColor: qty > 0 ? c.brand.withValues(alpha: 0.45) : c.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ProductArtwork(product: product, size: 112, expandWidth: true),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xF0FFFFFF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFE2DFD7), width: 0.8),
                    ),
                    child: Text(
                      product.variantLabel,
                      style: SabkeTheme.mono(
                        context,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF57554E),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall?.copyWith(height: 1.22, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              product.brand,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: c.inkMuted),
            ),
            const Spacer(),
            Row(
              children: [
                Text(
                  formatRupees(product.mrpPaise),
                  style: SabkeTheme.mono(
                    context,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (!product.inStock)
                  Text(
                    'OOS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: c.danger,
                    ),
                  )
                else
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
                              height: 32,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: c.brand,
                                  width: 1.2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'ADD',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: c.brand,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Container(
                            key: const ValueKey('stepper'),
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.brand,
                              borderRadius: BorderRadius.circular(8),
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
                                    height: 32,
                                    child: Icon(Icons.remove_rounded,
                                        size: 16, color: Colors.white),
                                  ),
                                ),
                                FlipText(
                                  text: '$qty',
                                  style: SabkeTheme.mono(
                                    context,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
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
                                    height: 32,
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
      setState(() => _error = 'Enter a realistic max budget between ₹1 and ₹5000.');
      return;
    }
    if (url.isNotEmpty && !url.startsWith('http://') && !url.startsWith('https://')) {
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
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Custom Item Request', style: context.text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Not on our list? Share the name & max budget — we’ll grab it on Zepto/Blinkit if available.',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Item name *',
                hintText: 'e.g. Amul Dark Chocolate 150g',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _brandCtrl,
              decoration: const InputDecoration(
                labelText: 'Brand / flavor details',
                hintText: 'e.g. 55% cocoa, single bar',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _budgetCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Max budget (₹) *',
                      hintText: '180',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                      ),
                      Text(
                        '$_qty',
                        style: SabkeTheme.mono(context, fontSize: 15),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        onPressed: () => setState(() => _qty++),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Optional Zepto / Blinkit link',
                hintText: 'https://...',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: c.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            SabkeButton(
              label: 'Add Custom Request to Cart',
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
