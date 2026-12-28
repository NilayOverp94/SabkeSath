import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/promo_config.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/platform_export.dart';
import '../../core/widgets/sabke_widgets.dart';
import 'promo_popups.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _qrBoundaryKey = GlobalKey();
  final _notesCtrl = TextEditingController();

  OosPreference _oosPref = OosPreference.swapSimilar;
  CheckoutIntent? _intent;
  OrderRecord? _submittedOrder;
  Uint8List? _screenshotBytes;
  String? _error;
  bool _savingQr = false;
  bool _submitting = false;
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
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmEmptyCart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty cart?'),
        content: const Text('This will remove all items from your cart.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: const Text('Remove all'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    ref.read(sabkeProvider.notifier).clearCart();
  }

  Future<void> _lockAndProceed() async {
    if (_submitting) return;
    final st = ref.read(sabkeProvider);
    // Deferred login: keep the entire cart intact and ask to sign in right here!
    if (st.profile == null) {
      ref.read(sabkeProvider.notifier).setPendingReturnRoute('/checkout');
      context.push('/login');
      return;
    }
    if (!st.isOnboarded) {
      ref.read(sabkeProvider.notifier).setPendingReturnRoute('/checkout');
      context.push('/onboarding');
      return;
    }
    final slot = st.activeSlot;
    if (!slot.isAcceptingOrders) {
      setState(() => _error = '${slot.label} is locked. Try again in the next drop.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final intent = await ref.read(sabkeProvider.notifier).createCheckoutIntentAsync();
      if (!mounted) return;
      setState(() {
        _error = null;
        _intent = intent;
      });
      HapticFeedback.mediumImpact();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<Uint8List?> _captureQrBytes() async {
    final boundary = _qrBoundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final img = await boundary.toImage(pixelRatio: 3.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _saveQr() async {
    final intent = _intent;
    if (intent == null) return;
    setState(() => _savingQr = true);
    try {
      final bytes = await _captureQrBytes();
      if (bytes == null || !mounted) return;
      final msg = await saveQrBytes(bytes, intent.orderCode);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      if (kIsWeb) {
        _showWebLongPressModal(bytes);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not save QR right now.'))),
      );
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  void _showWebLongPressModal(Uint8List bytes) {
    final dataUri = 'data:image/png;base64,${base64Encode(bytes)}';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save QR on iPhone'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'On iPhone Safari, tap & hold the QR image below → Save to Photos, or scan directly in GPay/PhonePe.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Image.network(dataUri, width: 200, height: 200),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickScreenshot() async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 75,
      );
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      if (!mounted) return;
      setState(() => _screenshotBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not pick screenshot. Please try again.'))),
      );
    }
  }

  Future<void> _submitOrder() async {
    if (_submitting) return;
    final intent = _intent;
    if (intent == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch.toString();
      final autoRef = nowMs.length >= 12
          ? nowMs.substring(nowMs.length - 12)
          : nowMs.padLeft(12, '0');
      final order = await ref.read(sabkeProvider.notifier).submitOrderAsync(
            intent: intent,
            rawUtr: autoRef,
            oosPreference: _oosPref,
            screenshotBytes: _screenshotBytes,
            notes: _notesCtrl.text,
          );
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _error = null;
        _submittedOrder = order;
      });
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      setState(() => _error = friendlyErrorMessage(e, fallback: 'Could not submit order. Please try again.'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          title: Text(
            _submittedOrder != null
                ? 'Order Placed'
                : (_intent != null ? 'Pay via UPI' : 'Review Cart'),
          ),
          actions: [
            if (_submittedOrder == null && _intent == null && state.cartCount > 0)
              TextButton(
                onPressed: _submitting ? null : _confirmEmptyCart,
                style: TextButton.styleFrom(
                  foregroundColor: c.danger,
                  textStyle: context.text.labelMedium,
                ),
                child: const Text('EMPTY CART'),
              ),
          ],
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (_submittedOrder != null) {
                context.go('/orders');
              } else if (_intent != null) {
                setState(() => _intent = null);
              } else {
                context.pop();
              }
            },
          ),
        ),
        body: AnimatedSwitcher(
          duration: AppMotion.reduced(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          switchInCurve: AppMotion.easeOutExpo,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
          child: _submittedOrder != null
              ? _ReceiptView(key: const ValueKey('receipt'), order: _submittedOrder!)
              : (_intent != null
                  ? _buildPaymentStage(state)
                  : _buildReviewStage(state)),
        ),
      ),
    );
  }

  Widget _buildReviewStage(SabkeState state) {
    final c = context.colors;
    final ctrl = ref.read(sabkeProvider.notifier);

    if (state.cartCount == 0) {
      return Center(
        key: const ValueKey('empty'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shopping_bag_outlined, size: 36, color: c.inkMuted),
              const SizedBox(height: 10),
              Text('Your cart is empty', style: context.text.titleMedium),
              const SizedBox(height: 14),
              SabkeButton(
                label: 'Browse Catalog',
                expand: false,
                onPressed: () => context.go('/catalog'),
              ),
            ],
          ),
        ),
      );
    }

    // Contextual "Before you checkout" pairings (Blinkit / Zepto style!)
    final inCartIds = state.cart.keys.toSet();
    final hasDrink = state.cartItems
        .any((ci) => ci.product.categorySlug == 'cold-drinks-energy');
    final targetCat = hasDrink ? 'chips-namkeen' : 'cold-drinks-energy';
    final pairings = state.products
        .where((p) =>
            p.inStock &&
            !inCartIds.contains(p.id) &&
            p.categorySlug == targetCat)
        .take(6)
        .toList();

    return ListView(
      key: const ValueKey('review'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: [
        // FREE Coke on ₹200+ Order Progress / Celebration Banner
        const FreeCokeCartBanner(),
        const SizedBox(height: 10),

        // Zepto/Blinkit-style Fee Savings Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: c.brandSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.brand.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Icon(Icons.savings_outlined, size: 19, color: c.brand),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Saving ~₹40 on this drop — ₹0 delivery, handling & small-cart fees.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.brand,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Delivery destination
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.elevator_outlined, size: 19, color: c.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.profile != null
                          ? '${state.profile!.hostelBlock} · Floor ${state.profile!.floorNumber} · Room ${state.profile!.roomNumber}'
                          : 'Sign in at next step to set your hostel room',
                      style: context.text.titleSmall,
                    ),
                    Text(
                      '${state.activeSlot.label} · Locks at ${formatIstTime(state.activeSlot.cutoffAt)}',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Cart lines
        SabkeCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < state.cartItems.length; i++) ...[
                _CartLineRow(
                  item: state.cartItems[i],
                  onDec: () => ctrl.decrement(state.cartItems[i].product.id),
                  onInc: () => ctrl.increment(state.cartItems[i].product.id),
                ),
                if (i < state.cartItems.length - 1 || state.customItems.isNotEmpty)
                  const Divider(height: 1),
              ],
              for (var i = 0; i < state.customItems.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusPill(
                                  label: 'Custom',
                                  bg: c.amberSoft,
                                  fg: c.amber,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    state.customItems[i].itemName,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Qty ${state.customItems[i].quantity} · max ${formatRupees(state.customItems[i].maxBudgetPaise)}',
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatRupees(state.customItems[i].lineTotalPaise),
                        style: SabkeTheme.mono(context, fontSize: 13.5),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, size: 18, color: c.inkMuted),
                        onPressed: () => ctrl.removeCustomItem(state.customItems[i].id),
                      ),
                    ],
                  ),
                ),
                if (i < state.customItems.length - 1) const Divider(height: 1),
              ],
              if (state.cartSubtotalPaise >= PromoConfig.freeCokeMinPaise) ...[
                const Divider(height: 1),
                _FreeCokeGiftRow(
                  cokeUrl: PromoConfig.resolveCokeImageUrl(state.products),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // "Before you checkout" contextual pairing carousel
        if (pairings.isNotEmpty) ...[
          Text(
            hasDrink ? 'PAIR WITH A SNACK' : 'ADD A COLD DRINK',
            style: context.text.labelSmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: pairings.length,
              separatorBuilder: (_, _) => const SizedBox(width: 9),
              itemBuilder: (_, i) {
                final p = pairings[i];
                return Container(
                  width: 112,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          ProductArtwork(
                              product: p,
                              size: 58,
                              expandWidth: true,
                              radius: 10),
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                ctrl.increment(p.id);
                              },
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: c.brand,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: const Icon(Icons.add_rounded,
                                    size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatRupees(p.mrpPaise),
                        style: SabkeTheme.mono(context,
                            fontSize: 11.5, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Mandatory OOS preference selector
        Text('IF AN ITEM IS OUT OF STOCK *', style: context.text.labelSmall),
        const SizedBox(height: 8),
        SlidingSegment<OosPreference>(
          options: OosPreference.values,
          value: _oosPref,
          onChanged: (v) => setState(() => _oosPref = v),
          labelBuilder: (v) =>
              v == OosPreference.swapSimilar ? 'Swap similar' : 'Refund to UPI',
          trackColor: c.surfaceSunken,
          thumbColor: c.surface,
          activeTextColor: c.ink,
          inactiveTextColor: c.inkSecondary,
          borderColor: c.border,
          height: 46,
        ),
        const SizedBox(height: 16),

        // Exact MRP bill summary
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _billRow('Items Subtotal (Exact MRP)', formatRupees(state.cartSubtotalPaise)),
              if (state.cartSubtotalPaise >= PromoConfig.freeCokeMinPaise) ...[
                const SizedBox(height: 8),
                _billRow('Coca-Cola (Offer ₹200+)', 'FREE', accent: c.brand),
              ],
              const SizedBox(height: 8),
              _billRow('Delivery & Handling', '₹0', accent: c.brand),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Total Payable', style: context.text.titleMedium),
                  const Spacer(),
                  Text(
                    formatRupees(state.cartSubtotalPaise),
                    style: SabkeTheme.mono(context, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: c.danger, fontSize: 13)),
        ],

        const SizedBox(height: 18),
        SabkeButton(
          label: state.profile == null
              ? 'Sign in to Pay · ${formatRupees(state.cartSubtotalPaise)}'
              : 'Generate UPI QR · ${formatRupees(state.cartSubtotalPaise)}',
          icon: state.profile == null
              ? Icons.login_rounded
              : Icons.qr_code_rounded,
          onPressed: _lockAndProceed,
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Prepaid only · Exact UPI details shown at the payment step',
            style: context.text.bodySmall?.copyWith(fontSize: 11.5),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentStage(SabkeState state) {
    final c = context.colors;
    final intent = _intent!;
    final rem = intent.cutoffAt.difference(_now);
    final isUrgent = rem.inMinutes < 2 && !rem.isNegative;

    return ListView(
      key: const ValueKey('pay'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        if (isUrgent)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.amberSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.amberFill.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  BreathingDot(color: c.amberFill, size: 7),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Last ${formatCountdown(rem)} to complete payment.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.amber,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Dynamic UPI QR card
        SabkeCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StatusPill(
                    label: intent.orderCode,
                    bg: c.surfaceSunken,
                    fg: c.ink,
                  ),
                  FlipText(
                    text: formatCountdown(rem),
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 14,
                      color: isUrgent ? c.amber : c.inkSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                formatRupees(intent.totalPayablePaise,
                    forceDecimals: intent.paisaOffsetPaise > 0),
                style: SabkeTheme.mono(
                  context,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (intent.paisaOffsetPaise > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Includes ${intent.paisaOffsetPaise}p unique verification discount — pay exact amount!',
                    style: TextStyle(fontSize: 11.5, color: c.brand, fontWeight: FontWeight.w600),
                  ),
                ),
              const SizedBox(height: 14),
              // Always keep crisp white QR background for reliable scanning
              RepaintBoundary(
                key: _qrBoundaryKey,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2DFD7), width: 1),
                  ),
                  child: QrImageView(
                    data: intent.upiUri,
                    version: QrVersions.auto,
                    size: 196,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF161614),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF161614),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SabkeButton(
                      label: _savingQr ? 'Saving...' : 'Save QR',
                      icon: Icons.download_rounded,
                      variant: SabkeButtonVariant.secondary,
                      height: 44,
                      onPressed: _savingQr ? null : _saveQr,
                    ),
                  ),
                  if (!kIsWeb) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: SabkeButton(
                        label: 'Open UPI App',
                        icon: Icons.open_in_new_rounded,
                        variant: SabkeButtonVariant.ink,
                        height: 44,
                        onPressed: () async {
                          final uri = Uri.parse(intent.upiUri);
                          try {
                            final opened = await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                            if (!opened && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not open UPI app directly. Use Save QR or Copy UPI ID.',
                                  ),
                                ),
                              );
                            }
                          } catch (_) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'No UPI app handled this link. Save QR or Copy UPI ID instead.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('UPI ID', style: context.text.labelSmall),
                        const SizedBox(height: 2),
                        Text(
                          intent.merchantUpiId,
                          style: SabkeTheme.mono(context, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  CopyPill(valueToCopy: intent.merchantUpiId, label: 'Copy UPI'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('EXACT AMOUNT', style: context.text.labelSmall),
                        const SizedBox(height: 2),
                        Text(
                          '₹${formatExactAmount(intent.totalPayablePaise)}',
                          style: SabkeTheme.mono(context, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  CopyPill(
                    valueToCopy: formatExactAmount(intent.totalPayablePaise),
                    label: 'Copy Amt',
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Optional screenshot + delivery instructions (no manual UTR needed!)
        SabkeCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.brandSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    Icon(Icons.notifications_active_outlined,
                        size: 18, color: c.brand),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'After paying the exact amount, tap below. We’ll notify you as soon as your order is confirmed or cancelled.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: c.brand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PressScale(
                onTap: _pickScreenshot,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _screenshotBytes != null ? c.brand : c.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _screenshotBytes != null
                            ? Icons.check_circle_rounded
                            : Icons.upload_file_rounded,
                        size: 18,
                        color: _screenshotBytes != null ? c.brand : c.inkSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _screenshotBytes != null
                              ? 'Payment screenshot attached'
                              : 'Attach payment screenshot (optional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _screenshotBytes != null ? c.brand : c.inkSecondary,
                          ),
                        ),
                      ),
                      if (_screenshotBytes != null)
                        GestureDetector(
                          onTap: () => setState(() => _screenshotBytes = null),
                          child: Icon(Icons.close_rounded, size: 17, color: c.inkMuted),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Blinkit-style 1-tap delivery instruction chips
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in const [
                    'Leave at door',
                    'Call before knocking',
                    'Ring softly',
                    'Hand to roommate',
                  ])
                    PressScale(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _notesCtrl.text = preset);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _notesCtrl.text == preset
                              ? c.brandSoft
                              : c.surfaceSunken,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _notesCtrl.text == preset
                                ? c.brand
                                : c.border,
                          ),
                        ),
                        child: Text(
                          preset,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _notesCtrl.text == preset
                                ? c.brand
                                : c.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Optional note (e.g., call before knocking)',
                ),
              ),
            ],
          ),
        ),

        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.dangerSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _error!,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.danger),
            ),
          ),
        ],

        const SizedBox(height: 18),
        SabkeButton(
          label: 'I Have Paid — Submit Order',
          icon: Icons.check_rounded,
          onPressed: _submitOrder,
        ),
      ],
    );
  }

  Widget _billRow(String label, String value, {Color? accent}) {
    final c = context.colors;
    return Row(
      children: [
        Text(label, style: context.text.bodySmall?.copyWith(color: c.inkSecondary)),
        const Spacer(),
        Text(
          value,
          style: SabkeTheme.mono(
            context,
            fontSize: 13.5,
            color: accent ?? c.ink,
          ),
        ),
      ],
    );
  }
}

class _CartLineRow extends StatelessWidget {
  const _CartLineRow({
    required this.item,
    required this.onDec,
    required this.onInc,
  });

  final CartItem item;
  final VoidCallback onDec;
  final VoidCallback onInc;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          ProductArtwork(product: item.product, size: 42),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.product.name, style: context.text.titleSmall),
                Text(
                  '${item.product.variantLabel} · ${formatRupees(item.product.mrpPaise)}',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          Container(
            height: 30,
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: onDec,
                  child: const SizedBox(width: 26, child: Icon(Icons.remove_rounded, size: 14)),
                ),
                Text('${item.quantity}', style: SabkeTheme.mono(context, fontSize: 12)),
                GestureDetector(
                  onTap: onInc,
                  child: const SizedBox(width: 26, child: Icon(Icons.add_rounded, size: 14)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            child: Text(
              formatRupees(item.lineTotalPaise),
              textAlign: TextAlign.right,
              style: SabkeTheme.mono(context, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _FreeCokeGiftRow extends StatelessWidget {
  const _FreeCokeGiftRow({this.cokeUrl});
  final String? cokeUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.isDark ? const Color(0xFF2B1719) : const Color(0xFFFEECEE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: cokeUrl != null
                ? CachedNetworkImage(
                    imageUrl: cokeUrl!,
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => const Icon(
                      Icons.local_drink_rounded,
                      size: 20,
                      color: Color(0xFFDC2626),
                    ),
                  )
                : const Icon(
                    Icons.local_drink_rounded,
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  PromoConfig.freeCokeName,
                  style: context.text.titleSmall,
                ),
                Text(
                  'Qty 1 · Offer ₹200+',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            child: Text(
              'FREE',
              textAlign: TextAlign.right,
              style: SabkeTheme.mono(
                context,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: c.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptView extends StatelessWidget {
  const _ReceiptView({super.key, required this.order});
  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: StaggerReveal(
          child: SabkeCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: c.brandSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AnimatedCheckPath(
                      checked: true,
                      color: c.brand,
                      size: 32,
                      strokeWidth: 3.2,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Order Submitted', style: context.text.headlineSmall),
                const SizedBox(height: 6),
                Text(
                  'We’ll verify your payment before the ${order.slotLabel} cutoff and update your tracker live.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _row(context, 'Order Code', order.orderCode),
                      const SizedBox(height: 8),
                      _row(context, 'Amount Paid', formatRupees(order.totalPayablePaise)),
                      const SizedBox(height: 8),
                      _row(context, 'Drop Room', 'Room ${order.roomTag}'),
                      if (order.items.any((i) => i.unitPricePaise == 0)) ...[
                        const SizedBox(height: 8),
                        _row(context, 'Coca-Cola (Offer ₹200+)', 'FREE'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SabkeButton(
                  label: 'Track Order Live',
                  onPressed: () => context.go('/orders'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String val) {
    final c = context.colors;
    return Row(
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, color: c.inkSecondary)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: SabkeTheme.mono(context, fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}
