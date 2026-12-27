import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/promo_config.dart';
import '../../core/models/models.dart';
import '../../core/motion/app_motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/sabke_widgets.dart';

/// Shared helper to resolve the live Lucky Winter status (falls back cleanly
/// to defaults in demo/offline mode without ever showing fake user counts).
LuckyWinterStatus effectiveLuckyWinter(SabkeState state) {
  final live = state.luckyWinterStatus;
  if (live != null) return live;
  // In demo mode only, derive from local orders; in live mode show 0 until RPC loads.
  return LuckyWinterStatus(
    totalRegistered: 0,
    minOrderPaise: PromoConfig.luckyWinterMinOrderPaise,
    prizeRupees: PromoConfig.luckyWinterPrizeRupees,
    drawAt: PromoConfig.luckyWinterDefaultDrawAt,
  );
}

String formatDrawDateIst(DateTime drawAt) {
  final ist = drawAt.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateFormat('EEE, d MMM').format(ist);
}

String formatDrawTimeIst(DateTime drawAt) {
  final ist = drawAt.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateFormat('h:mm a').format(ist);
}

// ============================================================================
// HOME BANNER — Animated Lucky Winter Hero Card
// ============================================================================

class LuckyWinterBanner extends ConsumerStatefulWidget {
  const LuckyWinterBanner({super.key});

  @override
  ConsumerState<LuckyWinterBanner> createState() => _LuckyWinterBannerState();
}

class _LuckyWinterBannerState extends ConsumerState<LuckyWinterBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final List<_SnowFlake> _flakes;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    final rng = math.Random(101);
    _flakes = List.generate(
      26,
      (i) => _SnowFlake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 1.5 + rng.nextDouble() * 2.8,
        speed: 0.4 + rng.nextDouble() * 0.8,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: 0.3 + rng.nextDouble() * 0.55,
      ),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sabkeProvider);
    final status = effectiveLuckyWinter(state);
    final drawDay = formatDrawDateIst(status.drawAt);

    return PressScale(
      scale: 0.97,
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/lucky-winter');
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F2B46).withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              // Rich midnight-winter gradient backdrop
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF0B1E33),
                        Color(0xFF133A5A),
                        Color(0xFF0E4D45),
                      ],
                    ),
                  ),
                ),
              ),
              // Subtle animated snowfall + golden shimmer wave
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (_, _) => CustomPaint(
                    painter: _BannerAtmospherePainter(
                      progress: _anim.value,
                      flakes: _flakes,
                    ),
                  ),
                ),
              ),
              // Gold edge highlight
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFFCD34D).withValues(alpha: 0.42),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              // Banner content
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFCD34D)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFFFCD34D)
                                        .withValues(alpha: 0.5),
                                    width: 0.8,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.ac_unit_rounded,
                                        size: 11, color: Color(0xFFFDE68A)),
                                    SizedBox(width: 4),
                                    Text(
                                      'LUCKY WINTER',
                                      style: TextStyle(
                                        fontSize: 9.2,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.8,
                                        color: Color(0xFFFDE68A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const BreathingDot(
                                      color: Color(0xFF4ADE80),
                                      size: 5.5,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      status.isRegistered
                                          ? 'Ticket #${status.userTicketNumber}'
                                          : '${status.totalRegistered} joined',
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          const Text(
                            'Win ₹1,000 Cash!',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.4,
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            status.isRegistered
                                ? 'You’re in! Draw on $drawDay · Min ₹30 1st order'
                                : '1st order of ₹30+ enters the draw · $drawDay',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.84),
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5.5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  status.isRegistered
                                      ? 'View My Ticket'
                                      : 'View Draw & Queue',
                                  style: const TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1E1B12),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: Color(0xFF1E1B12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Animated golden prize ticket medallion
                    AnimatedBuilder(
                      animation: _anim,
                      builder: (_, child) {
                        final bob = math.sin(_anim.value * math.pi * 2) * 3.5;
                        final tilt = math.sin(_anim.value * math.pi * 2) * 0.05;
                        return Transform.translate(
                          offset: Offset(0, bob),
                          child: Transform.rotate(angle: tilt, child: child),
                        );
                      },
                      child: Container(
                        width: 78,
                        height: 86,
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
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFBBF24)
                                  .withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                size: 13,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.confirmation_number_rounded,
                                  size: 24,
                                  color: Color(0xFF451A03),
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  '₹1,000',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF451A03),
                                    letterSpacing: -0.3,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  status.isRegistered
                                      ? '#${status.userTicketNumber}'
                                      : 'PRIZE',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                    color: const Color(0xFF451A03)
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// FULL EVENT PAGE — Interactive & Animated Lucky Winter Draw
// ============================================================================

class LuckyWinterScreen extends ConsumerStatefulWidget {
  const LuckyWinterScreen({super.key});

  @override
  ConsumerState<LuckyWinterScreen> createState() => _LuckyWinterScreenState();
}

class _LuckyWinterScreenState extends ConsumerState<LuckyWinterScreen>
    with TickerProviderStateMixin {
  late final AnimationController _ambientCtrl;
  late final AnimationController _confettiCtrl;
  late final List<_SnowFlake> _flakes;
  late final List<_ConfettiPiece> _confetti;
  Timer? _countdownTimer;
  Timer? _sparkleTimer;
  DateTime _now = DateTime.now().toUtc();
  Offset _tilt = Offset.zero;
  bool _showSparkleBanner = false;

  @override
  void initState() {
    super.initState();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    final rng = math.Random(2027);
    _flakes = List.generate(
      48,
      (i) => _SnowFlake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 1.5 + rng.nextDouble() * 3.4,
        speed: 0.35 + rng.nextDouble() * 0.9,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: 0.25 + rng.nextDouble() * 0.6,
      ),
    );

    const palette = [
      Color(0xFFFDE047),
      Color(0xFF4ADE80),
      Color(0xFF38BDF8),
      Color(0xFFF97316),
      Color(0xFFFFFFFF),
    ];
    _confetti = List.generate(
      44,
      (i) => _ConfettiPiece(
        angle: -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.9,
        velocity: 180 + rng.nextDouble() * 240,
        spin: (rng.nextDouble() - 0.5) * 8,
        color: palette[i % palette.length],
        size: 5 + rng.nextDouble() * 5,
      ),
    );

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sabkeProvider.notifier).refreshLuckyWinterStatus();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _sparkleTimer?.cancel();
    _ambientCtrl.dispose();
    _confettiCtrl.dispose();
    super.dispose();
  }

  void _burstConfetti() {
    HapticFeedback.mediumImpact();
    _confettiCtrl.forward(from: 0);
    setState(() => _showSparkleBanner = true);
    _sparkleTimer?.cancel();
    _sparkleTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _showSparkleBanner = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = ref.watch(sabkeProvider);
    final status = effectiveLuckyWinter(state);
    final remaining = status.drawAt.difference(_now);
    final drawDay = formatDrawDateIst(status.drawAt);
    final drawTime = formatDrawTimeIst(status.drawAt);
    final isLoggedIn = state.profile != null;

    return ResponsiveFrame(
      maxWidth: 480,
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            RefreshIndicator(
              color: const Color(0xFFF59E0B),
              onRefresh: () =>
                  ref.read(sabkeProvider.notifier).refreshLuckyWinterStatus(),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 112),
                children: [
                  // Animated Winter Night Hero + 3D Golden Ticket
                  ClipRect(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFF071324),
                                  Color(0xFF102C4A),
                                  Color(0xFF0C4A43),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _ambientCtrl,
                            builder: (_, _) => CustomPaint(
                              painter: _HeroSnowPainter(
                                progress: _ambientCtrl.value,
                                flakes: _flakes,
                              ),
                            ),
                          ),
                        ),
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
                            child: Column(
                              children: [
                                // Top bar
                                Row(
                                  children: [
                                    PressScale(
                                      onTap: () {
                                        if (context.canPop()) {
                                          context.pop();
                                        } else {
                                          context.go('/home');
                                        }
                                      },
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.arrow_back_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 11, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFCD34D)
                                            .withValues(alpha: 0.18),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: const Color(0xFFFCD34D)
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.ac_unit_rounded,
                                              size: 13,
                                              color: Color(0xFFFDE68A)),
                                          const SizedBox(width: 5),
                                          Text(
                                            drawDay.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.7,
                                              color: Color(0xFFFDE68A),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'LUCKY WINTER DRAW',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 2.2,
                                    color: Color(0xFF7DD3FC),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Win ₹1,000 Cash',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: -0.7,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Place your first ₹30+ order & your ticket enters next Sunday’s live draw.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.84),
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 22),

                                // Interactive 3D-tilting Golden Ticket
                                GestureDetector(
                                  onPanUpdate: (d) {
                                    setState(() {
                                      _tilt = Offset(
                                        (_tilt.dx + d.delta.dx * 0.008)
                                            .clamp(-0.28, 0.28),
                                        (_tilt.dy - d.delta.dy * 0.008)
                                            .clamp(-0.28, 0.28),
                                      );
                                    });
                                  },
                                  onPanEnd: (_) =>
                                      setState(() => _tilt = Offset.zero),
                                  onTap: _burstConfetti,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.0014)
                                      ..rotateX(_tilt.dy)
                                      ..rotateY(_tilt.dx),
                                    transformAlignment: Alignment.center,
                                    child: _GoldenTicketCard(
                                      status: status,
                                      isLoggedIn: isLoggedIn,
                                      animValue: _ambientCtrl,
                                      sparkleActive: _showSparkleBanner,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap or tilt ticket for confetti ✨',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.62),
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Live Countdown
                                _CountdownStrip(
                                  remaining: remaining,
                                  drawDay: drawDay,
                                  drawTime: drawTime,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Body cards
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Live Queue & Registered Count (PRIVACY-SAFE — no names!)
                        StaggerReveal(
                          index: 1,
                          child: SabkeCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const BreathingDot(
                                      color: Color(0xFF10B981),
                                      size: 7.5,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      'LIVE DRAW QUEUE',
                                      style: context.text.labelSmall?.copyWith(
                                        letterSpacing: 0.9,
                                        color: c.inkSecondary,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: c.brandSoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.lock_outline_rounded,
                                              size: 11, color: c.brand),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Names hidden',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: c.brand,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _QueueStatBox(
                                        label: 'Registered',
                                        valueWidget: RollingInt(
                                          value: status.totalRegistered,
                                          builder: (_, v) => Text(
                                            '$v',
                                            style: SabkeTheme.mono(
                                              context,
                                              fontSize: 28,
                                              fontWeight: FontWeight.w900,
                                              color: c.ink,
                                            ),
                                          ),
                                        ),
                                        sub: status.totalRegistered == 1
                                            ? 'student in pool'
                                            : 'students in pool',
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _QueueStatBox(
                                        label: status.isRegistered
                                            ? 'Your Ticket'
                                            : 'Next Spot',
                                        highlight: true,
                                        valueWidget: Text(
                                          status.isRegistered
                                              ? '#${status.userTicketNumber}'
                                              : (status.hasPriorOrderBelowMin
                                                  ? '—'
                                                  : '#${status.nextTicketPreview}'),
                                          style: SabkeTheme.mono(
                                            context,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w900,
                                            color: c.brand,
                                          ),
                                        ),
                                        sub: status.isRegistered
                                            ? 'confirmed entry'
                                            : (status.hasPriorOrderBelowMin
                                                ? '1st order < ₹30'
                                                : 'if you order now'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                _AnonymousTicketQueueGrid(status: status),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // How to Enter (3 interactive checklist steps)
                        StaggerReveal(
                          index: 2,
                          child: SabkeCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'HOW TO ENTER',
                                  style: context.text.labelSmall?.copyWith(
                                    letterSpacing: 0.9,
                                    color: c.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _StepRow(
                                  number: '1',
                                  done: isLoggedIn,
                                  title: 'Sign in to SabkeSath',
                                  subtitle: isLoggedIn
                                      ? 'Account verified & ready'
                                      : 'Use your hostel mobile number',
                                ),
                                _StepRow(
                                  number: '2',
                                  done: status.isRegistered,
                                  title: 'Place your 1st order (min ₹30)',
                                  subtitle: status.isRegistered
                                      ? 'Entry confirmed · ${status.qualifyingOrderCode ?? ''}'
                                      : (status.hasPriorOrderBelowMin
                                          ? 'Your first order was below ₹30'
                                          : 'Automatic ticket assigned right after ordering'),
                                ),
                                _StepRow(
                                  number: '3',
                                  done: false,
                                  isLast: true,
                                  title: 'Wait for $drawDay live draw',
                                  subtitle:
                                      'Winner takes home ₹1,000 cash prize!',
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Terms & Conditions
                        StaggerReveal(
                          index: 3,
                          child: SabkeCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.description_outlined,
                                        size: 16, color: c.inkSecondary),
                                    const SizedBox(width: 6),
                                    Text(
                                      'TERMS & CONDITIONS',
                                      style: context.text.labelSmall?.copyWith(
                                        letterSpacing: 0.9,
                                        color: c.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const _TermBullet(
                                  'Eligible only on your very first valid order on SabkeSath.',
                                ),
                                const _TermBullet(
                                  'Minimum order value must be ₹30 or more.',
                                ),
                                _TermBullet(
                                  'Lucky draw will be held on $drawDay at $drawTime IST.',
                                ),
                                const _TermBullet(
                                  'One lucky winner receives a ₹1,000 cash prize directly via UPI.',
                                ),
                                const _TermBullet(
                                  'Cancelled, rejected, or fully refunded orders are excluded.',
                                ),
                                const _TermBullet(
                                  'One entry per student account. Admin/team accounts cannot win.',
                                ),
                                const _TermBullet(
                                  'Privacy promise: only total count & your own queue number are shown — other participants’ names are never displayed.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Confetti burst overlay
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confettiCtrl,
                  builder: (_, _) {
                    if (_confettiCtrl.value <= 0 || _confettiCtrl.value >= 1) {
                      return const SizedBox.shrink();
                    }
                    return CustomPaint(
                      painter: _ConfettiPainter(
                        progress: _confettiCtrl.value,
                        pieces: _confetti,
                      ),
                    );
                  },
                ),
              ),
            ),

            // Sticky bottom CTA
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  MediaQuery.of(context).padding.bottom + 14,
                ),
                decoration: BoxDecoration(
                  color: c.surface.withValues(alpha: 0.95),
                  border: Border(top: BorderSide(color: c.border)),
                  boxShadow: c.floatingShadow,
                ),
                child: SabkeButton(
                  label: !isLoggedIn
                      ? 'Sign in · Claim #${status.nextTicketPreview}'
                      : status.isRegistered
                          ? 'Entered! #${status.userTicketNumber} · Shop More'
                          : status.isAdminViewer
                              ? 'Back to Shop'
                              : status.hasPriorOrderBelowMin
                                  ? 'Browse Catalog'
                                  : 'Order ₹30+ · Claim #${status.nextTicketPreview}',
                  icon: status.isRegistered
                      ? Icons.celebration_rounded
                      : Icons.shopping_bag_outlined,
                  onPressed: () {
                    if (!isLoggedIn) {
                      ref
                          .read(sabkeProvider.notifier)
                          .setPendingReturnRoute('/lucky-winter');
                      context.push('/login');
                    } else if (status.isRegistered) {
                      _burstConfetti();
                      Future.delayed(const Duration(milliseconds: 500), () {
                        if (context.mounted) context.go('/catalog');
                      });
                    } else {
                      context.go('/catalog');
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoldenTicketCard extends StatelessWidget {
  const _GoldenTicketCard({
    required this.status,
    required this.isLoggedIn,
    required this.animValue,
    required this.sparkleActive,
  });

  final LuckyWinterStatus status;
  final bool isLoggedIn;
  final Animation<double> animValue;
  final bool sparkleActive;

  @override
  Widget build(BuildContext context) {
    final isEntered = status.isRegistered;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFEF08A),
            Color(0xFFF59E0B),
            Color(0xFFFEF9C3),
            Color(0xFFB45309),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFBBF24)
                .withValues(alpha: sparkleActive ? 0.65 : 0.35),
            blurRadius: sparkleActive ? 34 : 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isEntered
                        ? const [Color(0xFF064E3B), Color(0xFF042F2E)]
                        : const [Color(0xFF172554), Color(0xFF0F172A)],
                  ),
                ),
              ),
            ),
            // Moving sheen highlight across ticket
            Positioned.fill(
              child: AnimatedBuilder(
                animation: animValue,
                builder: (_, _) {
                  final dx = -1.6 + animValue.value * 3.2;
                  return FractionallySizedBox(
                    widthFactor: 0.45,
                    alignment: Alignment(dx, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0),
                            const Color(0xFFFDE68A).withValues(alpha: 0.16),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isEntered
                                  ? Icons.verified_rounded
                                  : Icons.confirmation_number_rounded,
                              size: 16,
                              color: const Color(0xFFFDE047),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isEntered
                                    ? 'ENTRY CONFIRMED'
                                    : (status.isAdminViewer
                                        ? 'ADMIN PREVIEW'
                                        : (status.hasPriorOrderBelowMin
                                            ? 'NOT ELIGIBLE'
                                            : 'YOUR DRAW TICKET')),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  color: Color(0xFFFDE047),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isEntered
                              ? 'Queue #${status.userTicketNumber}'
                              : (status.hasPriorOrderBelowMin
                                  ? '1st Order < ₹30'
                                  : 'Slot #${status.nextTicketPreview} Open'),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.5,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          isEntered
                              ? 'Order ${status.qualifyingOrderCode ?? ''} · Good luck!'
                              : (isLoggedIn
                                  ? 'Complete a ₹30+ first order to lock it in'
                                  : 'Sign in & order ₹30+ to grab this spot'),
                          style: TextStyle(
                            fontSize: 11.8,
                            color: Colors.white.withValues(alpha: 0.78),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 1.2,
                    height: 68,
                    color: const Color(0xFFFDE047).withValues(alpha: 0.35),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    children: [
                      const Text(
                        'PRIZE',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: Color(0xFFFDE68A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        '₹1,000',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFDE047),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '1 Winner',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.72),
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
    );
  }
}

class _CountdownStrip extends StatelessWidget {
  const _CountdownStrip({
    required this.remaining,
    required this.drawDay,
    required this.drawTime,
  });

  final Duration remaining;
  final String drawDay;
  final String drawTime;

  @override
  Widget build(BuildContext context) {
    final safe = remaining.isNegative ? Duration.zero : remaining;
    final days = safe.inDays;
    final hours = safe.inHours.remainder(24);
    final mins = safe.inMinutes.remainder(60);
    final secs = safe.inSeconds.remainder(60);

    return Column(
      children: [
        Text(
          remaining.isNegative
              ? 'DRAW HAPPENING NOW!'
              : 'DRAW ON $drawDay · $drawTime IST'.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            color: Colors.white.withValues(alpha: 0.74),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _TimeBox(value: days.toString().padLeft(2, '0'), label: 'DAYS'),
            _colon(),
            _TimeBox(value: hours.toString().padLeft(2, '0'), label: 'HRS'),
            _colon(),
            _TimeBox(value: mins.toString().padLeft(2, '0'), label: 'MIN'),
            _colon(),
            _TimeBox(value: secs.toString().padLeft(2, '0'), label: 'SEC'),
          ],
        ),
      ],
    );
  }

  Widget _colon() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Text(
          ':',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
      );
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          FlipText(
            text: value,
            style: SabkeTheme.mono(
              context,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: const Color(0xFFFDE68A).withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueStatBox extends StatelessWidget {
  const _QueueStatBox({
    required this.label,
    required this.valueWidget,
    required this.sub,
    this.highlight = false,
  });

  final String label;
  final Widget valueWidget;
  final String sub;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: highlight ? c.brandSoft : c.surfaceSunken,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ? c.brand.withValues(alpha: 0.35) : c.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: highlight ? c.brand : c.inkMuted,
            ),
          ),
          const SizedBox(height: 3),
          valueWidget,
          Text(
            sub,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Visual anonymous ticket queue — displays ONLY ticket numbers, never names!
class _AnonymousTicketQueueGrid extends StatelessWidget {
  const _AnonymousTicketQueueGrid({required this.status});
  final LuckyWinterStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = status.totalRegistered;
    final mine = status.userTicketNumber;
    final nextSpot = status.nextTicketPreview;

    // Show a compact, meaningful slice around total / user ticket
    final spots = <int>{};
    if (total == 0) {
      spots.addAll([1, 2, 3, 4, 5]);
    } else if (total <= 18) {
      for (var i = 1; i <= total + 1; i++) {
        spots.add(i);
      }
    } else {
      for (var i = 1; i <= 4; i++) {
        spots.add(i);
      }
      if (mine != null) {
        for (var i = mine - 1; i <= mine + 1; i++) {
          if (i >= 1 && i <= total) spots.add(i);
        }
      }
      for (var i = total - 2; i <= total + 1; i++) {
        if (i >= 1) spots.add(i);
      }
    }
    final ordered = spots.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < ordered.length; i++) ...[
              if (i > 0 && ordered[i] > ordered[i - 1] + 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                  child: Text('···', style: TextStyle(color: c.inkMuted)),
                ),
              Builder(builder: (_) {
                final num = ordered[i];
                final isMine = mine == num;
                final isNext = !status.isRegistered &&
                    !status.hasPriorOrderBelowMin &&
                    num == nextSpot;
                final isTaken = num <= total && !isMine;

                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isMine
                        ? const Color(0xFFF59E0B)
                        : isNext
                            ? c.brandSoft
                            : isTaken
                                ? c.surfaceSunken
                                : c.canvas,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isMine
                          ? const Color(0xFFB45309)
                          : isNext
                              ? c.brand
                              : c.border,
                      width: (isMine || isNext) ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMine
                            ? Icons.star_rounded
                            : isNext
                                ? Icons.confirmation_number_outlined
                                : isTaken
                                    ? Icons.lock_rounded
                                    : Icons.add_rounded,
                        size: 12,
                        color: isMine
                            ? const Color(0xFF451A03)
                            : isNext
                                ? c.brand
                                : c.inkMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isMine
                            ? '#$num YOU'
                            : isNext
                                ? '#$num NEXT'
                                : '#$num',
                        style: SabkeTheme.mono(
                          context,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isMine
                              ? const Color(0xFF451A03)
                              : isNext
                                  ? c.brand
                                  : isTaken
                                      ? c.inkSecondary
                                      : c.inkMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          total == 0
              ? 'Be the very first student to lock in Ticket #1!'
              : status.isRegistered
                  ? 'You hold Ticket #$mine out of $total registered.'
                  : 'Place a ₹30+ first order to claim Ticket #$nextSpot.',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: c.inkSecondary,
          ),
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.done,
    required this.title,
    required this.subtitle,
    this.isLast = false,
  });

  final String number;
  final bool done;
  final String title;
  final String subtitle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: done ? c.brand : c.surfaceSunken,
              shape: BoxShape.circle,
              border: Border.all(
                color: done ? c.brand : c.borderStrong,
              ),
            ),
            child: Center(
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 15, color: Colors.white)
                  : Text(
                      number,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: c.inkSecondary,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall?.copyWith(
                    color: done ? c.brand : c.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: context.text.bodySmall?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TermBullet extends StatelessWidget {
  const _TermBullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: c.brand,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.4,
                height: 1.38,
                color: c.inkSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// CUSTOM PAINTERS — Falling Snow, Shimmer Wave & Confetti Burst
// ============================================================================

class _SnowFlake {
  const _SnowFlake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.phase,
    required this.opacity,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double phase;
  final double opacity;
}

class _BannerAtmospherePainter extends CustomPainter {
  _BannerAtmospherePainter({
    required this.progress,
    required this.flakes,
  });

  final double progress;
  final List<_SnowFlake> flakes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final f in flakes) {
      final fy = ((f.y + progress * f.speed) % 1.0) * size.height;
      final fx = (f.x * size.width) +
          math.sin(progress * math.pi * 2 + f.phase) * 9;
      paint.color = Colors.white.withValues(alpha: f.opacity);
      canvas.drawCircle(Offset(fx, fy), f.size, paint);
    }

    // Soft glowing golden orb behind right ticket
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFBBF24).withValues(alpha: 0.22),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.85, size.height * 0.48),
          radius: 78,
        ),
      );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.48),
      78,
      glowPaint,
    );
  }

  @override
  bool shouldRepaint(_BannerAtmospherePainter old) => old.progress != progress;
}

class _HeroSnowPainter extends CustomPainter {
  _HeroSnowPainter({required this.progress, required this.flakes});

  final double progress;
  final List<_SnowFlake> flakes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final f in flakes) {
      final fy = ((f.y + progress * f.speed) % 1.0) * size.height;
      final fx = (f.x * size.width) +
          math.sin(progress * math.pi * 2 + f.phase) * 14;
      paint.color = Colors.white.withValues(alpha: f.opacity);
      canvas.drawCircle(Offset(fx, fy), f.size, paint);
    }
  }

  @override
  bool shouldRepaint(_HeroSnowPainter old) => old.progress != progress;
}

class _ConfettiPiece {
  const _ConfettiPiece({
    required this.angle,
    required this.velocity,
    required this.spin,
    required this.color,
    required this.size,
  });

  final double angle;
  final double velocity;
  final double spin;
  final Color color;
  final double size;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required this.pieces});

  final double progress;
  final List<_ConfettiPiece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.34);
    final t = progress;
    final gravity = 520.0;
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in pieces) {
      final dx = math.cos(p.angle) * p.velocity * t;
      final dy = math.sin(p.angle) * p.velocity * t + 0.5 * gravity * t * t;
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(p.spin * t);
      paint.color = p.color.withValues(alpha: alpha);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}
