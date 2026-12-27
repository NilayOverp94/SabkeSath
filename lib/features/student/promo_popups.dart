import 'dart:async';
import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/promo_config.dart';
import '../../core/motion/app_motion.dart';
import '../../core/router/app_router.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import 'lucky_winter_screen.dart';

/// Session flag so the 2 launch popups show once per app open,
/// never nagging again when switching tabs or revisiting Home.
bool _launchPromosShown = false;

/// Resets the launch popup flag (used in tests).
@visibleForTesting
void resetLaunchPromosForTest() => _launchPromosShown = false;

/// Displays the 2 sequential launch pop-up ads on app open:
/// 1) Lucky Winter Draw (Win ₹1,000)
/// 2) FREE Coke on orders ₹200+
Future<void> showLaunchPromoPopupsIfNeeded(
  BuildContext context, {
  bool force = false,
}) async {
  if (_launchPromosShown && !force) return;
  if (!context.mounted) return;
  _launchPromosShown = true;

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Promotions',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 300),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: AppMotion.easeOutExpo,
      );
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogCtx, _, _) => const _PromoPopupSequenceDialog(),
  );
}

class _PromoPopupSequenceDialog extends ConsumerStatefulWidget {
  const _PromoPopupSequenceDialog();

  @override
  ConsumerState<_PromoPopupSequenceDialog> createState() =>
      _PromoPopupSequenceDialogState();
}

class _PromoPopupSequenceDialogState
    extends ConsumerState<_PromoPopupSequenceDialog>
    with SingleTickerProviderStateMixin {
  int _step = 0; // 0 = Lucky Winter, 1 = Free Coke
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _nextOrClose() {
    HapticFeedback.selectionClick();
    if (_step == 0) {
      setState(() => _step = 1);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sabkeProvider);
    final lucky = effectiveLuckyWinter(state);
    final cokeUrl = PromoConfig.resolveCokeImageUrl(state.products);
    final drawDay = formatDrawDateIst(lucky.drawAt);

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  // Step dots (1 / 2) + Close/Next button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 2; i++) ...[
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                width: _step == i ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _step == i
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              if (i == 0) const SizedBox(width: 5),
                            ],
                            const SizedBox(width: 7),
                            Text(
                              '${_step + 1}/2',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: _nextOrClose,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 19,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Smooth swap between Ad 1 and Ad 2
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 340),
                    switchInCurve: AppMotion.easeOutExpo,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.14, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: _step == 0
                        ? _LuckyWinterPopupCard(
                            key: const ValueKey('ad-lucky'),
                            anim: _anim,
                            totalRegistered: lucky.totalRegistered,
                            nextTicket: lucky.nextTicketPreview,
                            isRegistered: lucky.isRegistered,
                            userTicket: lucky.userTicketNumber,
                            drawDay: drawDay,
                            onExplore: () {
                              HapticFeedback.mediumImpact();
                              final router = GoRouter.of(context);
                              Navigator.of(context).pop();
                              router.push('/lucky-winter');
                            },
                            onNext: _nextOrClose,
                          )
                        : _FreeCokePopupCard(
                            key: const ValueKey('ad-coke'),
                            anim: _anim,
                            cokeUrl: cokeUrl,
                            onShop: () {
                              HapticFeedback.mediumImpact();
                              final router = GoRouter.of(context);
                              Navigator.of(context).pop();
                              router.go('/catalog');
                            },
                            onClose: _nextOrClose,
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

class _LuckyWinterPopupCard extends StatelessWidget {
  const _LuckyWinterPopupCard({
    super.key,
    required this.anim,
    required this.totalRegistered,
    required this.nextTicket,
    required this.isRegistered,
    required this.userTicket,
    required this.drawDay,
    required this.onExplore,
    required this.onNext,
  });

  final Animation<double> anim;
  final int totalRegistered;
  final int nextTicket;
  final bool isRegistered;
  final int? userTicket;
  final String drawDay;
  final VoidCallback onExplore;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final stubNum = (isRegistered ? (userTicket ?? 1) : nextTicket)
        .toString()
        .padLeft(3, '0');

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0E1116),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: anim,
                builder: (_, _) => CustomPaint(
                  painter: _PopupSnowPainter(progress: anim.value),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'LUCKY WINTER  ·  ${drawDay.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: Colors.white.withValues(alpha: 0.56),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Floating real die-cut ivory raffle stub (mirrors the Coke can!)
                  AnimatedBuilder(
                    animation: anim,
                    builder: (_, child) => Transform.translate(
                      offset:
                          Offset(0, math.sin(anim.value * math.pi * 2) * 4.5),
                      child: Transform.rotate(
                        angle: -0.06 +
                            math.sin(anim.value * math.pi * 2) * 0.02,
                        child: child,
                      ),
                    ),
                    child: MiniRaffleStub(
                      number: stubNum,
                      entered: isRegistered,
                      width: 104,
                      height: 124,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Win ₹1,000',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.9,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isRegistered
                        ? 'You hold ticket #$stubNum for Sunday’s live draw.'
                        : 'Your first ₹30+ order gets a ticket for Sunday’s draw.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.76),
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRegistered
                        ? '$totalRegistered entered  ·  Ticket #$stubNum'
                        : '$totalRegistered entered  ·  Next is #$stubNum',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.56),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: onExplore,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0E1116),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'See Raffle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onNext,
                    child: Text(
                      'Next Offer →',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FreeCokePopupCard extends StatelessWidget {
  const _FreeCokePopupCard({
    super.key,
    required this.anim,
    required this.cokeUrl,
    required this.onShop,
    required this.onClose,
  });

  final Animation<double> anim;
  final String? cokeUrl;
  final VoidCallback onShop;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF7F1D1D),
              Color(0xFFDC2626),
              Color(0xFF450A0A),
            ],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Stack(
          children: [
            // Soft fizzy rising bubbles
            Positioned.fill(
              child: AnimatedBuilder(
                animation: anim,
                builder: (_, _) => CustomPaint(
                  painter: _CokeBubblesPainter(progress: anim.value),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.local_offer_rounded,
                            size: 12, color: Colors.white),
                        SizedBox(width: 5),
                        Text(
                          'LIMITED OFFER',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Floating real Coca-Cola studio product shot
                  AnimatedBuilder(
                    animation: anim,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(
                          0, math.sin(anim.value * math.pi * 2) * 5.0),
                      child: child,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topRight,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: cokeUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: cokeUrl!,
                                  fit: BoxFit.contain,
                                  errorWidget: (_, _, _) => const Icon(
                                    Icons.local_drink_rounded,
                                    size: 52,
                                    color: Color(0xFFDC2626),
                                  ),
                                )
                              : const Icon(
                                  Icons.local_drink_rounded,
                                  size: 52,
                                  color: Color(0xFFDC2626),
                                ),
                        ),
                        Positioned(
                          right: -6,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFDE047),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFF7F1D1D),
                                width: 1.5,
                              ),
                            ),
                            child: const Text(
                              'FREE!',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF7F1D1D),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'FREE Coke on\nOrders ₹200+',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.6,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hit ₹200 in your cart and we’ll include a chilled Coca-Cola FREE with your hostel drop!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.88),
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: onShop,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF991B1B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Start Shopping',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onClose,
                    child: Text(
                      'Maybe later',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// CART BANNER — Animated Free Coke Progress / Unlock Card
// ============================================================================

class FreeCokeCartBanner extends ConsumerWidget {
  const FreeCokeCartBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final subtotal = state.cartSubtotalPaise;
    const target = PromoConfig.freeCokeMinPaise;
    final remaining = (target - subtotal).clamp(0, target);
    final unlocked = subtotal >= target;
    final progress = (subtotal / target).clamp(0.0, 1.0);
    final cokeUrl = PromoConfig.resolveCokeImageUrl(state.products);
    final barColor = unlocked ? c.brand : const Color(0xFFDC2626);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: unlocked ? c.brand.withValues(alpha: 0.35) : c.border,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Clean floating Coke can photo (no heavy colored border box)
          SizedBox(
            width: 38,
            height: 44,
            child: cokeUrl != null
                ? CachedNetworkImage(
                    imageUrl: cokeUrl,
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => Icon(
                      Icons.local_drink_rounded,
                      color: barColor,
                      size: 26,
                    ),
                  )
                : Icon(
                    Icons.local_drink_rounded,
                    color: barColor,
                    size: 26,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unlocked
                      ? 'Free Coke added to your drop'
                      : 'Add ${formatRupees(remaining)} more for a free Coke',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: unlocked ? c.brand : c.ink,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 380),
                    curve: AppMotion.easeOutExpo,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 3.5,
                      backgroundColor: c.surfaceSunken,
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (unlocked)
            Icon(Icons.check_circle_rounded, color: c.brand, size: 20)
          else
            GestureDetector(
              onTap: () => context.go('/catalog'),
              child: Text(
                'Add',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PopupSnowPainter extends CustomPainter {
  _PopupSnowPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(77);
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 22; i++) {
      final bx = rng.nextDouble();
      final by = rng.nextDouble();
      final sp = 0.5 + rng.nextDouble() * 0.9;
      final r = 1.4 + rng.nextDouble() * 2.5;
      final y = ((by + progress * sp) % 1.0) * size.height;
      final x = bx * size.width + math.sin(progress * math.pi * 2 + i) * 7;
      paint.color = Colors.white.withValues(alpha: 0.25 + (i % 4) * 0.12);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_PopupSnowPainter old) => old.progress != progress;
}

class _CokeBubblesPainter extends CustomPainter {
  _CokeBubblesPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(99);
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2;
    for (var i = 0; i < 18; i++) {
      final bx = rng.nextDouble();
      final by = rng.nextDouble();
      final sp = 0.6 + rng.nextDouble() * 0.8;
      final r = 3.0 + rng.nextDouble() * 6.0;
      final y = ((by - progress * sp) % 1.0 + 1.0) % 1.0 * size.height;
      final x = bx * size.width + math.sin(progress * math.pi * 2 + i) * 5;
      paint.color = Colors.white.withValues(alpha: 0.14 + (i % 3) * 0.06);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_CokeBubblesPainter old) => old.progress != progress;
}

// ============================================================================
// FREE COKE UNLOCKED POPUP — Clean, real-app celebration (zero AI clutter)
// ============================================================================

/// Watches cart subtotal globally and shows the Free Coca-Cola unlock popup
/// whenever a user's cart action crosses from < ₹200 to >= ₹200.
class FreeCokeUnlockWatcher extends ConsumerStatefulWidget {
  const FreeCokeUnlockWatcher({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<FreeCokeUnlockWatcher> createState() =>
      _FreeCokeUnlockWatcherState();
}

class _FreeCokeUnlockWatcherState extends ConsumerState<FreeCokeUnlockWatcher> {
  Timer? _delayTimer;
  bool _dialogOpen = false;

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SabkeState>(sabkeProvider, (prev, next) {
      if (prev == null || prev.isInitializing || next.isInitializing) return;
      if (next.profile?.isAdmin == true && next.isAdminViewMode) return;
      final cartChanged =
          prev.cart != next.cart || prev.customItems != next.customItems;
      if (!cartChanged) return;

      final crossedUp = prev.cartSubtotalPaise < PromoConfig.freeCokeMinPaise &&
          next.cartSubtotalPaise >= PromoConfig.freeCokeMinPaise;
      if (!crossedUp || _dialogOpen) return;

      _delayTimer?.cancel();
      _delayTimer = Timer(const Duration(milliseconds: 220), () {
        if (!mounted || _dialogOpen) return;
        final navCtx = rootNavigatorKey.currentContext;
        if (navCtx == null || !navCtx.mounted) return;
        final latest = ref.read(sabkeProvider);
        if (latest.cartSubtotalPaise < PromoConfig.freeCokeMinPaise) return;

        _dialogOpen = true;
        final cokeUrl = PromoConfig.resolveCokeImageUrl(latest.products);
        showFreeCokeUnlockedPopup(navCtx, cokeUrl: cokeUrl).whenComplete(() {
          _dialogOpen = false;
        });
      });
    });

    return widget.child;
  }
}

/// Crisp, native-feeling reward popup shown when a cart hits ₹200+.
/// Pure surface, real Coca-Cola studio photo, zero neon/emoji/AI clutter.
Future<void> showFreeCokeUnlockedPopup(
  BuildContext context, {
  String? cokeUrl,
}) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Free Coca-Cola unlocked',
    barrierColor: Colors.black.withValues(alpha: 0.50),
    transitionDuration: const Duration(milliseconds: 280),
    transitionBuilder: (_, anim, _, child) {
      final scale = Tween<double>(begin: 0.92, end: 1.0).animate(
        CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
      );
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: scale, child: child),
      );
    },
    pageBuilder: (_, _, _) => _FreeCokeUnlockedDialog(cokeUrl: cokeUrl),
  );
}

class _FreeCokeUnlockedDialog extends StatefulWidget {
  const _FreeCokeUnlockedDialog({this.cokeUrl});
  final String? cokeUrl;

  @override
  State<_FreeCokeUnlockedDialog> createState() =>
      _FreeCokeUnlockedDialogState();
}

class _FreeCokeUnlockedDialogState extends State<_FreeCokeUnlockedDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = c.isDark ? const Color(0xFF181B20) : Colors.white;
    final circleBg =
        c.isDark ? const Color(0xFF2B1719) : const Color(0xFFFEECEE);
    const cokeRed = Color(0xFFDC2626);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 332),
            child: Material(
              color: bg,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Real Coca-Cola can with subtle minimal radial burst
                    SizedBox(
                      width: 148,
                      height: 124,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _pop,
                            builder: (_, _) => CustomPaint(
                              size: const Size(148, 124),
                              painter: _CleanBurstPainter(
                                progress: _pop.value,
                                color: cokeRed,
                                secondary: c.ink.withValues(alpha: 0.16),
                              ),
                            ),
                          ),
                          ScaleTransition(
                            scale: Tween<double>(begin: 0.72, end: 1.0).animate(
                              CurvedAnimation(
                                parent: _pop,
                                curve: const Interval(
                                  0.0,
                                  0.65,
                                  curve: Curves.easeOutBack,
                                ),
                              ),
                            ),
                            child: Container(
                              width: 96,
                              height: 96,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: circleBg,
                                shape: BoxShape.circle,
                              ),
                              child: widget.cokeUrl != null
                                  ? CachedNetworkImage(
                                      imageUrl: widget.cokeUrl!,
                                      fit: BoxFit.contain,
                                      errorWidget: (_, _, _) => const Icon(
                                        Icons.local_drink_rounded,
                                        size: 46,
                                        color: cokeRed,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.local_drink_rounded,
                                      size: 46,
                                      color: cokeRed,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'FREE GIFT UNLOCKED',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: cokeRed,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Hurray! You unlocked a\nfree Coca-Cola',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        height: 1.15,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${PromoConfig.freeCokeVariant} can added to your order list — Free.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                        color: c.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: cokeRed,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Got it',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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

/// Minimal editorial radial tick burst — clean, short, crisp, zero cartoon blobs.
class _CleanBurstPainter extends CustomPainter {
  _CleanBurstPainter({
    required this.progress,
    required this.color,
    required this.secondary,
  });

  final double progress;
  final Color color;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final t = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - math.max(0.0, (progress - 0.35) / 0.65)).clamp(0.0, 1.0);
    if (fade <= 0) return;

    const rays = 10;
    for (var i = 0; i < rays; i++) {
      final angle = (i * 2 * math.pi / rays) - math.pi / 2;
      final inner = 48 + t * 14;
      final len = (i.isEven ? 10.0 : 6.0) * (1.0 - t * 0.3);
      final p1 = Offset(
        center.dx + math.cos(angle) * inner,
        center.dy + math.sin(angle) * inner,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * (inner + len),
        center.dy + math.sin(angle) * (inner + len),
      );
      final paint = Paint()
        ..color = (i.isEven ? color : secondary).withValues(alpha: fade * 0.85)
        ..strokeWidth = i.isEven ? 2.6 : 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(_CleanBurstPainter old) => old.progress != progress;
}
