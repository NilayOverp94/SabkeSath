import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/data/seed_catalog.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/platform_export.dart';
import '../../core/widgets/sabke_widgets.dart';

class AdminConsoleScreen extends ConsumerStatefulWidget {
  const AdminConsoleScreen({super.key});

  @override
  ConsumerState<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends ConsumerState<AdminConsoleScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final pendingCount = state.pendingVerifyCount;

    final tabs = [
      (Icons.verified_outlined, 'Verify', pendingCount),
      (Icons.checklist_rounded, 'Buy List', 0),
      (Icons.elevator_outlined, 'Lift Drop', 0),
      (Icons.tune_rounded, 'Manage', 0),
    ];

    return ResponsiveFrame(
      maxWidth: _tab == 3 ? 920 : 540,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.pop(),
          ),
          title: Row(
            children: [
              const Text('Admin'),
              const SizedBox(width: 8),
              StatusPill(
                label: state.activeSlot.code,
                bg: c.ink,
                fg: c.surface,
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  formatRupees(state.activeSlot.verifiedTotalPaise),
                  style: SabkeTheme.mono(
                    context,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.brand,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: AppMotion.reduced(context)
              ? Duration.zero
              : const Duration(milliseconds: 230),
          switchInCurve: AppMotion.easeOutExpo,
          child: switch (_tab) {
            0 => const _VerifyTab(key: ValueKey('verify')),
            1 => const _BuyListTab(key: ValueKey('buylist')),
            2 => const _LiftDropTab(key: ValueKey('lift')),
            _ => const _ManageTab(key: ValueKey('manage')),
          },
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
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
                      AnimatedPositioned(
                        duration: AppMotion.reduced(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: AppMotion.easeOutExpo,
                        left: _tab * tabW + tabW * 0.25,
                        top: 0,
                        width: tabW * 0.5,
                        height: 2.5,
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.ink,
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
                                  setState(() => _tab = i);
                                },
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Icon(
                                          tabs[i].$1,
                                          size: 21,
                                          color: i == _tab ? c.ink : c.inkMuted,
                                        ),
                                        if (tabs[i].$3 > 0)
                                          Positioned(
                                            right: -8,
                                            top: -4,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 5, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: c.amberFill,
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                '${tabs[i].$3}',
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF161614),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      tabs[i].$2,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: i == _tab
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: i == _tab ? c.ink : c.inkMuted,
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

// ============================================================================
// TAB 1: PAYMENT VERIFICATION QUEUE
// ============================================================================

class _VerifyTab extends ConsumerWidget {
  const _VerifyTab({super.key});

  void _rejectDialog(BuildContext context, WidgetRef ref, OrderRecord order) {
    final reasons = [
      'UTR not found in bank app',
      'Amount mismatch',
      'Duplicate / invalid UTR',
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reject ${order.orderCode}', style: ctx.text.titleMedium),
            const SizedBox(height: 12),
            for (final r in reasons) ...[
              SabkeButton(
                label: r,
                variant: SabkeButtonVariant.secondary,
                height: 46,
                onPressed: () {
                  ref
                      .read(sabkeProvider.notifier)
                      .adminVerifyOrder(order.id, approve: false, reason: r);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  void _showScreenshot(BuildContext context, OrderRecord order) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${order.orderCode} · ${formatRupees(order.totalPayablePaise)}',
                  style: ctx.text.titleSmall),
              const SizedBox(height: 12),
              if (order.screenshotBytes != null)
                InteractiveViewer(
                  child: Image.memory(order.screenshotBytes!, height: 320, fit: BoxFit.contain),
                )
              else
                Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: ctx.colors.surfaceSunken,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.image_outlined, size: 32, color: ctx.colors.inkMuted),
                      const SizedBox(height: 8),
                      Text('Sample demo receipt preview', style: ctx.text.bodySmall),
                      Text(formatUtr(order.utrNumber),
                          style: SabkeTheme.mono(ctx, fontSize: 13)),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final pending = state.orders
        .where((o) =>
            o.slotId == state.activeSlotId &&
            o.status == OrderStatus.pendingVerification)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SabkeCard(
          padding: const EdgeInsets.all(16),
          color: c.heroSurface,
          borderColor: c.heroSurface,
          child: SlotProgressBar(slot: state.activeSlot, onDark: true),
        ),
        const SizedBox(height: 14),
        if (pending.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: c.brandSoft, shape: BoxShape.circle),
                  child: Center(
                    child: AnimatedCheckPath(checked: true, color: c.brand, size: 26),
                  ),
                ),
                const SizedBox(height: 12),
                Text('All caught up', style: context.text.titleMedium),
                const SizedBox(height: 4),
                Text('No pending UPI payments to verify.', style: context.text.bodySmall),
              ],
            ),
          )
        else
          for (var i = 0; i < pending.length; i++) ...[
            StaggerReveal(
              key: ValueKey(pending[i].id),
              index: i,
              child: SabkeCard(
                padding: const EdgeInsets.all(15),
                borderColor: c.amber.withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pending[i].studentName,
                                  style: context.text.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                'Room ${pending[i].roomTag} · ${pending[i].orderCode}',
                                style: context.text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatRupees(pending[i].totalPayablePaise,
                              forceDecimals: pending[i].paisaOffsetPaise > 0),
                          style: SabkeTheme.mono(
                            context,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: c.surfaceSunken,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Text('UTR', style: context.text.labelSmall),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              formatUtr(pending[i].utrNumber),
                              style: SabkeTheme.mono(context, fontSize: 13.5),
                            ),
                          ),
                          CopyPill(valueToCopy: pending[i].utrNumber),
                        ],
                      ),
                    ),
                    if (pending[i].screenshotBytes != null ||
                        pending[i].hasDemoScreenshot) ...[
                      const SizedBox(height: 10),
                      PressScale(
                        onTap: () => _showScreenshot(context, pending[i]),
                        child: Row(
                          children: [
                            Icon(Icons.photo_outlined, size: 16, color: c.inkSecondary),
                            const SizedBox(width: 6),
                            Text(
                              'View payment screenshot',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: c.inkSecondary,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SabkeButton(
                            label: 'Reject',
                            variant: SabkeButtonVariant.danger,
                            height: 48,
                            onPressed: () => _rejectDialog(context, ref, pending[i]),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: SabkeButton(
                            label: 'Approve Payment',
                            icon: Icons.check_rounded,
                            height: 48,
                            onPressed: () {
                              HapticFeedback.mediumImpact();
                              ref
                                  .read(sabkeProvider.notifier)
                                  .adminVerifyOrder(pending[i].id, approve: true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

// ============================================================================
// TAB 2: GROUPED MASTER BUY LIST
// ============================================================================

class _BuyListTab extends ConsumerWidget {
  const _BuyListTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);
    final list = ctrl.buyListForSlot(state.activeSlotId);

    final customRequests = <(OrderRecord, OrderLineRecord)>[];
    for (final o in state.orders) {
      if (o.slotId != state.activeSlotId) continue;
      if (o.status != OrderStatus.verifiedQueued &&
          o.status != OrderStatus.slotLocked &&
          o.status != OrderStatus.orderedOnPlatform &&
          o.status != OrderStatus.outForDelivery) {
        continue;
      }
      for (final it in o.items) {
        if (it.isCustom) customRequests.add((o, it));
      }
    }

    final checkedCount = list.where((e) => e.isChecked).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Master Buy List', style: context.text.titleMedium),
                  Text(
                    '$checkedCount / ${list.length} SKUs added on Zepto/Blinkit',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
              const Spacer(),
              CopyPill(
                label: 'Copy All',
                valueToCopy: list
                    .map((i) => '${i.totalQty}x ${i.name} ${i.variantLabel} (${formatRupees(i.unitPricePaise)})')
                    .join('\n'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text('No verified orders in this slot yet.', style: context.text.bodySmall),
            ),
          )
        else
          for (var i = 0; i < list.length; i++) ...[
            PressScale(
              scale: 0.985,
              onTap: () => ctrl.adminToggleBuyCheck(state.activeSlotId, list[i].productId),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: list[i].isChecked ? c.surfaceSunken : c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: list[i].isChecked ? c.brand.withValues(alpha: 0.35) : c.border,
                  ),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: list[i].isChecked ? c.brand : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: list[i].isChecked ? c.brand : c.borderStrong,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: AnimatedCheckPath(
                          checked: list[i].isChecked,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '${list[i].totalQty}×',
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.surface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${list[i].name} (${list[i].variantLabel})',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: list[i].isChecked ? c.inkMuted : c.ink,
                              decoration: list[i].isChecked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(
                            '${list[i].categoryName} · ${list[i].orderCount} order(s)',
                            style: context.text.bodySmall?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatRupees(list[i].unitPricePaise),
                      style: SabkeTheme.mono(context, fontSize: 12.5, color: c.inkSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

        if (customRequests.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('CUSTOM ITEM REQUESTS', style: context.text.labelSmall),
          const SizedBox(height: 8),
          for (final (order, item) in customRequests) ...[
            SabkeCard(
              padding: const EdgeInsets.all(14),
              borderColor: c.amber.withValues(alpha: 0.4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item.quantity}× ${item.name}',
                            style: context.text.titleSmall),
                        Text(
                          '${order.studentName} (${order.roomTag}) · max ${formatRupees(item.unitPricePaise)}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (item.productUrl != null)
                    PressScale(
                      onTap: () => launchUrl(Uri.parse(item.productUrl!)),
                      child: Icon(Icons.open_in_new_rounded, size: 18, color: c.ink),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],

        const SizedBox(height: 16),
        SabkeButton(
          label: 'Mark Slot Ordered on Zepto / Blinkit',
          icon: Icons.local_shipping_outlined,
          onPressed: () {
            ctrl.adminSetSlotStatus(state.activeSlotId, SlotStatus.ordered);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('All verified students notified: Ordered on platform!')),
            );
          },
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 3: FLOOR-SORTED LIFT DELIVERY DROP LIST
// ============================================================================

class _LiftDropTab extends ConsumerWidget {
  const _LiftDropTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);

    final dropOrders = state.orders
        .where((o) =>
            o.slotId == state.activeSlotId &&
            (o.status == OrderStatus.verifiedQueued ||
                o.status == OrderStatus.slotLocked ||
                o.status == OrderStatus.orderedOnPlatform ||
                o.status == OrderStatus.outForDelivery ||
                o.status == OrderStatus.delivered))
        .toList()
      ..sort((a, b) {
        final blk = a.block.compareTo(b.block);
        if (blk != 0) return blk;
        final fl = a.floor.compareTo(b.floor);
        if (fl != 0) return fl;
        return a.room.compareTo(b.room);
      });

    final deliveredCount =
        dropOrders.where((o) => o.status == OrderStatus.delivered).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Text('Lift Delivery Checklist', style: context.text.titleMedium),
              const Spacer(),
              StatusPill(
                label: '$deliveredCount / ${dropOrders.length} dropped',
                bg: c.brandSoft,
                fg: c.brand,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (dropOrders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text('No verified rooms ready for delivery yet.',
                  style: context.text.bodySmall),
            ),
          )
        else ...[
          for (var i = 0; i < dropOrders.length; i++) ...[
            if (i == 0 || dropOrders[i].floor != dropOrders[i - 1].floor) ...[
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 6),
                child: Text(
                  '${dropOrders[i].block.toUpperCase()} · FLOOR ${dropOrders[i].floor}',
                  style: context.text.labelSmall,
                ),
              ),
            ],
            _LiftRoomCard(
              order: dropOrders[i],
              onDelivered: () {
                HapticFeedback.mediumImpact();
                ctrl.adminMarkOrderDelivered(dropOrders[i].id);
              },
              onOos: (itemId, refund) => ctrl.adminMarkItemOos(
                orderId: dropOrders[i].id,
                itemId: itemId,
                refund: refund,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _LiftRoomCard extends StatelessWidget {
  const _LiftRoomCard({
    required this.order,
    required this.onDelivered,
    required this.onOos,
  });

  final OrderRecord order;
  final VoidCallback onDelivered;
  final void Function(String itemId, bool refund) onOos;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = order.status == OrderStatus.delivered;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: done ? 0.62 : 1,
      child: SabkeCard(
        padding: const EdgeInsets.all(14),
        borderColor: done ? c.brand.withValues(alpha: 0.35) : c.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: done ? c.brandSoft : c.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.roomTag,
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: done ? c.brand : c.surface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(order.studentName, style: context.text.titleSmall),
                ),
                StatusPill(
                  label: order.oosPreference.shortLabel,
                  bg: order.oosPreference == OosPreference.refundUpi
                      ? c.amberSoft
                      : c.surfaceSunken,
                  fg: order.oosPreference == OosPreference.refundUpi
                      ? c.amber
                      : c.inkSecondary,
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: Icon(Icons.call_outlined, size: 19, color: c.inkSecondary),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => launchUrl(Uri.parse('tel:${order.studentPhone}')),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final it in order.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Text('${it.quantity}×',
                        style: SabkeTheme.mono(context, fontSize: 12.5)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${it.name} (${it.variantLabel})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          decoration: it.status == ItemFulfillmentStatus.oosRefundPending
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                    if (!done && it.status == ItemFulfillmentStatus.pending)
                      GestureDetector(
                        onTap: () => onOos(
                          it.id,
                          order.oosPreference == OosPreference.refundUpi,
                        ),
                        child: Text(
                          'Mark OOS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.danger,
                          ),
                        ),
                      )
                    else if (it.status == ItemFulfillmentStatus.oosRefundPending)
                      Text('Refund ${formatRupees(it.lineTotalPaise)}',
                          style: TextStyle(fontSize: 11, color: c.danger, fontWeight: FontWeight.w700))
                    else if (it.status == ItemFulfillmentStatus.oosSwapped)
                      Text('Swapped',
                          style: TextStyle(fontSize: 11, color: c.amber, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SabkeButton(
              label: done ? 'Delivered' : 'Mark Delivered',
              icon: Icons.check_rounded,
              variant: done ? SabkeButtonVariant.secondary : SabkeButtonVariant.primary,
              height: 44,
              onPressed: done ? null : onDelivered,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 4: CATALOG, CSV IMPORT/EXPORT & SLOT CONTROLS
// ============================================================================

class _ManageTab extends ConsumerStatefulWidget {
  const _ManageTab({super.key});

  @override
  ConsumerState<_ManageTab> createState() => _ManageTabState();
}

class _ManageTabState extends ConsumerState<_ManageTab> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportCsv(String? slotId) async {
    final csv = ref.read(sabkeProvider.notifier).buildOrdersCsv(slotId: slotId);
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final name = 'sabkesath_orders_$stamp.csv';
    try {
      final msg = await exportCsvFile(csv, name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _importCsv() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      final file = result.firstOrNull;
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final count = ref.read(sabkeProvider.notifier).adminImportCsv(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported / updated $count SKU(s).')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV error: $e')),
      );
    }
  }

  void _editMinPool(DeliverySlot slot) {
    final ctrl = TextEditingController(
      text: (slot.minPoolPaise / 100).round().toString(),
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Minimum Target'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minimum pool amount (₹)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim()) ?? 199;
              ref
                  .read(sabkeProvider.notifier)
                  .adminUpdateSlotMinPool(slot.id, v * 100);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _addProductSheet() {
    final nameCtrl = TextEditingController();
    final varCtrl = TextEditingController();
    final brandCtrl = TextEditingController();
    final mrpCtrl = TextEditingController();
    var catSlug = kCategories.first.slug;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add New SKU', style: ctx.text.headlineSmall),
              const SizedBox(height: 12),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Product name')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: varCtrl, decoration: const InputDecoration(labelText: 'Pack / flavor (e.g. 48g)'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: mrpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'MRP (₹)'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'Brand')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: catSlug,
                items: [
                  for (final cat in kCategories)
                    DropdownMenuItem(value: cat.slug, child: Text(cat.name)),
                ],
                onChanged: (v) => setModal(() => catSlug = v ?? catSlug),
              ),
              const SizedBox(height: 14),
              SabkeButton(
                label: 'Save SKU',
                onPressed: () {
                  final mrp = double.tryParse(mrpCtrl.text.trim()) ?? 0;
                  if (nameCtrl.text.trim().isEmpty || mrp <= 0) return;
                  final id = 'p-${DateTime.now().millisecondsSinceEpoch}';
                  ref.read(sabkeProvider.notifier).adminUpsertProduct(Product(
                        id: id,
                        skuCode: 'SKU-${id.substring(id.length - 5)}',
                        categorySlug: catSlug,
                        name: nameCtrl.text.trim(),
                        variantLabel: varCtrl.text.trim().isEmpty ? 'Standard' : varCtrl.text.trim(),
                        brand: brandCtrl.text.trim(),
                        mrpPaise: (mrp * 100).round(),
                      ));
                  Navigator.pop(ctx);
                },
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
    final ctrl = ref.read(sabkeProvider.notifier);
    final slot = state.activeSlot;
    final nextSlot = state.slots.firstWhere(
      (s) => s.id != slot.id,
      orElse: () => slot,
    );
    final q = _searchCtrl.text.trim().toLowerCase();
    final catalog = state.products
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.brand.toLowerCase().contains(q))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        // Slot controls & unmet-minimum banner
        Text('SLOT CONTROLS', style: context.text.labelSmall),
        const SizedBox(height: 8),
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(slot.label, style: context.text.titleMedium),
                        Text(
                          'Min target ${formatRupees(slot.minPoolPaise)} · ${slot.status.name.toUpperCase()}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _editMinPool(slot),
                    child: const Text('Edit Target'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SabkeButton(
                    label: slot.status == SlotStatus.open ? 'Lock Slot' : 'Reopen Slot',
                    variant: SabkeButtonVariant.secondary,
                    height: 40,
                    expand: false,
                    onPressed: () => ctrl.adminSetSlotStatus(
                      slot.id,
                      slot.status == SlotStatus.open ? SlotStatus.locked : SlotStatus.open,
                    ),
                  ),
                  SabkeButton(
                    label: 'Rollover → ${nextSlot.code}',
                    variant: SabkeButtonVariant.ink,
                    height: 40,
                    expand: false,
                    onPressed: () {
                      try {
                        final msg = ctrl.adminRolloverSlot(slot.id, nextSlot.id);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
                        );
                      }
                    },
                  ),
                  SabkeButton(
                    label: 'Cancel & Refund',
                    variant: SabkeButtonVariant.danger,
                    height: 40,
                    expand: false,
                    onPressed: () {
                      final n = ctrl.adminCancelSlotForRefund(slot.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Flagged $n order(s) for refund.')),
                      );
                    },
                  ),
                ],
              ),
              const Divider(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('1–9p Unique Offset Discount', style: context.text.titleSmall),
                        Text('Prevents identical-amount collisions', style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  Switch(
                    value: state.settings.enablePaisaOffset,
                    activeThumbColor: c.brand,
                    onChanged: (v) => ctrl.adminUpdateSettings(
                      state.settings.copyWith(enablePaisaOffset: v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Export & CSV Import
        Text('EXPORTS & BULK CATALOG', style: context.text.labelSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SabkeButton(
                label: 'Export Orders CSV',
                icon: Icons.file_download_outlined,
                height: 44,
                onPressed: () => _exportCsv(null),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SabkeButton(
                label: 'Import Catalog CSV',
                icon: Icons.upload_file_outlined,
                variant: SabkeButtonVariant.secondary,
                height: 44,
                onPressed: _importCsv,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Inventory toggles
        Row(
          children: [
            Text('CATALOG (${catalog.length} SKUS)', style: context.text.labelSmall),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add SKU'),
              onPressed: _addProductSheet,
            ),
          ],
        ),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Filter products to toggle stock...',
            prefixIcon: Icon(Icons.search_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 10),
        SabkeCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < catalog.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${catalog[i].name} (${catalog[i].variantLabel})',
                                style: context.text.titleSmall),
                            Text(
                              '${formatRupees(catalog[i].mrpPaise)} · ${catalog[i].skuCode}',
                              style: SabkeTheme.mono(context,
                                  fontSize: 11.5, color: c.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: catalog[i].inStock,
                        activeThumbColor: c.brand,
                        onChanged: (_) => ctrl.adminToggleProductStock(catalog[i].id),
                      ),
                    ],
                  ),
                ),
                if (i < catalog.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
