import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/promo_config.dart';
import '../../core/motion/app_motion.dart';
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A1B30),
              Color(0xFF133A5A),
              Color(0xFF0D4E46),
            ],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0xFFFCD34D).withValues(alpha: 0.55),
            width: 1.5,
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
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCD34D).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFFFCD34D).withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.ac_unit_rounded,
                            size: 12, color: Color(0xFFFDE68A)),
                        SizedBox(width: 5),
                        Text(
                          'LUCKY WINTER EVENT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: Color(0xFFFDE68A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: anim,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(
                          0, math.sin(anim.value * math.pi * 2) * 4.0),
                      child: child,
                    ),
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFEF3C7),
                            Color(0xFFFBBF24),
                            Color(0xFFD97706),
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFBBF24)
                                .withValues(alpha: 0.45),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        size: 38,
                        color: Color(0xFF451A03),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Win ₹1,000 Cash!',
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
                    isRegistered
                        ? 'You’re confirmed with Ticket #$userTicket! Draw happens on $drawDay.'
                        : 'Place your 1st order of ₹30+ to enter the Lucky Winter Draw happening $drawDay.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.85),
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BreathingDot(
                          color: Color(0xFF4ADE80),
                          size: 6.5,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            isRegistered
                                ? '$totalRegistered in · Ticket #$userTicket'
                                : '$totalRegistered in · Next #$nextTicket',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: onExplore,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFBBF24),
                        foregroundColor: const Color(0xFF451A03),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'View Lucky Draw',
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
                    onPressed: onNext,
                    child: Text(
                      'Next Offer →',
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

    final accent = unlocked ? c.brand : const Color(0xFFDC2626);
    final bg = unlocked
        ? c.brandSoft
        : (c.isDark ? const Color(0xFF2B1416) : const Color(0xFFFEF2F2));
    final border = unlocked
        ? c.brand.withValues(alpha: 0.45)
        : const Color(0xFFDC2626).withValues(alpha: c.isDark ? 0.45 : 0.25);

    return PopOnChange(
      trigger: unlocked,
      peakScale: 1.04,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: AppMotion.easeOutExpo,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: unlocked ? 1.4 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: 0.22),
                ),
              ),
              child: cokeUrl != null
                  ? CachedNetworkImage(
                      imageUrl: cokeUrl,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => Icon(
                        Icons.local_drink_rounded,
                        color: accent,
                        size: 24,
                      ),
                    )
                  : Icon(
                      Icons.local_drink_rounded,
                      color: accent,
                      size: 24,
                    ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          unlocked
                              ? 'FREE Coke Unlocked! 🎉'
                              : 'FREE Coke on ₹200+ order',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: unlocked
                                ? c.brand
                                : (c.isDark
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFF991B1B)),
                          ),
                        ),
                      ),
                      if (unlocked) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.brand,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            '₹0',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    unlocked
                        ? 'A chilled Coca-Cola will be included with your drop!'
                        : 'Add ${formatRupees(remaining)} more to unlock a free Coca-Cola can.',
                    style: TextStyle(
                      fontSize: 11.4,
                      fontWeight: FontWeight.w600,
                      color: c.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: progress),
                      duration: const Duration(milliseconds: 420),
                      curve: AppMotion.easeOutExpo,
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 5.5,
                        backgroundColor: c.isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.08),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!unlocked) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => context.go('/catalog'),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Add',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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
