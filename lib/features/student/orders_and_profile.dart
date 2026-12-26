import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/update_checker.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/sabke_widgets.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  int _tab = 0; // 0 active, 1 past
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _handleReorder(BuildContext context, OrderRecord order) {
    final added = ref.read(sabkeProvider.notifier).reorderFrom(order);
    if (added > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added $added item(s) to cart!')),
      );
      context.push('/checkout');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Items from this order are currently out of stock.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    if (state.profile == null) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SabkeCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.receipt_long_rounded,
                        size: 26, color: c.brand),
                  ),
                  const SizedBox(height: 14),
                  Text('Track your hostel drops',
                      style: context.text.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Sign in to see live verification status, order codes, and past drops.',
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  SabkeButton(
                    label: 'Sign In / Create Account',
                    onPressed: () {
                      ref
                          .read(sabkeProvider.notifier)
                          .setPendingReturnRoute('/orders');
                      context.push('/login');
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final byId = {for (final p in state.products) p.id: p};
    final q = _searchCtrl.text.trim().toLowerCase();
    final myOrders = state.orders
        .where((o) =>
            o.userId == state.profile?.id || state.profile?.isAdmin == true)
        .toList();
    final filtered = myOrders.where((o) {
      if (_tab == 0 ? !o.isActive : o.isActive) return false;
      if (_tab == 1 && q.isNotEmpty) {
        final matchItem = o.items.any(
          (i) => i.name.toLowerCase().contains(q),
        );
        final matchCode = o.orderCode.toLowerCase().contains(q);
        final matchSlot = o.slotLabel.toLowerCase().contains(q);
        return matchItem || matchCode || matchSlot;
      }
      return true;
    }).toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Text('Your Orders', style: context.text.headlineSmall),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SlidingSegment<int>(
              options: const [0, 1],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
              labelBuilder: (v) => v == 0 ? 'Active' : 'Past Orders',
              trackColor: c.surfaceSunken,
              thumbColor: c.surface,
              activeTextColor: c.ink,
              inactiveTextColor: c.inkSecondary,
              borderColor: c.border,
            ),
          ),
          if (_tab == 1) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                style: context.text.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Search your past orders...',
                  prefixIcon:
                      Icon(Icons.search_rounded, size: 20, color: c.inkMuted),
                  suffixIcon: q.isNotEmpty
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
            ),
          ],
          const SizedBox(height: 14),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _tab == 0
                                ? Icons.local_shipping_outlined
                                : Icons.shopping_bag_outlined,
                            size: 38,
                            color: c.inkMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _tab == 0
                                ? 'No active orders right now.'
                                : (q.isNotEmpty
                                    ? 'No orders match "$q".'
                                    : 'No past orders yet.'),
                            style: context.text.bodySmall,
                          ),
                          if (_tab == 0) ...[
                            const SizedBox(height: 14),
                            SabkeButton(
                              label: 'Browse Next Drop →',
                              expand: false,
                              height: 42,
                              onPressed: () => context.go('/home'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: c.brand,
                    onRefresh: () =>
                        ref.read(sabkeProvider.notifier).refreshLiveData(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => StaggerReveal(
                        index: i,
                        child: _tab == 0
                            ? _OrderTrackerCard(
                                order: filtered[i],
                                productMap: byId,
                              )
                            : _PastOrderCard(
                                order: filtered[i],
                                productMap: byId,
                                onReorder: () =>
                                    _handleReorder(context, filtered[i]),
                                onOpenDetails: () => _showOrderDetailsSheet(
                                  context,
                                  filtered[i],
                                  byId,
                                  () => _handleReorder(context, filtered[i]),
                                  adminWhatsappPhone:
                                      state.settings.adminWhatsappPhone,
                                ),
                              ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

void _showOrderDetailsSheet(
  BuildContext context,
  OrderRecord order,
  Map<String, Product> productMap,
  VoidCallback onReorder, {
  String? adminWhatsappPhone,
}) {
  final c = context.colors;
  final (bg, fg, dot) = orderStatusColors(context, order.status);
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(ctx).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(SabkeRadii.sheet),
        ),
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 14, 6),
            child: Row(
              children: [
                Text('Order Details', style: ctx.text.titleMedium),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: c.ink),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
              children: [
                Row(
                  children: [
                    StatusPill(
                      label: order.status.label,
                      bg: bg,
                      fg: fg,
                      dotColor: dot,
                    ),
                    const Spacer(),
                    Text(
                      formatRupees(order.totalPayablePaise),
                      style: SabkeTheme.mono(
                        ctx,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: c.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      _orderMetaRow(ctx, 'Order code', order.orderCode, mono: true),
                      const Divider(height: 14),
                      _orderMetaRow(ctx, 'Slot', order.slotLabel),
                      const Divider(height: 14),
                      _orderMetaRow(ctx, 'Room drop', order.roomTag),
                      const Divider(height: 14),
                      _orderMetaRow(
                        ctx,
                        'Placed',
                        _formatOrderDateTime(order.createdAt),
                      ),
                    ],
                  ),
                ),
                if (order.rejectionReason != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: c.dangerSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Reason: ${order.rejectionReason}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text('ITEMS (${order.items.length})',
                    style: ctx.text.labelSmall),
                const SizedBox(height: 10),
                for (final item in order.items) ...[
                  Row(
                    children: [
                      _OrderItemThumb(
                        product: productMap[item.productId],
                        size: 46,
                        qty: item.quantity,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ctx.text.titleSmall,
                            ),
                            Text(
                              '${item.variantLabel} · ${item.quantity}× ${formatRupees(item.unitPricePaise)}',
                              style: ctx.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (item.status ==
                              ItemFulfillmentStatus.oosRefundPending ||
                          item.status == ItemFulfillmentStatus.oosRefunded)
                        Text(
                          'OOS Refund',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: c.danger,
                          ),
                        )
                      else
                        Text(
                          formatRupees(item.lineTotalPaise),
                          style: SabkeTheme.mono(
                            ctx,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                if (order.items.any((i) => !i.isCustom)) ...[
                  const SizedBox(height: 6),
                  SabkeButton(
                    label: 'Order Again',
                    icon: Icons.replay_rounded,
                    onPressed: () {
                      Navigator.pop(ctx);
                      onReorder();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                SabkeButton(
                  label: 'Need help with this order?',
                  icon: Icons.help_outline_rounded,
                  variant: SabkeButtonVariant.secondary,
                  height: 42,
                  onPressed: () => _showHelpSheet(
                    ctx,
                    orderCode: order.orderCode,
                    adminWhatsappPhone: adminWhatsappPhone,
                  ),
                ),
                SizedBox(height: MediaQuery.of(ctx).padding.bottom),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _orderMetaRow(BuildContext context, String label, String value,
    {bool mono = false}) {
  final c = context.colors;
  return Row(
    children: [
      Text(label,
          style: TextStyle(
              fontSize: 12.5,
              color: c.inkSecondary,
              fontWeight: FontWeight.w500)),
      const Spacer(),
      Flexible(
        child: Text(
          value,
          maxLines: 1,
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

String _formatOrderDateTime(DateTime dt) {
  final local = dt.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour24 = local.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final min = local.minute.toString().padLeft(2, '0');
  final ampm = hour24 >= 12 ? 'pm' : 'am';
  return '${local.day} ${months[local.month - 1]} ${local.year}, $hour12:$min $ampm';
}

class _OrderItemThumb extends StatelessWidget {
  const _OrderItemThumb({
    required this.product,
    this.size = 56,
    this.qty = 1,
  });

  final Product? product;
  final double size;
  final int qty;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.isDark ? c.surfaceSunken : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border, width: 1),
          ),
          child: product != null
              ? ProductArtwork(
                  product: product!,
                  size: size - 6,
                  radius: 9,
                )
              : Center(
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: size * 0.42,
                    color: c.inkMuted,
                  ),
                ),
        ),
        if (qty > 1)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: c.ink,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.surface, width: 1.5),
              ),
              child: Center(
                child: Text(
                  '$qty',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: c.surface,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Visual consumer-grade Past Order card inspired by Blinkit / Zepto / Instamart.
class _PastOrderCard extends StatelessWidget {
  const _PastOrderCard({
    required this.order,
    required this.productMap,
    required this.onReorder,
    required this.onOpenDetails,
  });

  final OrderRecord order;
  final Map<String, Product> productMap;
  final VoidCallback onReorder;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDelivered = order.status == OrderStatus.delivered;
    final isCancelledOrRejected = order.status == OrderStatus.rejected ||
        order.status == OrderStatus.cancelledRefundPending;
    final isRefunded = order.status == OrderStatus.refunded ||
        order.status == OrderStatus.oosRefunded;

    final iconData = isDelivered
        ? Icons.check_rounded
        : (isCancelledOrRejected
            ? Icons.close_rounded
            : Icons.currency_rupee_rounded);
    final iconBg = isDelivered
        ? c.brandSoft
        : (isCancelledOrRejected ? c.dangerSoft : c.amberSoft);
    final iconFg = isDelivered
        ? c.brand
        : (isCancelledOrRejected ? c.danger : c.amber);

    final headline = switch (order.status) {
      OrderStatus.delivered => 'Order delivered',
      OrderStatus.rejected => 'Order cancelled',
      OrderStatus.cancelledRefundPending => 'Order cancelled · Refund queued',
      OrderStatus.refunded => 'Order refunded',
      OrderStatus.oosRefunded => 'Item refunded (OOS)',
      OrderStatus.rolledOver => 'Rolled to next slot',
      _ => order.status.label,
    };

    const maxThumbs = 4;
    final visibleItems = order.items.take(maxThumbs).toList();
    final overflow = order.items.length - maxThumbs;
    final canReorder = order.items.any((i) => !i.isCustom);

    return PressScale(
      scale: 0.99,
      onTap: onOpenDetails,
      child: SabkeCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(iconData, size: 20, color: iconFg),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleMedium?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatOrderDateTime(order.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatRupees(order.totalPayablePaise),
                            style: SabkeTheme.mono(
                              context,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (isDelivered) ...[
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: c.amberSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Saved ${formatRupees(estimateFeesSavedPaise(order.totalPayablePaise))}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.amber,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Icon(Icons.more_vert_rounded,
                          size: 19, color: c.inkMuted),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Product thumbnail strip
                  Row(
                    children: [
                      for (var i = 0; i < visibleItems.length; i++) ...[
                        _OrderItemThumb(
                          product: productMap[visibleItems[i].productId],
                          size: 56,
                          qty: visibleItems[i].quantity,
                        ),
                        if (i < visibleItems.length - 1 || overflow > 0)
                          const SizedBox(width: 9),
                      ],
                      if (overflow > 0)
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: c.surfaceSunken,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.border),
                          ),
                          child: Center(
                            child: Text(
                              '+$overflow',
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (isRefunded) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 15, color: c.brand),
                          const SizedBox(width: 6),
                          Text(
                            'Refund processed to your UPI',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.brand,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (order.rejectionReason != null &&
                      order.rejectionReason!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      order.rejectionReason!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canReorder) ...[
              const Divider(height: 1),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(SabkeRadii.card),
                  ),
                  onTap: onReorder,
                  child: Container(
                    height: 44,
                    width: double.infinity,
                    alignment: Alignment.center,
                    child: Text(
                      'Order Again',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.brand,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderTrackerCard extends ConsumerWidget {
  const _OrderTrackerCard({
    required this.order,
    required this.productMap,
  });
  final OrderRecord order;
  final Map<String, Product> productMap;

  static const _steps = [
    (OrderStatus.pendingVerification, 'UPI check'),
    (OrderStatus.verifiedQueued, 'Queued'),
    (OrderStatus.slotLocked, 'Locked'),
    (OrderStatus.orderedOnPlatform, 'Ordered'),
    (OrderStatus.outForDelivery, 'In lift'),
    (OrderStatus.delivered, 'Delivered'),
  ];

  int _stepIndex(OrderStatus s) => switch (s) {
        OrderStatus.pendingVerification => 0,
        OrderStatus.verifiedQueued => 1,
        OrderStatus.slotLocked => 2,
        OrderStatus.orderedOnPlatform => 3,
        OrderStatus.outForDelivery => 4,
        OrderStatus.delivered => 5,
        _ => -1,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);
    final (bg, fg, dot) = orderStatusColors(context, order.status);
    final idx = _stepIndex(order.status);
    final slot = state.slots.where((s) => s.id == order.slotId).firstOrNull;
    final canModifyBeforeCutoff =
        order.status == OrderStatus.pendingVerification &&
            slot != null &&
            DateTime.now().isBefore(slot.cutoffAt);

    return SabkeCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.orderCode,
                style: SabkeTheme.mono(context, fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              StatusPill(
                label: order.status.label,
                bg: bg,
                fg: fg,
                dotColor: dot,
                pulse: order.isActive,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.slotLabel} · Room ${order.roomTag} · ${formatRupees(order.totalPayablePaise)}',
            style: context.text.bodySmall,
          ),
          if (order.originalSlotLabel != null) ...[
            const SizedBox(height: 6),
            Text(
              'Rolled over from ${order.originalSlotLabel}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.amber),
            ),
          ],
          if (order.rejectionReason != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.dangerSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Reason: ${order.rejectionReason}',
                style: TextStyle(fontSize: 12, color: c.danger, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          if (idx >= 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++) ...[
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                height: 2.5,
                                color: i == 0
                                    ? Colors.transparent
                                    : (i <= idx ? c.brand : c.border),
                              ),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              width: i == idx ? 12 : 8,
                              height: i == idx ? 12 : 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i <= idx ? c.brand : c.surfaceSunken,
                                border: Border.all(
                                  color: i <= idx ? c.brand : c.borderStrong,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                height: 2.5,
                                color: i == _steps.length - 1
                                    ? Colors.transparent
                                    : (i < idx ? c.brand : c.border),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _steps[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            fontSize: 9.2,
                            fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500,
                            color: i <= idx ? c.ink : c.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _OrderItemThumb(
                        product: productMap[item.productId],
                        size: 36,
                        qty: item.quantity,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${item.name} (${item.variantLabel})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (item.status == ItemFulfillmentStatus.oosRefundPending ||
                          item.status == ItemFulfillmentStatus.oosRefunded)
                        Text(
                          'OOS Refund',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.danger),
                        )
                      else if (item.status == ItemFulfillmentStatus.oosSwapped)
                        Text(
                          'Swapped',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.amber),
                        )
                      else
                        Text(
                          formatRupees(item.lineTotalPaise),
                          style: SabkeTheme.mono(context, fontSize: 12, color: c.inkSecondary),
                        ),
                    ],
                  ),
                  // Instant Out-of-Stock Swap Approval Banner (K)
                  if (item.suggestedSwap != null &&
                      item.suggestedSwap!.trim().isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.amberSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: c.amber.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Suggested swap: ${item.suggestedSwap}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.amber,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                child: SabkeButton(
                                  label: 'Accept Swap',
                                  height: 34,
                                  onPressed: () => ctrl.studentRespondToSwap(
                                    orderId: order.id,
                                    itemId: item.id,
                                    accept: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SabkeButton(
                                  label: 'Refund Instead',
                                  variant: SabkeButtonVariant.secondary,
                                  height: 34,
                                  onPressed: () => ctrl.studentRespondToSwap(
                                    orderId: order.id,
                                    itemId: item.id,
                                    accept: false,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          // Self-service Edit / Cancel Window before T-10 Freeze (Y)
          if (canModifyBeforeCutoff) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SabkeButton(
                    label: 'Edit Notes / OOS',
                    icon: Icons.edit_outlined,
                    variant: SabkeButtonVariant.secondary,
                    height: 38,
                    onPressed: () =>
                        _showEditPendingOrderSheet(context, ref, order),
                  ),
                ),
                const SizedBox(width: 8),
                SabkeButton(
                  label: 'Cancel',
                  variant: SabkeButtonVariant.danger,
                  height: 38,
                  expand: false,
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Cancel pending order?'),
                        content: Text(
                          'Cancel ${order.orderCode} before the slot locks? You can reorder anytime.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Keep Order'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Cancel Order'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      try {
                        await ctrl.studentCancelOrder(order.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Cancelled ${order.orderCode}.'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not cancel order. Please try again.'))),
                          );
                        }
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final profile = state.profile;

    final waPhone = (state.settings.adminWhatsappPhone ?? '')
        .replaceAll(RegExp(r'\D'), '');
    final contactCard = SabkeCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          if (waPhone.length >= 10) ...[
            _tile(
              context,
              Icons.chat_rounded,
              'Chat on WhatsApp',
              subtitle: 'Fastest reply for order or drop help',
              iconColor: c.brand,
              onTap: () => _openAdminWhatsapp(
                context,
                waPhone,
                message: 'Hi! I need help with SabkeSath.',
              ),
            ),
            const Divider(height: 1),
          ],
          _emailTile(context, 'nilayraj713@gmail.com'),
          const Divider(height: 1),
          _emailTile(context, 'somyamoonat22@gmail.com'),
        ],
      ),
    );

    if (profile == null) {
      return ResponsiveFrame(
        maxWidth: 480,
        child: Scaffold(
          backgroundColor: c.canvas,
          appBar: AppBar(
            title: const Text('Profile & Settings'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                SabkeCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sign in when you’re ready',
                          style: context.text.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Browse freely now — sign in to save your hostel room, track orders, and pay via UPI.',
                        style: context.text.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      SabkeButton(
                        label: 'Sign In / Create Account',
                        onPressed: () => context.push('/login'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SabkeCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(
                    children: [
                      _tile(
                        context,
                        Icons.dark_mode_outlined,
                        'Night Mode',
                        trailing: Switch(
                          value: state.themeMode == ThemeMode.dark,
                          activeThumbColor: c.brand,
                          onChanged: (_) => ref
                              .read(sabkeProvider.notifier)
                              .toggleThemeMode(),
                        ),
                      ),
                      const Divider(height: 1),
                      _tile(
                        context,
                        Icons.notifications_outlined,
                        'Order & Drop Alerts',
                        subtitle: 'Status pings while app is active',
                        trailing: Switch(
                          value: state.notificationsEnabled,
                          activeThumbColor: c.brand,
                          onChanged: (_) => ref
                              .read(sabkeProvider.notifier)
                              .toggleNotifications(),
                        ),
                      ),
                      const Divider(height: 1),
                      _tile(
                        context,
                        Icons.sentiment_satisfied_alt_outlined,
                        'Fun Craving Nudges',
                        subtitle: 'Witty reminders before 6 PM, 7 PM, 9 PM & 11:30 PM',
                        trailing: Switch(
                          value: state.funNudgesEnabled &&
                              state.notificationsEnabled,
                          activeThumbColor: c.brand,
                          onChanged: (_) => ref
                              .read(sabkeProvider.notifier)
                              .toggleFunNudges(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('CONTACT US', style: context.text.labelSmall),
                const SizedBox(height: 8),
                contactCard,
              ],
            ),
          ),
        ),
      );
    }

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          title: const Text('Profile & Settings'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              StaggerReveal(
            index: 0,
            child: SabkeCard(
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        profile.fullName.isNotEmpty
                            ? profile.fullName[0].toUpperCase()
                            : 'S',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: c.brand,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.fullName, style: context.text.titleMedium),
                        Text(
                          '${profile.hostelBlock} · Floor ${profile.floorNumber} · Room ${profile.roomNumber}',
                          style: context.text.bodySmall,
                        ),
                        Text(
                          profile.phone,
                          style: SabkeTheme.mono(
                            context,
                            fontSize: 12,
                            color: c.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusPill(
                        label: profile.isAdmin ? 'Admin' : 'Student',
                        bg: profile.isAdmin ? c.ink : c.surfaceSunken,
                        fg: profile.isAdmin ? c.surface : c.inkSecondary,
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () =>
                            _showEditProfileSheet(context, ref, profile),
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text(
                          'Edit',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Dynamic estimated savings badge based on real completed/active orders
          Builder(builder: (context) {
            final myOrders = state.orders
                .where((o) =>
                    o.userId == profile.id &&
                    o.status != OrderStatus.rejected &&
                    o.status != OrderStatus.cancelledRefundPending &&
                    o.status != OrderStatus.refunded)
                .toList();
            if (myOrders.isEmpty) return const SizedBox.shrink();
            final totalSaved = myOrders.fold<int>(
              0,
              (sum, o) => sum + estimateFeesSavedPaise(o.totalPayablePaise),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.brand.withValues(alpha: 0.28)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.savings_outlined, color: c.brand, size: 22),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'You’ve saved ~${formatRupees(totalSaved)}',
                            style: context.text.titleSmall
                                ?.copyWith(color: c.brand),
                          ),
                          Text(
                            'Est. small-cart, delivery & handling avoided across ${myOrders.length} drop${myOrders.length == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.brand.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Self-Hosted SMS OTP Verification (strictly based on real verified flag)
          if (!profile.isAdmin)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: profile.isPhoneVerified
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 10),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: c.brand.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_rounded,
                              size: 18, color: c.brand),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Phone Verified · +91 ${profile.phone}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : PressScale(
                      onTap: () => showModalBottomSheet<void>(
                        context: context,
                        useRootNavigator: true,
                        isScrollControlled: true,
                        builder: (_) => _SmsOtpVerifySheet(
                          initialPhone: profile.phone,
                        ),
                      ),
                      child: SabkeCard(
                        padding: const EdgeInsets.all(14),
                        borderColor: c.brand.withValues(alpha: 0.35),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: c.brandSoft,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(Icons.sms_outlined,
                                  size: 20, color: c.brand),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Verify phone via OTP',
                                    style: context.text.titleSmall,
                                  ),
                                  Text(
                                    '6-digit SMS sent to +91 ${profile.phone}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: c.brand,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Verify',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

          // Referral Loop & Drop Streak Card (F)
          Builder(builder: (context) {
            final ctrl = ref.read(sabkeProvider.notifier);
            final myVerified = state.orders
                .where((o) =>
                    o.userId == profile.id &&
                    o.status != OrderStatus.rejected &&
                    o.status != OrderStatus.pendingVerification)
                .length;
            final code = ctrl.referralCodeFor(profile);
            final applied = ctrl.getAppliedReferralCode();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SabkeCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.local_fire_department_rounded,
                            size: 20, color: c.amber),
                        const SizedBox(width: 6),
                        Text(
                          myVerified == 0
                              ? 'Start your hostel drop streak'
                              : '$myVerified drop${myVerified == 1 ? '' : 's'} completed!',
                          style: context.text.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 9),
                            decoration: BoxDecoration(
                              color: c.canvas,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.border),
                            ),
                            child: Text(
                              code,
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SabkeButton(
                          label: 'Copy Invite',
                          icon: Icons.copy_rounded,
                          variant: SabkeButtonVariant.secondary,
                          height: 38,
                          expand: false,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Copied referral code $code'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    if (applied != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Referred by: $applied',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.brand,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () => _showApplyReferralDialog(context, ref),
                        child: Text(
                          'Have a friend’s invite code? Tap to apply',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.brand,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

          if (profile.isAdmin) ...[
            StaggerReveal(
              index: 1,
              child: SabkeButton(
                label: 'Switch to Admin Mode',
                icon: Icons.admin_panel_settings_outlined,
                variant: SabkeButtonVariant.ink,
                onPressed: () =>
                    ref.read(sabkeProvider.notifier).setAdminViewMode(true),
              ),
            ),
            const SizedBox(height: 12),
          ],

          StaggerReveal(
            index: 2,
            child: SabkeCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  _tile(
                    context,
                    Icons.dark_mode_outlined,
                    'Night Mode',
                    trailing: Switch(
                      value: state.themeMode == ThemeMode.dark,
                      activeThumbColor: c.brand,
                      onChanged: (_) =>
                          ref.read(sabkeProvider.notifier).toggleThemeMode(),
                    ),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    Icons.notifications_outlined,
                    'Order & Drop Alerts',
                    subtitle: profile.isAdmin
                        ? 'New order & verification pings'
                        : 'UPI check, lift drop & refund alerts',
                    trailing: Switch(
                      value: state.notificationsEnabled,
                      activeThumbColor: c.brand,
                      onChanged: (_) =>
                          ref.read(sabkeProvider.notifier).toggleNotifications(),
                    ),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    Icons.sentiment_satisfied_alt_outlined,
                    'Fun Craving Nudges',
                    subtitle: 'Witty reminders before 6 PM, 7 PM, 9 PM & 11:30 PM · Tap to preview',
                    onTap: () {
                      NotificationService.instance.sendSampleFunNudge();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Sent a sample craving nudge (works on Android/iOS).',
                          ),
                        ),
                      );
                    },
                    trailing: Switch(
                      value: state.funNudgesEnabled &&
                          state.notificationsEnabled,
                      activeThumbColor: c.brand,
                      onChanged: (_) =>
                          ref.read(sabkeProvider.notifier).toggleFunNudges(),
                    ),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    Icons.system_update_rounded,
                    'SabkeSath v${AppConfig.appVersion}',
                    subtitle: 'Tap to check for newer APK',
                    onTap: () async {
                      final info = await UpdateChecker.checkForUpdate();
                      if (!context.mounted) return;
                      if (info == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('You’re on the latest version!'),
                          ),
                        );
                      } else {
                        launchUrl(
                          Uri.parse(info.downloadUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
                  if (AppConfig.isDemoMode) ...[
                    const Divider(height: 1),
                    _tile(
                      context,
                      Icons.swap_horiz_rounded,
                      'Preview Mode: ${profile.isAdmin ? "Admin" : "Student"}',
                      subtitle: 'Tap to test hidden Admin route guard',
                      onTap: () => ref.read(sabkeProvider.notifier).toggleDemoRole(),
                    ),
                  ],
                  const Divider(height: 1),
                  _tile(
                    context,
                    Icons.logout_rounded,
                    'Sign Out',
                    iconColor: c.danger,
                    onTap: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) {
                          final dc = ctx.colors;
                          return AlertDialog(
                            backgroundColor: dc.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            title: Text(
                              'Sign out?',
                              style: ctx.text.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            content: Text(
                              'Are you sure you want to log out of SabkeSath?',
                              style: ctx.text.bodyMedium?.copyWith(
                                color: dc.inkSecondary,
                              ),
                            ),
                            actionsPadding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    color: dc.inkSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: dc.danger,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text(
                                  'Sign Out',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                      if (confirmed != true) return;
                      await ref.read(sabkeProvider.notifier).signOut();
                      if (context.mounted) context.go('/login');
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          Text('CONTACT US', style: context.text.labelSmall),
          const SizedBox(height: 8),
          contactCard,
        ],
          ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    IconData icon,
    String title, {
    String? subtitle,
    Widget? trailing,
    Color? iconColor,
    VoidCallback? onTap,
  }) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor ?? c.inkSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  if (subtitle != null)
                    Text(subtitle, style: context.text.bodySmall),
                ],
              ),
            ),
            trailing ?? Icon(Icons.chevron_right_rounded, color: c.inkMuted, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _emailTile(BuildContext context, String email) {
    final c = context.colors;
    return _tile(
      context,
      Icons.mail_outline_rounded,
      email,
      subtitle: 'Tap to email',
      trailing: IconButton(
        tooltip: 'Copy email',
        icon: Icon(Icons.copy_rounded, size: 18, color: c.inkMuted),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: email));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Copied $email')),
          );
        },
      ),
      onTap: () async {
        final uri = Uri(scheme: 'mailto', path: email);
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && context.mounted) {
          await Clipboard.setData(ClipboardData(text: email));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Copied $email')),
            );
          }
        }
      },
    );
  }
}

void _showApplyReferralDialog(BuildContext context, WidgetRef ref) {
  final ctrl = TextEditingController();
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Apply Referral Code'),
      content: TextField(
        controller: ctrl,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'Friend’s invite code',
          hintText: 'e.g. SS-305-A1B2',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            final code = ctrl.text.trim().toUpperCase();
            if (code.length < 4) return;
            await ref.read(sabkeProvider.notifier).applyReferralCode(code);
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Applied referral code $code!')),
              );
            }
          },
          child: const Text('Apply'),
        ),
      ],
    ),
  ).whenComplete(
    () => Future<void>.delayed(const Duration(milliseconds: 350), ctrl.dispose),
  );
}

void _showEditPendingOrderSheet(
  BuildContext context,
  WidgetRef ref,
  OrderRecord order,
) {
  final c = context.colors;
  final notesCtrl = TextEditingController(text: order.notes ?? '');
  OosPreference oos = order.oosPreference;
  bool saving = false;

  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModal) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.of(ctx).padding.bottom +
              24,
        ),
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
            Text('Edit ${order.orderCode}', style: ctx.text.headlineSmall),
            const SizedBox(height: 12),
            Text('IF OUT OF STOCK', style: ctx.text.labelSmall),
            const SizedBox(height: 8),
            SlidingSegment<OosPreference>(
              options: const [
                OosPreference.swapSimilar,
                OosPreference.refundUpi,
              ],
              value: oos,
              onChanged: (v) => setModal(() => oos = v),
              labelBuilder: (v) => v == OosPreference.swapSimilar
                  ? 'Swap similar'
                  : 'Refund UPI',
              trackColor: c.surfaceSunken,
              thumbColor: c.surface,
              activeTextColor: c.ink,
              inactiveTextColor: c.inkSecondary,
              borderColor: c.border,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Delivery notes',
                hintText: 'Leave outside door, don’t ring bell...',
              ),
            ),
            const SizedBox(height: 16),
            SabkeButton(
              label: saving ? 'Saving...' : 'Save Changes',
              onPressed: saving
                  ? null
                  : () async {
                      setModal(() => saving = true);
                      try {
                        await ref
                            .read(sabkeProvider.notifier)
                            .studentUpdateOrder(
                              orderId: order.id,
                              notes: notesCtrl.text.trim().isEmpty
                                  ? null
                                  : notesCtrl.text.trim(),
                              oosPreference: oos,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Order preferences updated!'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setModal(() => saving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not update order. Please try again.'))),
                          );
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(
    () => Future<void>.delayed(
      const Duration(milliseconds: 350),
      notesCtrl.dispose,
    ),
  );
}

void _openAdminWhatsapp(
  BuildContext context,
  String rawPhone, {
  required String message,
}) async {
  final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
  final e164 = digits.length == 10 ? '91$digits' : digits;
  final uri = Uri.parse(
    'https://wa.me/$e164?text=${Uri.encodeComponent(message)}',
  );
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp right now.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp right now.')),
      );
    }
  }
}

void _showHelpSheet(
  BuildContext context, {
  String? orderCode,
  String? adminWhatsappPhone,
}) {
  final c = context.colors;
  final waDigits = (adminWhatsappPhone ?? '').replaceAll(RegExp(r'\D'), '');
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(ctx).padding.bottom + 24,
      ),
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
          Text('Help & Hostel Support', style: ctx.text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Need to cancel before the slot locks, or missed a room drop? Share your order code with the hostel drop admin.',
            style: ctx.text.bodySmall?.copyWith(height: 1.45),
          ),
          if (waDigits.length >= 10) ...[
            const SizedBox(height: 14),
            SabkeButton(
              label: 'Chat on WhatsApp',
              icon: Icons.chat_rounded,
              onPressed: () {
                final msg = orderCode != null
                    ? 'Hi! I need help with my SabkeSath order $orderCode.'
                    : 'Hi! I need help with SabkeSath.';
                Navigator.pop(ctx);
                _openAdminWhatsapp(context, waDigits, message: msg);
              },
            ),
          ],
          if (orderCode != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: c.canvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      orderCode,
                      style: SabkeTheme.mono(
                        ctx,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: orderCode));
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('Copied $orderCode')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SabkeButton(
            label: 'Got it',
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    ),
  );
}

class _SmsOtpVerifySheet extends ConsumerStatefulWidget {
  const _SmsOtpVerifySheet({required this.initialPhone});
  final String initialPhone;

  @override
  ConsumerState<_SmsOtpVerifySheet> createState() => _SmsOtpVerifySheetState();
}

class _SmsOtpVerifySheetState extends ConsumerState<_SmsOtpVerifySheet> {
  late final TextEditingController _phoneCtrl;
  final _otpCtrl = TextEditingController();
  bool _codeSent = false;
  bool _sending = false;
  bool _verifying = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 120);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  String _cleanPhone() {
    final d = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  Future<void> _sendOtp() async {
    final phone = _cleanPhone();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit Indian mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).sendSmsOtp(phone);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _codeSent = true);
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    final phone = _cleanPhone();
    final code = _otpCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit OTP sent by SMS.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await ref
          .read(sabkeProvider.notifier)
          .verifySmsOtp(phone: phone, code: code);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number verified!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            20,
      ),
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
          Text('Verify Phone via SMS OTP', style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            _codeSent
                ? 'Enter the 6-digit code sent to +91 ${_cleanPhone()}. Valid for 5 minutes.'
                : 'We’ll send a 6-digit verification code directly by SMS.',
            style: context.text.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneCtrl,
            enabled: !_codeSent,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: SabkeTheme.mono(
              context,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
            decoration: const InputDecoration(
              counterText: '',
              prefixText: '+91 ',
              labelText: 'Mobile number',
            ),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _otpCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: SabkeTheme.mono(
                context,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: c.ink,
              ),
              decoration: const InputDecoration(
                counterText: '',
                labelText: '6-digit OTP',
                hintText: '• • • • • •',
              ),
              onSubmitted: (_) => _verifyOtp(),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: c.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.danger,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!_codeSent)
            SabkeButton(
              label: 'Send 6-digit OTP',
              icon: Icons.sms_outlined,
              loading: _sending,
              onPressed: _sendOtp,
            )
          else ...[
            SabkeButton(
              label: 'Verify OTP',
              icon: Icons.verified_rounded,
              loading: _verifying,
              onPressed: _verifyOtp,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _codeSent = false;
                    _otpCtrl.clear();
                    _error = null;
                  }),
                  child: const Text('Change number'),
                ),
                TextButton(
                  onPressed: (_cooldown > 0 || _sending) ? null : _sendOtp,
                  child: Text(
                    _cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend OTP',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

void _showEditProfileSheet(
  BuildContext context,
  WidgetRef ref,
  UserProfile profile,
) {
  final c = context.colors;
  final nameCtrl = TextEditingController(text: profile.fullName);
  final phoneCtrl = TextEditingController(text: profile.phone);
  final hostelCtrl = TextEditingController(text: profile.hostelBlock);
  final floorCtrl = TextEditingController(text: profile.floorNumber.toString());
  final roomCtrl = TextEditingController(text: profile.roomNumber);
  final upiCtrl = TextEditingController(text: profile.defaultUpiId ?? '');
  bool saving = false;
  String? error;

  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModal) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.of(ctx).padding.bottom +
              24,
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
              Text('Edit Profile & Room', style: ctx.text.headlineSmall),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: '10-digit Phone'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: hostelCtrl,
                decoration: const InputDecoration(labelText: 'Hostel Name'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: floorCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Floor'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: roomCtrl,
                      decoration: const InputDecoration(labelText: 'Room No.'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: upiCtrl,
                decoration: const InputDecoration(
                  labelText: 'Refund UPI ID (optional)',
                  hintText: 'name@upi',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.danger,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SabkeButton(
                label: saving ? 'Saving...' : 'Save Changes',
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        final phone =
                            phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
                        final hostel = hostelCtrl.text.trim();
                        final floor = int.tryParse(floorCtrl.text.trim());
                        final room = roomCtrl.text.trim();
                        final upi = upiCtrl.text.trim();
                        if (name.length < 2 ||
                            !RegExp(r'^[A-Za-z]+(?: [A-Za-z]+)*$')
                                .hasMatch(name)) {
                          setModal(() => error =
                              'Please enter a valid name (letters and spaces only).');
                          return;
                        }
                        if (phone.length < 10 ||
                            hostel.isEmpty ||
                            floor == null ||
                            room.isEmpty) {
                          setModal(() => error =
                              'Fill all required fields (10-digit phone & valid floor).');
                          return;
                        }
                        if (upi.isNotEmpty && !upi.contains('@')) {
                          setModal(
                              () => error = 'Enter a valid UPI ID (e.g. name@upi).');
                          return;
                        }
                        setModal(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          await ref.read(sabkeProvider.notifier).completeOnboarding(
                                fullName: name,
                                phone: phone,
                                hostelBlock: hostel,
                                floorNumber: floor,
                                roomNumber: room,
                                defaultUpiId: upi.isEmpty ? null : upi,
                              );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile updated!'),
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setModal(() {
                              saving = false;
                              error = friendlyErrorMessage(e, fallback: 'Could not update profile. Please try again.');
                            });
                          }
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(
    () => Future<void>.delayed(const Duration(milliseconds: 350), () {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      hostelCtrl.dispose();
      floorCtrl.dispose();
      roomCtrl.dispose();
      upiCtrl.dispose();
    }),
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();

  bool _codeSent = false;
  bool _sending = false;
  bool _verifying = false;
  bool _googleLoading = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _error;
  List<String> _savedPhones = const [];

  @override
  void initState() {
    super.initState();
    _savedPhones = ref.read(sabkeProvider.notifier).getSavedPhones();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_savedPhones.isNotEmpty) {
        _showSavedNumberPopup(_savedPhones);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  String _cleanPhone() {
    final d = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  bool get _isPrimaryValid => RegExp(r'^[6-9]\d{9}$').hasMatch(_cleanPhone());

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 120);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  void _navigateAfterAuth() {
    final st = ref.read(sabkeProvider);
    if (!st.isOnboarded) {
      context.go('/onboarding');
      return;
    }
    final nextRoute =
        ref.read(sabkeProvider.notifier).consumePendingReturnRoute();
    if (nextRoute != null) {
      context.go(nextRoute);
    } else {
      context.go((st.profile?.isAdmin == true && st.isAdminViewMode)
          ? '/admin'
          : '/home');
    }
  }

  void _showSavedNumberPopup(List<String> savedPhones) {
    final c = context.colors;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: c.border, width: 1),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).padding.bottom + 20,
          ),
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
              Row(
                children: [
                  Icon(Icons.phone_android_rounded, size: 20, color: c.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Continue with saved number',
                      style: ctx.text.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tap your number to receive a 6-digit SMS OTP.',
                style: ctx.text.bodySmall,
              ),
              const SizedBox(height: 14),
              for (final phone in savedPhones) ...[
                PressScale(
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _codeSent = false;
                      _phoneCtrl.text = phone;
                      _error = null;
                    });
                  },
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: c.brand.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c.brand,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.person_rounded,
                              size: 18, color: Colors.white),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            '+91 ${phone.length == 10 ? '${phone.substring(0, 5)} ${phone.substring(5)}' : phone}',
                            style: SabkeTheme.mono(
                              ctx,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: c.ink,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward_rounded,
                            size: 18, color: c.brand),
                      ],
                    ),
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Use another number'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendOtp() async {
    final phone = _cleanPhone();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit Indian mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).sendSmsOtp(phone);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _codeSent = true);
      _startCooldown();
      // Transfer focus only after the OTP destination becomes interactive
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _codeSent) _otpFocus.requestFocus();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    final phone = _cleanPhone();
    final code = _otpCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit OTP sent to your phone.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await ref
          .read(sabkeProvider.notifier)
          .verifySmsOtp(phone: phone, code: code);
      await ref.read(sabkeProvider.notifier).savePhoneForQuickLogin(phone);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _navigateAfterAuth();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _signInGoogle() async {
    setState(() {
      _googleLoading = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).signInWithGoogle();
      if (!mounted) return;
      if (AppConfig.isDemoMode) {
        _navigateAfterAuth();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(
            e,
            fallback: 'Google sign-in failed. Please try again.',
          ));
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduced = AppMotion.reduced(context);

    InputDecoration pillDecoration({
      required String hint,
      required Widget prefix,
      Widget? suffix,
    }) =>
        InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: c.inkMuted,
          ),
          filled: true,
          fillColor: c.surface,
          counterText: '',
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          prefixIcon: prefix,
          prefixIconConstraints: const BoxConstraints(minWidth: 48),
          suffixIcon: suffix,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: BorderSide(color: c.border, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: BorderSide(color: c.border, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: BorderSide(color: c.brand, width: 1.5),
          ),
        );

    final busy = _sending || _verifying;

    return ResponsiveFrame(
      maxWidth: 440,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          backgroundColor: c.canvas,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            'Log in / Sign up',
            style: context.text.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: PressScale(
                onTap: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: c.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.border),
                  ),
                  child: Icon(Icons.arrow_back_rounded,
                      size: 18, color: c.ink),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StaggerReveal(
                    index: 0,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: busy
                            ? Container(
                                key: const ValueKey('scan'),
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: c.brand,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: c.brand.withValues(alpha: 0.22),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: const Center(child: _ThreeDotScanner()),
                              )
                            : (_codeSent
                                ? Container(
                                    key: const ValueKey('sms'),
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      color: c.brand,
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: c.brand.withValues(alpha: 0.22),
                                          blurRadius: 20,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.sms_outlined,
                                        color: Colors.white,
                                        size: 31,
                                      ),
                                    ),
                                  )
                                : Image.asset(
                                    'assets/logo_mark.png',
                                    key: const ValueKey('brand-mark'),
                                    width: 86,
                                    height: 86,
                                    fit: BoxFit.contain,
                                  )),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  StaggerReveal(
                    index: 1,
                    child: AnimatedSwitcher(
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: Column(
                        key: ValueKey('otp-$_codeSent'),
                        children: [
                          _codeSent
                              ? Text(
                                  'Enter 6-digit OTP',
                                  textAlign: TextAlign.center,
                                  style: context.text.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.6,
                                  ),
                                )
                              : Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Welcome to ',
                                      style: context.text.headlineMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.6,
                                      ),
                                    ),
                                    const SabkeWordmark(fontSize: 25),
                                  ],
                                ),
                          const SizedBox(height: 6),
                          Text(
                            _codeSent
                                ? 'Code sent via SMS to +91 ${_cleanPhone()}. Valid for 5 min.'
                                : 'Just enter your mobile number — no password needed.',
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 13,
                              color: c.inkSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (!_codeSent && _savedPhones.isNotEmpty) ...[
                    Center(
                      child: Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final p in _savedPhones)
                            PressScale(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _phoneCtrl.text = p;
                                  _error = null;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _phoneCtrl.text == p
                                      ? c.brandSoft
                                      : c.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _phoneCtrl.text == p
                                        ? c.brand
                                        : c.border,
                                  ),
                                ),
                                child: Text(
                                  '+91 ${p.length == 10 ? '${p.substring(0, 5)} ${p.substring(5)}' : p}',
                                  style: SabkeTheme.mono(
                                    context,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _phoneCtrl.text == p
                                        ? c.brand
                                        : c.ink,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                    TextField(
                      controller: _phoneCtrl,
                      enabled: !_codeSent,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      autofillHints: const [AutofillHints.telephoneNumber],
                      style: SabkeTheme.mono(
                        context,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) {
                        if (!_codeSent) _sendOtp();
                      },
                      decoration: pillDecoration(
                        hint: '10-digit mobile number',
                        prefix: Padding(
                          padding: const EdgeInsets.only(left: 16, right: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '+91',
                                style: SabkeTheme.mono(
                                  context,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Container(
                                width: 1,
                                height: 18,
                                color: c.borderStrong,
                              ),
                            ],
                          ),
                        ),
                        suffix: _isPrimaryValid
                            ? Icon(Icons.check_circle_outline_rounded,
                                size: 20, color: c.brand)
                            : null,
                      ),
                    ),
                    if (reduced)
                      if (_codeSent)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            label: 'Enter 6-digit OTP sent to +91 ${_cleanPhone()}',
                            child: TextField(
                              controller: _otpCtrl,
                              focusNode: _otpFocus,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              autofillHints: const [
                                AutofillHints.oneTimeCode,
                              ],
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textAlign: TextAlign.center,
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: c.ink,
                              ),
                              onChanged: (_) => setState(() => _error = null),
                              onSubmitted: (_) => _verifyOtp(),
                              decoration: pillDecoration(
                                hint: '• • • • • •',
                                prefix: const SizedBox(width: 12),
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink()
                    else
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: AppMotion.easeOutExpo,
                        child: !_codeSent
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Semantics(
                                  liveRegion: true,
                                  label: 'Enter 6-digit OTP sent to +91 ${_cleanPhone()}',
                                  child: TextField(
                                    controller: _otpCtrl,
                                    focusNode: _otpFocus,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    autofillHints: const [
                                      AutofillHints.oneTimeCode,
                                    ],
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    textAlign: TextAlign.center,
                                    style: SabkeTheme.mono(
                                      context,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: c.ink,
                                    ),
                                    onChanged: (_) =>
                                        setState(() => _error = null),
                                    onSubmitted: (_) => _verifyOtp(),
                                    decoration: pillDecoration(
                                      hint: '• • • • • •',
                                      prefix: const SizedBox(width: 12),
                                    ),
                                  ),
                                ),
                              ),
                      ),

                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: c.dangerSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: c.danger.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline_rounded,
                                  size: 17, color: c.danger),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w600,
                                    color: c.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 18),

                  PressScale(
                    onTap: busy
                        ? null
                        : (_codeSent ? _verifyOtp : _sendOtp),
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: c.ink.withValues(alpha: 0.16),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: reduced
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          switchInCurve: AppMotion.easeOutExpo,
                          transitionBuilder: (child, anim) => reduced
                              ? child
                              : FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.25),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: child,
                                  ),
                                ),
                          child: busy
                              ? Row(
                                  key: const ValueKey('busy'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: c.surface,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _sending ? 'Sending OTP…' : 'Verifying…',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.surface,
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  key: ValueKey('btn-$_codeSent'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _codeSent
                                          ? 'Verify & continue'
                                          : 'Send OTP',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: c.surface,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded,
                                        size: 18, color: c.surface),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),

                  if (_codeSent) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => setState(() {
                            _codeSent = false;
                            _otpCtrl.clear();
                            _error = null;
                          }),
                          child: const Text('Change number'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed:
                              (_cooldown > 0 || _sending) ? null : _sendOtp,
                          child: AnimatedSwitcher(
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            transitionBuilder: (child, anim) => reduced
                                ? child
                                : FadeTransition(
                                    opacity: anim,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, -0.3),
                                        end: Offset.zero,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  ),
                            child: Text(
                              _cooldown > 0
                                  ? 'Resend ${formatCooldown(_cooldown)}'
                                  : 'Resend OTP',
                              key: ValueKey(_cooldown),
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _cooldown > 0 ? c.inkMuted : c.brand,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (AppConfig.enableGoogleAuth) ...[
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(child: Divider(color: c.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'or continue with',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: c.inkMuted,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: c.border)),
                      ],
                    ),
                    const SizedBox(height: 14),

                    PressScale(
                      onTap: _googleLoading ? null : _signInGoogle,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.border, width: 1.1),
                          boxShadow: c.cardShadow,
                        ),
                        child: Center(
                          child: _googleLoading
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.ink,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const _GoogleMark(size: 19),
                                    const SizedBox(width: 10),
                                    Text(
                                      'Continue with Google',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.ink,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three-square looping scanning pulse inspired by CRED 1014960105.
/// Renders static squares when reduced motion is enabled.
class _ThreeDotScanner extends StatefulWidget {
  const _ThreeDotScanner();

  @override
  State<_ThreeDotScanner> createState() => _ThreeDotScannerState();
}

class _ThreeDotScannerState extends State<_ThreeDotScanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    if (reduced) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ScanSquare(opacity: 0.9),
          SizedBox(width: 5),
          _ScanSquare(opacity: 0.65),
          SizedBox(width: 5),
          _ScanSquare(opacity: 0.9),
        ],
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        double wave(double offset) {
          final t = (_ctrl.value + offset) % 1.0;
          return 0.35 + 0.65 * (1.0 - (t * 2.0 - 1.0).abs());
        }

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ScanSquare(opacity: wave(0.0)),
            const SizedBox(width: 5),
            _ScanSquare(opacity: wave(0.33)),
            const SizedBox(width: 5),
            _ScanSquare(opacity: wave(0.66)),
          ],
        );
      },
    );
  }
}

class _ScanSquare extends StatelessWidget {
  const _ScanSquare({required this.opacity});
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// Crisp vector-painted Google "G" mark (zero asset dependency, razor sharp).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark({this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleMarkPainter(),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.84);
    final stroke = w * 0.19;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Blue right arc
    p.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.35, 1.55, false, p);
    // Green bottom arc
    p.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.15, 1.35, false, p);
    // Yellow left arc
    p.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.45, 1.35, false, p);
    // Red top arc
    p.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.75, 1.55, false, p);
    // Horizontal bar
    canvas.drawLine(
      Offset(w * 0.50, h * 0.50),
      Offset(w * 0.92, h * 0.50),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _hostelCtrl = TextEditingController();
  final _floorCtrl = TextEditingController(text: '1');
  final _roomCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  bool _loading = false;
  bool _phoneFromAuth = false;
  String? _knownPhone;
  String? _error;

  @override
  void initState() {
    super.initState();
    final st = ref.read(sabkeProvider);
    final authUser = ref.read(sabkeProvider.notifier).repo?.currentUser;
    String? detected;

    final profPhone =
        (st.profile?.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (profPhone.length == 10) {
      detected = profPhone;
    } else {
      final metaPhone = (authUser?.userMetadata?['phone']?.toString() ?? '')
          .replaceAll(RegExp(r'\D'), '');
      if (metaPhone.length >= 10) {
        detected = metaPhone.substring(metaPhone.length - 10);
      } else {
        final email = authUser?.email ?? st.profile?.email ?? '';
        if (email.endsWith('@phone.sabkesath.app')) {
          final prefix = email.split('@').first.replaceAll(RegExp(r'\D'), '');
          if (prefix.length >= 10) {
            detected = prefix.substring(prefix.length - 10);
          }
        }
      }
    }

    if (detected != null && detected.length == 10) {
      _knownPhone = detected;
      _phoneFromAuth = true;
      _phoneCtrl.text = detected;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _hostelCtrl.dispose();
    _floorCtrl.dispose();
    _roomCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  String _friendlyOnboardingError(Object e) {
    final lower = e.toString().toLowerCase();
    if (lower.contains('default_upi_id') || lower.contains('check constraint')) {
      return 'Enter a valid UPI ID (e.g. name@okaxis) or leave it blank.';
    }
    if (lower.contains('phone') && lower.contains('duplicate')) {
      return 'That phone number is already linked to another account.';
    }
    if (lower.contains('not confirmed') || lower.contains('session expired')) {
      return 'Please confirm your email from your inbox and sign in again.';
    }
    return friendlyErrorMessage(
      e,
      fallback: 'Could not save your details. Please try again.',
    );
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final hostel = _hostelCtrl.text.trim();
    final floor = int.tryParse(_floorCtrl.text.trim());
    final room = _roomCtrl.text.trim();
    final upi = _upiCtrl.text.trim();

    if (name.length < 2 ||
        !RegExp(r'^[A-Za-z]+(?: [A-Za-z]+)*$').hasMatch(name)) {
      setState(() =>
          _error = 'Please enter a valid name (letters and spaces only).');
      return;
    }
    if (phone.length != 10) {
      setState(() => _error = 'Enter a valid 10-digit phone number.');
      return;
    }
    if (hostel.isEmpty) {
      setState(() => _error = 'Enter your hostel name.');
      return;
    }
    if (floor == null || floor < 0 || floor > 30) {
      setState(() => _error = 'Enter a valid floor number (0–30).');
      return;
    }
    if (room.isEmpty) {
      setState(() => _error = 'Enter your room number.');
      return;
    }
    if (upi.isNotEmpty && (upi.length < 3 || !upi.contains('@'))) {
      setState(() => _error = 'Enter a valid Refund UPI ID (e.g. name@okaxis) or leave it blank.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).completeOnboarding(
            fullName: name,
            phone: phone,
            hostelBlock: hostel,
            floorNumber: floor,
            roomNumber: room,
            defaultUpiId: upi.isEmpty ? null : upi,
          );
      if (!mounted) return;
      final st = ref.read(sabkeProvider);
      if (!AppConfig.isDemoMode &&
          !_phoneFromAuth &&
          st.profile != null &&
          !st.profile!.isPhoneVerified) {
        context.go('/verify-phone');
        return;
      }
      final nextRoute =
          ref.read(sabkeProvider.notifier).consumePendingReturnRoute();
      if (nextRoute != null) {
        context.go(nextRoute);
      } else {
        context.go((st.profile?.isAdmin == true && st.isAdminViewMode)
            ? '/admin'
            : '/home');
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyOnboardingError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(title: const Text('Hostel Details')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: StaggerReveal(
            child: SabkeCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Where should we drop your order?', style: context.text.titleMedium),
                  const SizedBox(height: 16),
                  Text('FULL NAME *', style: context.text.labelSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration:
                        const InputDecoration(hintText: 'Enter your full name'),
                  ),
                  const SizedBox(height: 12),
                  if (_knownPhone == null) ...[
                    Text('10-DIGIT PHONE *', style: context.text.labelSmall),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: 'Enter 10-digit mobile number',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                            color: c.brand.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_rounded,
                              size: 16, color: c.brand),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _knownPhone!.length == 10
                                  ? '+91 ${_knownPhone!.substring(0, 5)} ${_knownPhone!.substring(5)}'
                                  : '+91 $_knownPhone',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: c.brand,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Verified via OTP',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: c.brand,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text('HOSTEL NAME *', style: context.text.labelSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _hostelCtrl,
                    decoration:
                        const InputDecoration(hintText: 'Enter your hostel name'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('FLOOR *', style: context.text.labelSmall),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _floorCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '1'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ROOM *', style: context.text.labelSmall),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _roomCtrl,
                              decoration:
                                  const InputDecoration(hintText: 'e.g. 101'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('REFUND UPI ID (OPTIONAL)', style: context.text.labelSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _upiCtrl,
                    decoration:
                        const InputDecoration(hintText: 'yourname@upi (optional)'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.danger,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SabkeButton(
                    label: 'Save & Start Ordering',
                    loading: _loading,
                    onPressed: _save,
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

/// Full-screen SMS OTP verification prompt shown right after creating an account
/// or logging back into an unverified account.
class PhoneVerifyScreen extends ConsumerStatefulWidget {
  const PhoneVerifyScreen({super.key});

  @override
  ConsumerState<PhoneVerifyScreen> createState() => _PhoneVerifyScreenState();
}

class _PhoneVerifyScreenState extends ConsumerState<PhoneVerifyScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _codeSent = false;
  bool _sending = false;
  bool _verifying = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    final phone = ref.read(sabkeProvider).profile?.phone ?? '';
    _phoneCtrl.text = phone;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  String _cleanPhone() {
    final d = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 120);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  void _continueToApp() {
    final ctrl = ref.read(sabkeProvider.notifier);
    final next = ctrl.consumePendingReturnRoute();
    if (next != null) {
      context.go(next);
      return;
    }
    final st = ref.read(sabkeProvider);
    context.go((st.profile?.isAdmin == true && st.isAdminViewMode)
        ? '/admin'
        : '/home');
  }

  Future<void> _sendOtp() async {
    final phone = _cleanPhone();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit Indian mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).sendSmsOtp(phone);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _codeSent = true);
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    final phone = _cleanPhone();
    final code = _otpCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit OTP sent by SMS.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await ref
          .read(sabkeProvider.notifier)
          .verifySmsOtp(phone: phone, code: code);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number verified!')),
      );
      _continueToApp();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ResponsiveFrame(
      maxWidth: 440,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          backgroundColor: c.canvas,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            'Verify phone',
            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          actions: [
            TextButton(
              onPressed: _continueToApp,
              child: Text(
                'Skip',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.inkSecondary,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(Icons.sms_outlined, size: 30, color: c.brand),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _codeSent ? 'Enter 6-digit OTP' : 'Verify your mobile',
                    textAlign: TextAlign.center,
                    style: context.text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _codeSent
                        ? 'We sent an SMS code to +91 ${_cleanPhone()}. Valid for 5 minutes.'
                        : 'Confirm your phone number via SMS OTP so room drops and updates reach you.',
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 13,
                      color: c.inkSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _phoneCtrl,
                    enabled: !_codeSent,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '10-digit mobile number',
                      filled: true,
                      fillColor: c.surface,
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '+91',
                              style: SabkeTheme.mono(
                                context,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Container(
                              width: 1,
                              height: 18,
                              color: c.borderStrong,
                            ),
                          ],
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: c.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: c.border),
                      ),
                    ),
                  ),
                  if (_codeSent) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _otpCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      style: SabkeTheme.mono(
                        context,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: c.ink,
                      ),
                      onSubmitted: (_) => _verifyOtp(),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '• • • • • •',
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: c.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide(color: c.border),
                        ),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: c.dangerSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: c.danger,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  PressScale(
                    onTap: _codeSent
                        ? (_verifying ? null : _verifyOtp)
                        : (_sending ? null : _sendOtp),
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        child: (_sending || _verifying)
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: c.surface,
                                ),
                              )
                            : Text(
                                _codeSent
                                    ? 'Verify & continue →'
                                    : 'Send 6-digit OTP →',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: c.surface,
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (_codeSent) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            _codeSent = false;
                            _otpCtrl.clear();
                            _error = null;
                          }),
                          child: const Text('Change number'),
                        ),
                        TextButton(
                          onPressed: (_cooldown > 0 || _sending)
                              ? null
                              : _sendOtp,
                          child: Text(
                            _cooldown > 0
                                ? 'Resend in ${_cooldown}s'
                                : 'Resend OTP',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
