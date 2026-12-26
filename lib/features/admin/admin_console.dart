import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/data/seed_catalog.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/services/analytics_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/platform_export.dart';
import '../../core/widgets/home_atmosphere.dart';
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
      (Icons.dashboard_rounded, Icons.dashboard_outlined, 'Overview', pendingCount),
      (Icons.checklist_rounded, Icons.checklist_outlined, 'Buy List', 0),
      (Icons.elevator_rounded, Icons.elevator_outlined, 'Drop List', 0),
      (Icons.tune_rounded, Icons.tune_outlined, 'Manage', 0),
    ];

    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final bodyView = AnimatedSwitcher(
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: AppMotion.easeOutExpo,
      child: switch (_tab) {
        0 => _OverviewTab(
            key: const ValueKey('overview'),
            onJumpToTab: (i) => setState(() => _tab = i),
          ),
        1 => const _BuyListTab(key: ValueKey('buylist')),
        2 => const _LiftDropTab(key: ValueKey('lift')),
        _ => const _ManageTab(key: ValueKey('manage')),
      },
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: Row(
          children: [
            // Full-width Admin Web Desktop Sidebar Cockpit (O)
            Container(
              width: 240,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(right: BorderSide(color: c.border)),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: c.ink,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Center(
                              child: Icon(Icons.shield_outlined,
                                  size: 18, color: c.surface),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('SabkeSath',
                                    style: context.text.titleMedium),
                                Text('Desktop Admin',
                                    style: context.text.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    for (var i = 0; i < tabs.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        child: PressScale(
                          onTap: () => setState(() => _tab = i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                            decoration: BoxDecoration(
                              color: _tab == i
                                  ? c.brandSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _tab == i ? tabs[i].$1 : tabs[i].$2,
                                  size: 20,
                                  color:
                                      _tab == i ? c.brand : c.inkSecondary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    tabs[i].$3,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: _tab == i
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color:
                                          _tab == i ? c.brand : c.ink,
                                    ),
                                  ),
                                ),
                                if (tabs[i].$4 > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: c.amberFill,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${tabs[i].$4}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          SabkeButton(
                            label: 'Switch to Shop Mode',
                            icon: Icons.storefront_outlined,
                            variant: SabkeButtonVariant.secondary,
                            height: 40,
                            onPressed: () {
                              ref
                                  .read(sabkeProvider.notifier)
                                  .setAdminViewMode(false);
                              context.go('/home');
                            },
                          ),
                          const SizedBox(height: 8),
                          SabkeButton(
                            label: c.isDark ? 'Light Mode' : 'Night Mode',
                            icon: c.isDark
                                ? Icons.wb_sunny_outlined
                                : Icons.dark_mode_outlined,
                            variant: SabkeButtonVariant.secondary,
                            height: 38,
                            onPressed: () => ref
                                .read(sabkeProvider.notifier)
                                .toggleThemeMode(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: bodyView,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ResponsiveFrame(
      maxWidth: _tab == 3 ? 920 : 540,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 62,
          titleSpacing: 16,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: c.border),
          ),
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.ink,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Icon(Icons.shield_outlined,
                      size: 18, color: c.surface),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admin Console',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium?.copyWith(height: 1.1),
                    ),
                    Text(
                      state.settings.appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Instant Admin <-> Shop mode toggle
              _ModeTogglePill(
                onSelectShop: () {
                  HapticFeedback.selectionClick();
                  ref.read(sabkeProvider.notifier).setAdminViewMode(false);
                  context.go('/home');
                },
              ),
              const SizedBox(width: 6),
              PressScale(
                onTap: () => ref.read(sabkeProvider.notifier).toggleThemeMode(),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    c.isDark
                        ? Icons.wb_sunny_outlined
                        : Icons.dark_mode_outlined,
                    size: 17,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: bodyView,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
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
                          setState(() => _tab = i);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: AppMotion.easeOutExpo,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 5),
                              decoration: BoxDecoration(
                                color: i == _tab
                                    ? c.brandSoft
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    i == _tab ? tabs[i].$1 : tabs[i].$2,
                                    size: 21,
                                    color: i == _tab ? c.brand : c.inkMuted,
                                  ),
                                  if (tabs[i].$4 > 0)
                                    Positioned(
                                      right: -9,
                                      top: -5,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: c.amberFill,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          '${tabs[i].$4}',
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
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
                                fontWeight: i == _tab
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: i == _tab ? c.ink : c.inkMuted,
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

class _ModeTogglePill extends StatelessWidget {
  const _ModeTogglePill({
    required this.onSelectShop,
  });

  final VoidCallback onSelectShop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.ink,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Admin',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: c.surface,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSelectShop,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              child: Text(
                'Shop',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: c.inkSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 0: OVERVIEW COCKPIT (LIVE KPIs + VERIFY QUEUE + ALL ORDERS FEED)
// ============================================================================

class _OverviewTab extends ConsumerStatefulWidget {
  const _OverviewTab({super.key, required this.onJumpToTab});
  final ValueChanged<int> onJumpToTab;

  @override
  ConsumerState<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<_OverviewTab> {
  String _orderFilter = 'all'; // all | active | delivered | rejected | refunds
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

  void _rejectDialog(BuildContext context, OrderRecord order) {
    final reasons = [
      'Payment not received in bank app',
      'Amount mismatch',
      'Duplicate / invalid payment',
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
              Text(
                '${order.orderCode} · ${formatRupees(order.totalPayablePaise)}',
                style: ctx.text.titleSmall,
              ),
              const SizedBox(height: 12),
              if (order.screenshotBytes != null)
                InteractiveViewer(
                  child: Image.memory(
                    order.screenshotBytes!,
                    height: 320,
                    cacheWidth: 960,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Could not render screenshot.'),
                    ),
                  ),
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
                      Icon(Icons.image_outlined,
                          size: 32, color: ctx.colors.inkMuted),
                      const SizedBox(height: 8),
                      Text('Payment screenshot on file',
                          style: ctx.text.bodySmall),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close')),
            ],
          ),
        ),
      ),
    );
  }

  void _openOrderInspector(BuildContext context, OrderRecord order) {
    final c = context.colors;
    final ctrl = ref.read(sabkeProvider.notifier);
    final (bg, fg, dot) = orderStatusColors(context, order.status);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 14, 20, MediaQuery.of(ctx).padding.bottom + 24),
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(order.studentName, style: ctx.text.headlineSmall),
                        const SizedBox(height: 2),
                        Text(
                          '${order.roomTag} · Floor ${order.floor} · ${order.slotLabel}',
                          style: ctx.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: order.status.label,
                    bg: bg,
                    fg: fg,
                    dotColor: dot,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text('ORDER CODE', style: ctx.text.labelSmall),
                        const Spacer(),
                        Text(order.orderCode,
                            style: SabkeTheme.code(ctx, fontSize: 12.5)),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      children: [
                        Text('PHONE', style: ctx.text.labelSmall),
                        const Spacer(),
                        Text(order.studentPhone,
                            style: SabkeTheme.code(ctx, fontSize: 12.5)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        PressScale(
                          onTap: () => launchUrl(
                              Uri.parse('tel:${order.studentPhone}')),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: c.brandSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Call',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: c.brand,
                              ),
                            ),
                          ),
                        ),
                        PressScale(
                          onTap: () {
                            final digits = order.studentPhone
                                .replaceAll(RegExp(r'\D'), '');
                            final e164 =
                                digits.length == 10 ? '91$digits' : digits;
                            final msg = Uri.encodeComponent(
                              'Hi ${order.studentName}! Checking your SabkeSath order ${order.orderCode} (${formatRupees(order.totalPayablePaise)}).',
                            );
                            launchUrl(
                              Uri.parse('https://wa.me/$e164?text=$msg'),
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: c.brand,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'WhatsApp',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        PressScale(
                          onTap: () async {
                            try {
                              await ref
                                  .read(sabkeProvider.notifier)
                                  .adminSetWhatsappVerified(order.userId, true);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Marked ${order.studentName} as WhatsApp Verified!',
                                    ),
                                  ),
                                );
                              }
                            } catch (_) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Run migration 008 first to save WA status.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: c.canvas,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.borderStrong),
                            ),
                            child: Text(
                              'WA Verify ✓',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text('ITEMS (${order.items.length})',
                  style: ctx.text.labelSmall),
              const SizedBox(height: 8),
              for (final it in order.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Text('${it.quantity}×',
                          style: SabkeTheme.mono(ctx,
                              fontSize: 13, color: c.inkSecondary)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${it.name} (${it.variantLabel})',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        it.status == ItemFulfillmentStatus.oosSwapped
                            ? 'Swapped'
                            : (it.status ==
                                    ItemFulfillmentStatus.oosRefundPending
                                ? 'OOS Refund'
                                : formatRupees(it.lineTotalPaise)),
                        style: SabkeTheme.mono(
                          ctx,
                          fontSize: 12.5,
                          color: it.status ==
                                  ItemFulfillmentStatus.oosRefundPending
                              ? c.danger
                              : c.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 18),
              Row(
                children: [
                  Text('Total Paid', style: ctx.text.titleMedium),
                  const Spacer(),
                  Text(
                    formatRupees(order.totalPayablePaise,
                        forceDecimals: order.paisaOffsetPaise > 0),
                    style: SabkeTheme.mono(ctx,
                        fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              if (order.refundDuePaise > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Refund owed: ${formatRupees(order.refundDuePaise)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.danger,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (order.status == OrderStatus.pendingVerification)
                Row(
                  children: [
                    Expanded(
                      child: SabkeButton(
                        label: 'Reject',
                        variant: SabkeButtonVariant.danger,
                        onPressed: () {
                          Navigator.pop(ctx);
                          _rejectDialog(context, order);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SabkeButton(
                        label: 'Approve Payment',
                        icon: Icons.check_rounded,
                        onPressed: () {
                          ctrl.adminVerifyOrder(order.id, approve: true);
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  ],
                )
              else if (order.status != OrderStatus.delivered &&
                  order.status != OrderStatus.rejected &&
                  order.status != OrderStatus.refunded)
                SabkeButton(
                  label: 'Mark Delivered',
                  icon: Icons.check_rounded,
                  onPressed: () {
                    ctrl.adminMarkOrderDelivered(order.id);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    final csv = ref.read(sabkeProvider.notifier).buildOrdersCsv();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final msg = await exportCsvFile(csv, 'sabkesath_orders_$stamp.csv');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Export failed. Please try again.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);
    final slot = state.activeSlot;
    final remaining = slot.cutoffAt.difference(_now);
    final isClosed = remaining.isNegative || slot.status != SlotStatus.open;

    final pending = state.orders
        .where((o) =>
            o.slotId == slot.id && o.status == OrderStatus.pendingVerification)
        .toList();

    final slotVerifiedOrders = state.orders
        .where((o) =>
            o.slotId == slot.id &&
            (o.status == OrderStatus.verifiedQueued ||
                o.status == OrderStatus.slotLocked ||
                o.status == OrderStatus.orderedOnPlatform ||
                o.status == OrderStatus.outForDelivery ||
                o.status == OrderStatus.delivered))
        .toList();

    final deliveredInSlot = slotVerifiedOrders
        .where((o) => o.status == OrderStatus.delivered)
        .length;
    final totalRefundDuePaise = state.orders.fold<int>(
      0,
      (sum, o) => sum + o.refundDuePaise,
    );

    // Filtered order history across ALL slots (never looks empty!)
    final feedOrders = state.orders.where((o) {
      return switch (_orderFilter) {
        'active' => o.isActive,
        'delivered' => o.status == OrderStatus.delivered,
        'rejected' => o.status == OrderStatus.rejected,
        'refunds' => o.refundDuePaise > 0 ||
            o.status == OrderStatus.cancelledRefundPending ||
            o.status == OrderStatus.oosRefunded,
        _ => true,
      };
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Slot Switcher Chips
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in state.slots)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PressScale(
                    onTap: () => ctrl.selectSlot(s.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: s.id == slot.id ? c.ink : c.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: s.id == slot.id ? c.ink : c.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            s.code,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: s.id == slot.id ? c.surface : c.ink,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            s.status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: s.id == slot.id
                                  ? c.surface.withValues(alpha: 0.72)
                                  : (s.status == SlotStatus.open
                                      ? c.brand
                                      : c.inkMuted),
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

        const SizedBox(height: 12),

        // Bold Dark Hero Cockpit Card
        Container(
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
                  StatusPill(
                    label: slot.status.name.toUpperCase(),
                    bg: slot.status == SlotStatus.open
                        ? const Color(0xFF22C55E).withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.14),
                    fg: slot.status == SlotStatus.open
                        ? const Color(0xFF4ADE80)
                        : Colors.white,
                    dotColor: slot.status == SlotStatus.open
                        ? const Color(0xFF22C55E)
                        : const Color(0xFF9CA3AF),
                    pulse: slot.status == SlotStatus.open,
                  ),
                  const Spacer(),
                  FlipText(
                    text: isClosed ? 'Cutoff passed' : formatCountdown(remaining),
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isClosed ? c.heroMuted : Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                slot.label,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: c.heroInk,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              SlotProgressBar(slot: slot, onDark: true),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 2x2 Live KPI Grid (always rich & informative!)
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'VERIFIED POOL',
                value: formatRupees(slot.verifiedTotalPaise),
                sub: '${slot.verifiedOrderCount} order(s)',
                accent: c.brand,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: 'PENDING UPI',
                value: '${pending.length}',
                sub: pending.isEmpty
                    ? 'Queue clear'
                    : formatRupees(slot.pendingTotalPaise),
                accent: pending.isEmpty ? c.inkSecondary : c.amber,
                highlightBorder: pending.isNotEmpty,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'ROOMS DROPPED',
                value: '$deliveredInSlot / ${slotVerifiedOrders.length}',
                sub: '${slotVerifiedOrders.length - deliveredInSlot} remaining',
                accent: c.ink,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: 'REFUNDS OWED',
                value: formatRupees(totalRefundDuePaise),
                sub: totalRefundDuePaise == 0 ? 'All settled' : 'Action needed',
                accent: totalRefundDuePaise > 0 ? c.danger : c.inkSecondary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Quick 1-tap founder action strip
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _quickChip(
                context,
                Icons.checklist_rounded,
                'Buy List',
                () => widget.onJumpToTab(1),
              ),
              _quickChip(
                context,
                Icons.elevator_outlined,
                'Lift Drop',
                () => widget.onJumpToTab(2),
              ),
              _quickChip(
                context,
                slot.status == SlotStatus.open
                    ? Icons.lock_outline_rounded
                    : Icons.lock_open_rounded,
                slot.status == SlotStatus.open ? 'Lock Slot' : 'Reopen',
                () => ctrl.adminSetSlotStatus(
                  slot.id,
                  slot.status == SlotStatus.open
                      ? SlotStatus.locked
                      : SlotStatus.open,
                ),
              ),
              _quickChip(
                context,
                Icons.file_download_outlined,
                'Export CSV',
                _exportCsv,
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Pending UPI Queue section
        Row(
          children: [
            Text('Payment verification', style: context.text.titleMedium),
            const Spacer(),
            if (pending.isNotEmpty)
              StatusPill(
                label: '${pending.length} waiting',
                bg: c.amberSoft,
                fg: c.amber,
                dotColor: c.amberFill,
                pulse: true,
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (pending.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.brandSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.brand.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                AnimatedCheckPath(checked: true, color: c.brand, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All UPI payments verified for ${slot.code}. New orders will appear here live.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.brand,
                    ),
                  ),
                ),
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
                borderColor: c.amber.withValues(alpha: 0.4),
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
                                '${pending[i].roomTag} · ${pending[i].orderCode}',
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
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (pending[i].screenshotBytes != null ||
                        pending[i].hasDemoScreenshot) ...[
                      const SizedBox(height: 10),
                      PressScale(
                        onTap: () => _showScreenshot(context, pending[i]),
                        child: Row(
                          children: [
                            Icon(Icons.photo_outlined,
                                size: 16, color: c.inkSecondary),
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
                            onPressed: () => _rejectDialog(context, pending[i]),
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
                              ctrl.adminVerifyOrder(pending[i].id,
                                  approve: true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

        const SizedBox(height: 22),

        // Full Orders Activity Feed (always populated with real & historical orders!)
        Row(
          children: [
            Text('All orders', style: context.text.titleMedium),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '${feedOrders.length}',
                style: SabkeTheme.mono(context,
                    fontSize: 11, color: c.inkSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (key, label) in const [
                ('all', 'All'),
                ('active', 'Active'),
                ('delivered', 'Delivered'),
                ('rejected', 'Rejected'),
                ('refunds', 'Refunds'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PressScale(
                    onTap: () => setState(() => _orderFilter = key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _orderFilter == key ? c.ink : c.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _orderFilter == key ? c.ink : c.border,
                        ),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _orderFilter == key
                              ? c.surface
                              : c.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        if (feedOrders.isEmpty)
          SabkeCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Center(
              child: Text(
                'No orders match this filter yet.',
                style: context.text.bodySmall,
              ),
            ),
          )
        else
          for (final order in feedOrders) ...[
            PressScale(
              scale: 0.988,
              onTap: () => _openOrderInspector(context, order),
              child: SabkeCard(
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.surfaceSunken,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          'F${order.floor}',
                          style: SabkeTheme.mono(context,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: c.ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${order.studentName} · ${order.roomTag}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleSmall,
                                ),
                              ),
                              Text(
                                formatRupees(order.totalPayablePaise),
                                style: SabkeTheme.mono(context,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            order.items.isEmpty
                                ? order.orderCode
                                : order.items
                                    .map((i) => '${i.quantity}× ${i.name}')
                                    .join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall
                                ?.copyWith(fontSize: 11.5),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Builder(builder: (context) {
                                final (bg, fg, dot) =
                                    orderStatusColors(context, order.status);
                                return StatusPill(
                                  label: order.status.label,
                                  bg: bg,
                                  fg: fg,
                                  dotColor: dot,
                                );
                              }),
                              const SizedBox(width: 8),
                              Text(
                                order.slotLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _quickChip(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: c.border),
            boxShadow: c.cardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: c.ink),
              const SizedBox(width: 6),
              Text(
                label,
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
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
    this.highlightBorder = false,
  });

  final String label;
  final String value;
  final String sub;
  final Color accent;
  final bool highlightBorder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SabkeCard(
      padding: const EdgeInsets.all(13),
      borderColor: highlightBorder ? accent.withValues(alpha: 0.45) : c.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.labelSmall?.copyWith(fontSize: 9.5)),
          const SizedBox(height: 5),
          Text(
            value,
            style: SabkeTheme.mono(
              context,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(sub, style: context.text.bodySmall?.copyWith(fontSize: 11.5)),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 1: GROUPED MASTER BUY LIST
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SabkeCard(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Master Buy List',
                            style: context.text.titleMedium),
                        Text(
                          '$checkedCount of ${list.length} SKUs picked on Zepto/Blinkit',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  CopyPill(
                    label: 'Copy All',
                    valueToCopy: list
                        .map((i) =>
                            '${i.totalQty}x ${i.name} ${i.variantLabel} (${formatRupees(i.unitPricePaise)})')
                        .join('\n'),
                  ),
                ],
              ),
              if (list.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: list.isEmpty ? 0 : checkedCount / list.length,
                    minHeight: 7,
                    backgroundColor: c.surfaceSunken,
                    color: c.brand,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          SabkeCard(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
            child: Center(
              child: Text(
                'No verified orders in ${state.activeSlot.code} yet.',
                style: context.text.bodySmall,
              ),
            ),
          )
        else
          for (var i = 0; i < list.length; i++) ...[
            PressScale(
              scale: 0.985,
              onTap: () => ctrl.adminToggleBuyCheck(
                  state.activeSlotId, list[i].productId),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: list[i].isChecked ? c.surfaceSunken : c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: list[i].isChecked
                        ? c.brand.withValues(alpha: 0.35)
                        : c.border,
                  ),
                  boxShadow: list[i].isChecked ? null : c.cardShadow,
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.ink,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${list[i].totalQty}×',
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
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
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: list[i].isChecked ? c.inkMuted : c.ink,
                              decoration: list[i].isChecked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(
                            '${list[i].categoryName} · ${list[i].orderCount} order(s)',
                            style: context.text.bodySmall
                                ?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatRupees(list[i].unitPricePaise),
                      style: SabkeTheme.mono(context,
                          fontSize: 12.5, color: c.inkSecondary),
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
                      child: Icon(Icons.open_in_new_rounded,
                          size: 18, color: c.ink),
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
          onPressed: list.isEmpty && customRequests.isEmpty
              ? null
              : () {
                  ctrl.adminSetSlotStatus(
                      state.activeSlotId, SlotStatus.ordered);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                            Text('Students updated: Ordered on platform!')),
                  );
                },
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 2: FLOOR-SORTED LIFT DELIVERY DROP LIST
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SabkeCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lift Delivery Checklist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      'Sorted ascending by Hostel & Floor',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
          SabkeCard(
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
            child: Center(
              child: Text('No verified rooms ready for delivery yet.',
                  style: context.text.bodySmall),
            ),
          )
        else ...[
          for (var i = 0; i < dropOrders.length; i++) ...[
            if (i == 0 ||
                dropOrders[i].floor != dropOrders[i - 1].floor ||
                dropOrders[i].block != dropOrders[i - 1].block) ...[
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
              onSuggestSwap: (itemId) async {
                final swapCtrl = TextEditingController();
                final name = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Suggest Substitute'),
                    content: TextField(
                      controller: swapCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Substitute item & price',
                        hintText: "e.g. Lay's Cream & Onion 48g (₹20)",
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, swapCtrl.text.trim()),
                        child: const Text('Send to Student'),
                      ),
                    ],
                  ),
                );
                Future<void>.delayed(
                  const Duration(milliseconds: 350),
                  swapCtrl.dispose,
                );
                if (name != null && name.isNotEmpty) {
                  await ctrl.adminSuggestItemSwap(
                    orderId: dropOrders[i].id,
                    itemId: itemId,
                    swapName: name,
                  );
                }
              },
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
    required this.onSuggestSwap,
  });

  final OrderRecord order;
  final VoidCallback onDelivered;
  final void Function(String itemId, bool refund) onOos;
  final void Function(String itemId) onSuggestSwap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = order.status == OrderStatus.delivered;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: done ? 0.65 : 1,
      child: SabkeCard(
        padding: const EdgeInsets.all(14),
        borderColor: done ? c.brand.withValues(alpha: 0.35) : c.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: done ? c.brandSoft : c.ink,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.roomTag,
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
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
                const SizedBox(width: 4),
                IconButton(
                  icon: Icon(Icons.call_outlined,
                      size: 19, color: c.inkSecondary),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      launchUrl(Uri.parse('tel:${order.studentPhone}')),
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
                          decoration:
                              it.status == ItemFulfillmentStatus.oosRefundPending
                                  ? TextDecoration.lineThrough
                                  : null,
                        ),
                      ),
                    ),
                    if (!done && it.status == ItemFulfillmentStatus.pending) ...[
                      GestureDetector(
                        onTap: () => onSuggestSwap(it.id),
                        child: Text(
                          'Swap',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.amber,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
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
                      ),
                    ]
                    else if (it.status ==
                        ItemFulfillmentStatus.oosRefundPending)
                      Text('Refund ${formatRupees(it.lineTotalPaise)}',
                          style: TextStyle(
                              fontSize: 11,
                              color: c.danger,
                              fontWeight: FontWeight.w700))
                    else if (it.status == ItemFulfillmentStatus.oosSwapped)
                      Text('Swapped',
                          style: TextStyle(
                              fontSize: 11,
                              color: c.amber,
                              fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SabkeButton(
              label: done ? 'Delivered' : 'Mark Delivered',
              icon: Icons.check_rounded,
              variant: done
                  ? SabkeButtonVariant.secondary
                  : SabkeButtonVariant.primary,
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
// TAB 3: SLOT CONTROLS, EXPORTS & CATALOG INVENTORY
// ============================================================================

class _ManageTab extends ConsumerStatefulWidget {
  const _ManageTab({super.key});

  @override
  ConsumerState<_ManageTab> createState() => _ManageTabState();
}

class _ManageTabState extends ConsumerState<_ManageTab> {
  final _searchCtrl = TextEditingController();
  String? _selectedSlotId;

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
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Export failed. Please try again.'))),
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
      final count =
          await ref.read(sabkeProvider.notifier).adminImportCsv(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved $count SKU(s) to database.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not import CSV. Check the file format.'))),
      );
    }
  }

  void _editSlotTiming(DeliverySlot slot) {
    final c = context.colors;
    final labelCtrl = TextEditingController(text: slot.label);
    final codeCtrl = TextEditingController(text: slot.code);
    final minPoolCtrl = TextEditingController(
      text: (slot.minPoolPaise / 100).round().toString(),
    );

    DateTime dropAt = slot.dropAt.toLocal();
    DateTime cutoffAt = slot.cutoffAt.toLocal();
    int? selectedLeadMins = () {
      final diff = dropAt.difference(cutoffAt).inMinutes;
      return const [5, 10, 15, 20, 30].contains(diff) ? diff : null;
    }();
    String? error;
    bool saving = false;

    String defaultCodeFor(TimeOfDay t) {
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      final suffix = t.hour >= 12 ? 'PM' : 'AM';
      return t.minute == 0
          ? '$h$suffix'
          : '$h:${t.minute.toString().padLeft(2, '0')}$suffix';
    }

    String defaultLabelFor(TimeOfDay t) {
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      final suffix = t.hour >= 12 ? 'PM' : 'AM';
      final mm = t.minute.toString().padLeft(2, '0');
      return '$h:$mm $suffix Drop';
    }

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
                Text('Edit Slot Timing', style: ctx.text.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Changes reflect live on the student slot board and schedule.',
                  style: ctx.text.bodySmall,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: labelCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Display label',
                          hintText: '8:00 PM Drop',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: codeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Short code',
                          hintText: '8PM',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: PressScale(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: TimeOfDay.fromDateTime(dropAt),
                          );
                          if (picked == null) return;
                          final updatedDrop = DateTime(
                            dropAt.year,
                            dropAt.month,
                            dropAt.day,
                            picked.hour,
                            picked.minute,
                          );
                          setModal(() {
                            dropAt = updatedDrop;
                            if (selectedLeadMins != null) {
                              cutoffAt = updatedDrop.subtract(
                                Duration(minutes: selectedLeadMins!),
                              );
                            }
                            labelCtrl.text = defaultLabelFor(picked);
                            codeCtrl.text = defaultCodeFor(picked);
                            error = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('DROP TIME',
                                  style: ctx.text.labelSmall
                                      ?.copyWith(fontSize: 9.5)),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(Icons.schedule_rounded,
                                      size: 16, color: c.brand),
                                  const SizedBox(width: 6),
                                  Text(
                                    formatIstTime(dropAt),
                                    style: SabkeTheme.mono(
                                      ctx,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PressScale(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: TimeOfDay.fromDateTime(cutoffAt),
                          );
                          if (picked == null) return;
                          setModal(() {
                            cutoffAt = DateTime(
                              cutoffAt.year,
                              cutoffAt.month,
                              cutoffAt.day,
                              picked.hour,
                              picked.minute,
                            );
                            final diff = dropAt.difference(cutoffAt).inMinutes;
                            selectedLeadMins =
                                const [5, 10, 15, 20, 30].contains(diff)
                                    ? diff
                                    : null;
                            error = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('FREEZE / CUTOFF',
                                  style: ctx.text.labelSmall
                                      ?.copyWith(fontSize: 9.5)),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(Icons.lock_clock_outlined,
                                      size: 16, color: c.amber),
                                  const SizedBox(width: 6),
                                  Text(
                                    formatIstTime(cutoffAt),
                                    style: SabkeTheme.mono(
                                      ctx,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('CUTOFF BEFORE DROP', style: ctx.text.labelSmall),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final mins in const [5, 10, 15, 20, 30])
                      PressScale(
                        onTap: () => setModal(() {
                          selectedLeadMins = mins;
                          cutoffAt = dropAt.subtract(Duration(minutes: mins));
                          error = null;
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: selectedLeadMins == mins
                                ? c.brand
                                : c.surfaceSunken,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$mins min',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selectedLeadMins == mins
                                  ? Colors.white
                                  : c.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: minPoolCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Minimum pool target (₹)',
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
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: c.brandSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Preview: Locks ${formatIstTime(cutoffAt)} · Drops ${formatIstTime(dropAt)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.brand,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SabkeButton(
                  label: saving ? 'Saving...' : 'Save Slot Timing',
                  icon: Icons.check_rounded,
                  onPressed: saving
                      ? null
                      : () async {
                          final label = labelCtrl.text.trim();
                          final code = codeCtrl.text.trim();
                          final minRupees =
                              int.tryParse(minPoolCtrl.text.trim()) ??
                                  (slot.minPoolPaise / 100).round();
                          if (label.isEmpty || code.isEmpty) {
                            setModal(
                                () => error = 'Enter both label and short code.');
                            return;
                          }
                          if (!cutoffAt.isBefore(dropAt)) {
                            setModal(() => error =
                                'Cutoff time must be earlier than drop time.');
                            return;
                          }
                          if (minRupees < 0) {
                            setModal(() =>
                                error = 'Minimum target cannot be negative.');
                            return;
                          }
                          setModal(() {
                            saving = true;
                            error = null;
                          });
                          try {
                            await ref
                                .read(sabkeProvider.notifier)
                                .adminUpdateSlotTiming(
                                  slotId: slot.id,
                                  code: code,
                                  label: label,
                                  dropAt: dropAt.toUtc(),
                                  cutoffAt: cutoffAt.toUtc(),
                                  minPoolPaise: minRupees * 100,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Updated $code · locks ${formatIstTime(cutoffAt)}'),
                                ),
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setModal(() {
                                saving = false;
                                error = friendlyErrorMessage(e, fallback: 'Could not save timing. Please try again.');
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
        labelCtrl.dispose();
        codeCtrl.dispose();
        minPoolCtrl.dispose();
      }),
    );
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
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim());
              if (v == null || v < 0 || v > 50000) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter a valid target between ₹0 and ₹50,000.')),
                );
                return;
              }
              ref
                  .read(sabkeProvider.notifier)
                  .adminUpdateSlotMinPool(slot.id, v * 100);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(
      () => Future<void>.delayed(
        const Duration(milliseconds: 350),
        ctrl.dispose,
      ),
    );
  }

  void _openProductSheet({Product? existing}) {
    final c = context.colors;
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final varCtrl = TextEditingController(text: existing?.variantLabel ?? '');
    final brandCtrl = TextEditingController(text: existing?.brand ?? '');
    final mrpCtrl = TextEditingController(
      text: existing != null ? formatExactAmount(existing.mrpPaise) : '',
    );
    final imgCtrl = TextEditingController(text: existing?.imagePath ?? '');
    var catSlug = existing?.categorySlug ?? kCategories.first.slug;
    var inStock = existing?.inStock ?? true;
    String? error;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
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
                Text(
                  isEdit ? 'Edit Product' : 'Add New SKU',
                  style: ctx.text.headlineSmall,
                ),
                if (isEdit) ...[
                  const SizedBox(height: 2),
                  Text(
                    existing.skuCode,
                    style: SabkeTheme.code(ctx,
                        fontSize: 11.5, color: c.inkSecondary),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product name'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: varCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Pack / flavor (e.g. 48g)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: mrpCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(labelText: 'MRP (₹)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: brandCtrl,
                  decoration: const InputDecoration(labelText: 'Brand'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: imgCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Image URL or file name (optional)',
                    hintText: 'https://... or SKU.jpg',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: kCategories.any((k) => k.slug == catSlug)
                      ? catSlug
                      : kCategories.first.slug,
                  items: [
                    for (final cat in kCategories)
                      DropdownMenuItem(value: cat.slug, child: Text(cat.name)),
                  ],
                  onChanged: (v) => setModal(() => catSlug = v ?? catSlug),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text('In Stock', style: ctx.text.titleSmall),
                    const Spacer(),
                    Switch(
                      value: inStock,
                      activeThumbColor: c.brand,
                      onChanged: (v) => setModal(() => inStock = v),
                    ),
                  ],
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SabkeButton(
                  label: isEdit ? 'Save Changes' : 'Save SKU',
                  onPressed: () async {
                    final mrp = double.tryParse(mrpCtrl.text.trim()) ?? 0;
                    if (nameCtrl.text.trim().isEmpty || !mrp.isFinite || mrp <= 0 || mrp > 50000) {
                      setModal(
                          () => error = 'Enter a product name and valid MRP.');
                      return;
                    }
                    final id =
                        existing?.id ?? 'p-${DateTime.now().millisecondsSinceEpoch}';
                    final saved = Product(
                      id: id,
                      skuCode:
                          existing?.skuCode ?? 'SKU-${id.substring(id.length - 5)}',
                      categorySlug: catSlug,
                      name: nameCtrl.text.trim(),
                      variantLabel: varCtrl.text.trim().isEmpty
                          ? 'Standard'
                          : varCtrl.text.trim(),
                      brand: brandCtrl.text.trim(),
                      mrpPaise: (mrp * 100).round(),
                      imagePath: imgCtrl.text.trim().isEmpty
                          ? null
                          : imgCtrl.text.trim(),
                      inStock: inStock,
                      sortOrder: existing?.sortOrder ?? 0,
                    );
                    Navigator.pop(ctx);
                    try {
                      await ref
                          .read(sabkeProvider.notifier)
                          .adminUpsertProduct(saved);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isEdit
                                  ? 'Updated "${saved.name}" (${formatRupees(saved.mrpPaise)}).'
                                  : 'Saved "${saved.name}" to catalog.',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not save product. Please try again.'))),
                        );
                      }
                    }
                  },
                ),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SabkeButton(
                    label: 'Remove Product',
                    icon: Icons.delete_outline_rounded,
                    variant: SabkeButtonVariant.danger,
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (dctx) => AlertDialog(
                          title: Text('Remove ${existing.name}?'),
                          content: const Text(
                            'It will be hidden from students immediately (past orders stay intact).',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dctx, false),
                              child: const Text('Keep'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dctx, true),
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      if (ctx.mounted) Navigator.pop(ctx);
                      try {
                        await ref
                            .read(sabkeProvider.notifier)
                            .adminDeleteProduct(existing.id);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('Removed "${existing.name}" from catalog.'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not remove product. Please try again.'))),
                          );
                        }
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(
      () => Future<void>.delayed(const Duration(milliseconds: 350), () {
        nameCtrl.dispose();
        varCtrl.dispose();
        brandCtrl.dispose();
        mrpCtrl.dispose();
        imgCtrl.dispose();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final ctrl = ref.read(sabkeProvider.notifier);
    final activeSlot = state.activeSlot;
    final slot = state.slots.firstWhere(
      (s) => s.id == _selectedSlotId,
      orElse: () => activeSlot,
    );
    final nextSlot = state.slots.firstWhere(
      (s) => s.id != slot.id,
      orElse: () => slot,
    );
    final q = _searchCtrl.text.trim().toLowerCase();
    final catalog = state.products
        .where((p) =>
            q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            p.brand.toLowerCase().contains(q))
        .toList();

    final pendingRefunds = state.orders
        .where((o) =>
            o.status == OrderStatus.cancelledRefundPending ||
            o.items.any((i) => i.status == ItemFulfillmentStatus.oosRefundPending))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        if (pendingRefunds.isNotEmpty) ...[
          Row(
            children: [
              Text('REFUNDS DUE (${pendingRefunds.length})',
                  style: context.text.labelSmall?.copyWith(color: c.danger)),
              const Spacer(),
              Text(
                'Tap to copy UPI & settle',
                style: TextStyle(fontSize: 11, color: c.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final o in pendingRefunds) ...[
            SabkeCard(
              padding: const EdgeInsets.all(14),
              borderColor: c.danger.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${o.studentName} · ${o.roomTag}',
                          style: context.text.titleSmall,
                        ),
                      ),
                      Text(
                        formatRupees(
                          o.status == OrderStatus.cancelledRefundPending
                              ? o.totalPayablePaise
                              : o.items
                                  .where((i) =>
                                      i.status ==
                                      ItemFulfillmentStatus.oosRefundPending)
                                  .fold<int>(0, (s, i) => s + i.lineTotalPaise),
                        ),
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: c.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${o.orderCode} · ${o.slotLabel}',
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SabkeButton(
                        label: 'Call ${o.studentPhone}',
                        icon: Icons.call_outlined,
                        variant: SabkeButtonVariant.secondary,
                        height: 36,
                        expand: false,
                        onPressed: () =>
                            launchUrl(Uri.parse('tel:${o.studentPhone}')),
                      ),
                      SabkeButton(
                        label: 'Mark Refunded',
                        icon: Icons.check_rounded,
                        variant: SabkeButtonVariant.primary,
                        height: 36,
                        expand: false,
                        onPressed: () async {
                          await ctrl.adminMarkRefunded(o.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Marked ${o.orderCode} as refunded.'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
        ],
        Text('SLOT & CHECKOUT CONTROLS', style: context.text.labelSmall),
        const SizedBox(height: 8),
        SabkeCard(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Choose any slot to inspect or edit timings
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.slots.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 7),
                  itemBuilder: (_, i) {
                    final s = state.slots[i];
                    final selected = s.id == slot.id;
                    return PressScale(
                      onTap: () => setState(() => _selectedSlotId = s.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? c.ink : c.surfaceSunken,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          formatIstTime(s.dropAt),
                          style: SabkeTheme.mono(
                            context,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? c.surface : c.ink,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatIstTime(slot.dropAt)} Drop',
                          style: context.text.titleMedium,
                        ),
                        Text(
                          'Locks ${formatIstTime(slot.cutoffAt)} · Min ${formatRupees(slot.minPoolPaise)} · ${slot.status.name.toUpperCase()}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _editSlotTiming(slot),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Timing'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SabkeButton(
                    label: 'Extra Slot',
                    icon: Icons.add_rounded,
                    variant: SabkeButtonVariant.secondary,
                    height: 40,
                    expand: false,
                    onPressed: () => _showAddExtraSlotDialog(context, ref),
                  ),
                  SabkeButton(
                    label: 'Edit Target',
                    variant: SabkeButtonVariant.secondary,
                    height: 40,
                    expand: false,
                    onPressed: () => _editMinPool(slot),
                  ),
                  SabkeButton(
                    label: slot.status == SlotStatus.open
                        ? 'Lock Slot'
                        : 'Reopen Slot',
                    variant: SabkeButtonVariant.secondary,
                    height: 40,
                    expand: false,
                    onPressed: () => ctrl.adminSetSlotStatus(
                      slot.id,
                      slot.status == SlotStatus.open
                          ? SlotStatus.locked
                          : SlotStatus.open,
                    ),
                  ),
                  SabkeButton(
                    label: 'Rollover → ${nextSlot.code}',
                    variant: SabkeButtonVariant.ink,
                    height: 40,
                    expand: false,
                    onPressed: () {
                      try {
                        final msg =
                            ctrl.adminRolloverSlot(slot.id, nextSlot.id);
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  friendlyErrorMessage(e, fallback: 'Could not roll over slot.'))),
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
                        SnackBar(
                            content: Text('Flagged $n order(s) for refund.')),
                      );
                    },
                  ),
                  SabkeButton(
                    label: 'Delete Slot',
                    icon: Icons.delete_outline_rounded,
                    variant: SabkeButtonVariant.danger,
                    height: 40,
                    expand: false,
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Delete ${slot.label}?'),
                          content: const Text(
                            'This deletes this empty slot, removes its future auto-generated copies, and disables its recurring template so it will not come back automatically.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Keep'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      try {
                        await ctrl.adminDeleteSlot(slot.id);
                        if (context.mounted) {
                          setState(() => _selectedSlotId = null);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Deleted ${slot.label}.')),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                friendlyErrorMessage(e, fallback: 'Could not delete slot.'),
                              ),
                            ),
                          );
                        }
                      }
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
                        Text('1–9p Unique Offset Discount',
                            style: context.text.titleSmall),
                        Text('Prevents identical-amount collisions',
                            style: context.text.bodySmall),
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
              const Divider(height: 18),
              Row(
                children: [
                  Text('MERCHANT UPI', style: context.text.labelSmall),
                  const Spacer(),
                  StatusPill(
                    label: 'Protected in Supabase Secrets',
                    bg: c.brandSoft,
                    fg: c.brand,
                  ),
                ],
              ),
              const Divider(height: 18),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('SEASONAL HEADER THEME', style: context.text.labelSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Changes the live animated Home header atmosphere.',
                    style: TextStyle(fontSize: 11.5, color: c.inkSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final theme in SeasonTheme.values)
                        ChoiceChip(
                          avatar: Icon(
                            theme.icon,
                            size: 15,
                            color: state.seasonTheme == theme
                                ? c.brand
                                : c.inkSecondary,
                          ),
                          label: Text(
                            theme.label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: state.seasonTheme == theme
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: state.seasonTheme == theme
                                  ? c.brand
                                  : c.ink,
                            ),
                          ),
                          selected: state.seasonTheme == theme,
                          selectedColor: c.brandSoft,
                          onSelected: (_) async {
                            try {
                              await ctrl.setSeasonTheme(theme);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Theme set to ${theme.label} for everyone!',
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    friendlyErrorMessage(
                                      e,
                                      fallback:
                                          'Could not update global theme. Run the latest SQL migration first.',
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ADMIN WHATSAPP', style: context.text.labelSmall),
                        const SizedBox(height: 2),
                        Text(
                          (state.settings.adminWhatsappPhone ?? '').isEmpty
                              ? 'Not set — tap Edit to enable 1-tap verify'
                              : '+91 ${state.settings.adminWhatsappPhone}',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final phoneCtrl = TextEditingController(
                        text: state.settings.adminWhatsappPhone ?? '',
                      );
                      showDialog<void>(
                        context: context,
                        builder: (dCtx) => AlertDialog(
                          title: const Text('Admin WhatsApp Number'),
                          content: TextField(
                            controller: phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: '10-digit WhatsApp number',
                              hintText: 'Used for 1-tap student verification',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () {
                                final digits = phoneCtrl.text
                                    .replaceAll(RegExp(r'\D'), '');
                                ctrl.adminUpdateSettings(
                                  state.settings.copyWith(
                                    adminWhatsappPhone: digits,
                                  ),
                                );
                                Navigator.pop(dCtx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Admin WhatsApp updated!'),
                                  ),
                                );
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      ).whenComplete(
                        () => Future<void>.delayed(
                          const Duration(milliseconds: 350),
                          phoneCtrl.dispose,
                        ),
                      );
                    },
                    child: const Text('Edit'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
        Row(
          children: [
            Text('INVENTORY (${catalog.length} SKUS)',
                style: context.text.labelSmall),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add SKU'),
              onPressed: () => _openProductSheet(),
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
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openProductSheet(existing: catalog[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        ProductArtwork(
                            product: catalog[i], size: 40, radius: 10),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${catalog[i].name} (${catalog[i].variantLabel})',
                                style: context.text.titleSmall,
                              ),
                              Text(
                                '${formatRupees(catalog[i].mrpPaise)} · ${catalog[i].skuCode}',
                                style: SabkeTheme.code(context,
                                    fontSize: 11, color: c.inkSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit price / details / remove',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.edit_outlined,
                              size: 18, color: c.inkSecondary),
                          onPressed: () =>
                              _openProductSheet(existing: catalog[i]),
                        ),
                        Switch(
                          value: catalog[i].inStock,
                          activeThumbColor: c.brand,
                          onChanged: (_) =>
                              ctrl.adminToggleProductStock(catalog[i].id),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < catalog.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('FUNNEL METRICS (THIS DEVICE)', style: context.text.labelSmall),
        const SizedBox(height: 8),
        SabkeCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final entry in AnalyticsService.instance.counts.entries)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.canvas,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    '${entry.key}: ${entry.value}',
                    style: SabkeTheme.mono(context,
                        fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              if (AnalyticsService.instance.counts.isEmpty)
                Text('No events recorded yet.', style: context.text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

void _showAddExtraSlotDialog(BuildContext context, WidgetRef ref) {
  final labelCtrl = TextEditingController(text: '2:00 AM Exam Drop');
  final codeCtrl = TextEditingController(text: '2AM');
  final minCtrl = TextEditingController(text: '199');
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add Extra Drop Slot'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: labelCtrl,
            decoration: const InputDecoration(labelText: 'Slot label'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Code'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Min (₹)'),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            final now = DateTime.now();
            final drop = now.add(const Duration(hours: 2));
            final cutoff = drop.subtract(const Duration(minutes: 10));
            final minRupees = int.tryParse(minCtrl.text.trim()) ?? 199;
            final label = labelCtrl.text.trim().isEmpty
                ? 'Extra Drop'
                : labelCtrl.text.trim();
            final code = codeCtrl.text.trim().isEmpty
                ? 'EXTRA'
                : codeCtrl.text.trim();
            Navigator.pop(ctx);
            try {
              await ref.read(sabkeProvider.notifier).adminAddExtraSlot(
                    code: code,
                    label: label,
                    dropAt: drop,
                    cutoffAt: cutoff,
                    minPoolPaise: minRupees * 100,
                  );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Added extra slot: $label')),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Could not add slot. Please try again.'))),
                );
              }
            }
          },
          child: const Text('Create Slot'),
        ),
      ],
    ),
  ).whenComplete(
    () => Future<void>.delayed(const Duration(milliseconds: 350), () {
      labelCtrl.dispose();
      codeCtrl.dispose();
      minCtrl.dispose();
    }),
  );
}
