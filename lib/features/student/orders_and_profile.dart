import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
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
    final myOrders = state.orders
        .where((o) =>
            o.userId == state.profile?.id || state.profile?.isAdmin == true)
        .toList();
    final filtered =
        myOrders.where((o) => _tab == 0 ? o.isActive : !o.isActive).toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Text('Orders', style: context.text.headlineSmall),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SlidingSegment<int>(
              options: const [0, 1],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v),
              labelBuilder: (v) => v == 0 ? 'Active' : 'Past',
              trackColor: c.surfaceSunken,
              thumbColor: c.surface,
              activeTextColor: c.ink,
              inactiveTextColor: c.inkSecondary,
              borderColor: c.border,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      _tab == 0 ? 'No active orders right now.' : 'No past orders yet.',
                      style: context.text.bodySmall,
                    ),
                  )
                : RefreshIndicator(
                    color: c.brand,
                    onRefresh: () =>
                        ref.read(sabkeProvider.notifier).refreshLiveData(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => StaggerReveal(
                        index: i,
                        child: _OrderTrackerCard(
                          order: filtered[i],
                          onReorder: () {
                            final added = ref
                                .read(sabkeProvider.notifier)
                                .reorderFrom(filtered[i]);
                            if (added > 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Added $added item(s) to cart!'),
                                ),
                              );
                              context.push('/checkout');
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Items from this order are currently out of stock.'),
                                ),
                              );
                            }
                          },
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

class _OrderTrackerCard extends StatelessWidget {
  const _OrderTrackerCard({required this.order, this.onReorder});
  final OrderRecord order;
  final VoidCallback? onReorder;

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
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, dot) = orderStatusColors(context, order.status);
    final idx = _stepIndex(order.status);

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
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Text(
                    '${item.quantity}×',
                    style: SabkeTheme.mono(context, fontSize: 12, color: c.inkSecondary),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${item.name} (${item.variantLabel})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (item.status == ItemFulfillmentStatus.oosRefundPending ||
                      item.status == ItemFulfillmentStatus.oosRefunded)
                    Text(
                      'OOS Refund',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.danger),
                    )
                  else
                    Text(
                      formatRupees(item.lineTotalPaise),
                      style: SabkeTheme.mono(context, fontSize: 12, color: c.inkSecondary),
                    ),
                ],
              ),
            ),
          if (onReorder != null && order.items.any((i) => !i.isCustom)) ...[
            const SizedBox(height: 10),
            SabkeButton(
              label: 'Order Again',
              icon: Icons.replay_rounded,
              variant: SabkeButtonVariant.secondary,
              height: 40,
              onPressed: onReorder,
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
    final scheduleCard = SabkeCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (var i = 0; i < state.slots.length; i++) ...[
            _schedRow(
              context,
              state.slots[i].label,
              'Freezes ${formatIstTime(state.slots[i].cutoffAt)}',
            ),
            if (i < state.slots.length - 1) const Divider(height: 16),
          ],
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
                  child: _tile(
                    context,
                    Icons.dark_mode_outlined,
                    'Night Mode (12 AM Drop)',
                    trailing: Switch(
                      value: state.themeMode == ThemeMode.dark,
                      activeThumbColor: c.brand,
                      onChanged: (_) =>
                          ref.read(sabkeProvider.notifier).toggleThemeMode(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('DAILY DROP SCHEDULE (IST)',
                    style: context.text.labelSmall),
                const SizedBox(height: 8),
                scheduleCard,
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
                  StatusPill(
                    label: profile.isAdmin ? 'Admin' : 'Student',
                    bg: profile.isAdmin ? c.ink : c.surfaceSunken,
                    fg: profile.isAdmin ? c.surface : c.inkSecondary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Blinkit/Zepto-style estimated savings badge
          Builder(builder: (context) {
            final myOrderCount = state.orders
                .where((o) =>
                    o.userId == profile.id && o.status != OrderStatus.rejected)
                .length;
            if (myOrderCount == 0) return const SizedBox.shrink();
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
                            'You’ve saved ~${formatRupees(myOrderCount * 4000)}',
                            style: context.text.titleSmall
                                ?.copyWith(color: c.brand),
                          ),
                          Text(
                            'Est. delivery & handling fees avoided across $myOrderCount drop${myOrderCount == 1 ? '' : 's'}',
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
                    'Night Mode (12 AM Drop)',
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
                    Icons.lock_outline_rounded,
                    'UPI Payments',
                    subtitle: 'Shown securely only at checkout',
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
                      await ref.read(sabkeProvider.notifier).signOut();
                      if (context.mounted) context.go('/login');
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),
          Text(
            'DAILY DROP SCHEDULE (IST)',
            style: context.text.labelSmall,
          ),
          const SizedBox(height: 8),
          scheduleCard,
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

  Widget _schedRow(BuildContext context, String slot, String freeze) {
    final c = context.colors;
    return Row(
      children: [
        Text(slot, style: context.text.titleSmall),
        const Spacer(),
        Text(freeze, style: SabkeTheme.mono(context, fontSize: 12.5, color: c.inkSecondary)),
      ],
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  String _friendlyAuthError(Object e) {
    final raw = e.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('unable to validate email') || lower.contains('invalid email')) {
      return 'Enter a valid email address (e.g. you@gmail.com). You’ll add your phone number on the next step.';
    }
    if (lower.contains('invalid login credentials')) {
      return 'Wrong email or password. Try again or switch to Create Account.';
    }
    if (lower.contains('user already registered')) {
      return 'An account with this email already exists. Switch to Sign In.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Confirm your email from your inbox first, then sign in.';
    }
    if (lower.contains('password')) {
      return 'Password must be at least 6 characters.';
    }
    return 'Could not sign in right now. Check your details and try again.';
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pw = _pwCtrl.text;
    if (!AppConfig.isDemoMode) {
      if (!email.contains('@') || !email.contains('.')) {
        setState(() {
          _error = 'Enter a valid email address (e.g. you@gmail.com). You’ll add your phone number on the next step.';
        });
        return;
      }
      if (pw.length < 6) {
        setState(() => _error = 'Password must be at least 6 characters.');
        return;
      }
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(sabkeProvider.notifier).signInLive(
            email: email,
            password: pw,
            isSignUp: _isSignUp,
          );
      if (!mounted) return;
      final st = ref.read(sabkeProvider);
      if (!AppConfig.isDemoMode && _isSignUp && st.profile == null) {
        setState(() {
          _isSignUp = false;
          _error = 'Account created! Check your email to verify, then sign in.';
        });
        return;
      }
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
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyAuthError(e));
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
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: StaggerReveal(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: c.brand,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: c.brand.withValues(alpha: 0.28),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            'S',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        AppConfig.appName,
                        style: context.text.displaySmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pool hostel quick-commerce orders together and pay exact printed MRP.',
                        style: context.text.bodyMedium?.copyWith(color: c.inkSecondary),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          StatusPill(label: 'Exact MRP', bg: c.brandSoft, fg: c.brand),
                          StatusPill(label: '₹0 Delivery', bg: c.brandSoft, fg: c.brand),
                          StatusPill(label: '3 PM · 8 PM · 12 AM', bg: c.surface, fg: c.inkSecondary),
                        ],
                      ),
                      const SizedBox(height: 22),
                    SlidingSegment<bool>(
                      options: const [false, true],
                      value: _isSignUp,
                      onChanged: (v) => setState(() {
                        _isSignUp = v;
                        _error = null;
                      }),
                      labelBuilder: (v) => v ? 'Create Account' : 'Sign In',
                      trackColor: c.surfaceSunken,
                      thumbColor: c.surface,
                      activeTextColor: c.ink,
                      inactiveTextColor: c.inkSecondary,
                      borderColor: c.border,
                    ),
                    const SizedBox(height: 14),
                    SabkeCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('EMAIL ADDRESS', style: context.text.labelSmall),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                            decoration: const InputDecoration(
                              hintText: 'you@gmail.com',
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text('PASSWORD', style: context.text.labelSmall),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _pwCtrl,
                            obscureText: true,
                            onSubmitted: (_) => _submit(),
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                            decoration: const InputDecoration(
                              hintText: 'Minimum 6 characters',
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _error!.startsWith('Account created')
                                    ? c.brandSoft
                                    : c.dangerSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _error!.startsWith('Account created')
                                      ? c.brand
                                      : c.danger,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          SabkeButton(
                            label: AppConfig.isDemoMode
                                ? 'Enter Demo Workspace'
                                : (_isSignUp ? 'Create Account' : 'Sign In'),
                            loading: _loading,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
  String? _error;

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
    return e.toString().replaceFirst('Bad state: ', '').replaceFirst('PostgrestException(message: ', '');
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final hostel = _hostelCtrl.text.trim();
    final floor = int.tryParse(_floorCtrl.text.trim());
    final room = _roomCtrl.text.trim();
    final upi = _upiCtrl.text.trim();

    if (name.length < 2) {
      setState(() => _error = 'Enter your full name.');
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
      final nextRoute =
          ref.read(sabkeProvider.notifier).consumePendingReturnRoute();
      if (nextRoute != null) {
        context.go(nextRoute);
      } else {
        final st = ref.read(sabkeProvider);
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
                    decoration: const InputDecoration(hintText: 'Somya Moonat'),
                  ),
                  const SizedBox(height: 12),
                  Text('10-DIGIT PHONE *', style: context.text.labelSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: const InputDecoration(
                      counterText: '',
                      hintText: '9294761215',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('HOSTEL NAME *', style: context.text.labelSmall),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _hostelCtrl,
                    decoration: const InputDecoration(hintText: 'e.g. Aryabhatta Hostel'),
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
                              decoration: const InputDecoration(hintText: '3'),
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
                              decoration: const InputDecoration(hintText: '305'),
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
                    decoration: const InputDecoration(hintText: 'e.g. name@okaxis (leave blank if unsure)'),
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
