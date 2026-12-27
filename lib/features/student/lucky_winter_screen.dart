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

/// Shared helper to resolve the live Lucky Winter status.
LuckyWinterStatus effectiveLuckyWinter(SabkeState state) {
  final live = state.luckyWinterStatus;
  if (live != null) return live;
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

String _serial(int n) => n.toString().padLeft(3, '0');

// ============================================================================
// HOME BANNER — Editorial Obsidian Card + Die-Cut Ivory Raffle Stub
// ============================================================================

class LuckyWinterBanner extends ConsumerStatefulWidget {
  const LuckyWinterBanner({super.key});

  @override
  ConsumerState<LuckyWinterBanner> createState() => _LuckyWinterBannerState();
}

class _LuckyWinterBannerState extends ConsumerState<LuckyWinterBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snow;
  late final List<_Flake> _flakes;

  @override
  void initState() {
    super.initState();
    _snow = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    final rng = math.Random(17);
    _flakes = List.generate(
      18,
      (_) => _Flake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        r: 1.0 + rng.nextDouble() * 1.8,
        speed: 0.35 + rng.nextDouble() * 0.65,
        phase: rng.nextDouble() * math.pi * 2,
        alpha: 0.16 + rng.nextDouble() * 0.28,
      ),
    );
  }

  @override
  void dispose() {
    _snow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sabkeProvider);
    final status = effectiveLuckyWinter(state);
    final drawDay = formatDrawDateIst(status.drawAt).toUpperCase();
    final stubNum = status.isRegistered
        ? _serial(status.userTicketNumber!)
        : _serial(status.nextTicketPreview);

    return PressScale(
      scale: 0.98,
      onTap: () {
        HapticFeedback.selectionClick();
        context.push('/lucky-winter');
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0E1116),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.09),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _snow,
                  builder: (_, _) => CustomPaint(
                    painter: _SubtleSnowPainter(
                      progress: _snow.value,
                      flakes: _flakes,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LUCKY WINTER  ·  $drawDay',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: Colors.white.withValues(alpha: 0.56),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Win ₹1,000',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.9,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            status.isRegistered
                                ? 'You hold ticket #$stubNum of ${status.totalRegistered}'
                                : 'First ₹30+ order enters the Sunday draw.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                          const SizedBox(height: 11),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                status.isRegistered
                                    ? 'View ticket'
                                    : '${status.totalRegistered} entered  ·  Enter draw',
                                style: const TextStyle(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 13.5,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Crisp physical ivory die-cut raffle stub
                    AnimatedBuilder(
                      animation: _snow,
                      builder: (_, child) {
                        final tilt = -0.06 + math.sin(_snow.value * math.pi * 2) * 0.025;
                        return Transform.rotate(angle: tilt, child: child);
                      },
                      child: MiniRaffleStub(
                        number: stubNum,
                        entered: status.isRegistered,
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

/// Reusable die-cut ivory raffle stub (used on Home Banner and Launch Popup).
class MiniRaffleStub extends StatelessWidget {
  const MiniRaffleStub({
    super.key,
    required this.number,
    this.entered = false,
    this.width = 76,
    this.height = 92,
  });

  final String number;
  final bool entered;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bg = entered ? const Color(0xFFDCFCE7) : const Color(0xFFF6F4EE);
    final ink = entered ? const Color(0xFF064E3B) : const Color(0xFF111318);
    final muted = ink.withValues(alpha: 0.48);

    return ClipPath(
      clipper: const _StubClipper(notchRadius: 6, notchFraction: 0.64),
      child: Container(
        width: width,
        height: height,
        color: bg,
        padding: EdgeInsets.symmetric(
          horizontal: width * 0.11,
          vertical: height * 0.10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              entered ? 'IN DRAW' : 'RAFFLE',
              style: TextStyle(
                fontSize: width * 0.105,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: muted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '#$number',
              style: TextStyle(
                fontSize: width * 0.255,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
                color: ink,
                height: 1.0,
              ),
            ),
            const Spacer(),
            CustomPaint(
              size: Size(width * 0.78, 1.5),
              painter: _DashedLinePainter(color: ink.withValues(alpha: 0.22)),
            ),
            const Spacer(),
            SizedBox(
              width: width * 0.68,
              height: height * 0.16,
              child: CustomPaint(
                painter: _BarcodePainter(color: ink.withValues(alpha: 0.78)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// FULL EVENT PAGE — Editorial Raffle Pass & Anonymous Queue
// ============================================================================

class LuckyWinterScreen extends ConsumerStatefulWidget {
  const LuckyWinterScreen({super.key});

  @override
  ConsumerState<LuckyWinterScreen> createState() => _LuckyWinterScreenState();
}

class _LuckyWinterScreenState extends ConsumerState<LuckyWinterScreen>
    with TickerProviderStateMixin {
  late final AnimationController _snowCtrl;
  late final AnimationController _burstCtrl;
  late final List<_Flake> _flakes;
  late final List<_SparkDot> _sparks;
  Timer? _countdownTimer;
  DateTime _now = DateTime.now().toUtc();
  Offset _tilt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _snowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..repeat();
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    final rng = math.Random(2027);
    _flakes = List.generate(
      34,
      (_) => _Flake(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        r: 1.0 + rng.nextDouble() * 2.1,
        speed: 0.3 + rng.nextDouble() * 0.7,
        phase: rng.nextDouble() * math.pi * 2,
        alpha: 0.14 + rng.nextDouble() * 0.32,
      ),
    );

    // Subtle monochrome + warm champagne micro-sparks (no cartoon rainbow)
    const tones = [
      Color(0xFFFFFFFF),
      Color(0xFFE7E2D4),
      Color(0xFF4ADE80),
      Color(0xFFA1A1AA),
    ];
    _sparks = List.generate(
      26,
      (i) => _SparkDot(
        angle: -math.pi / 2 + (rng.nextDouble() - 0.5) * 2.4,
        speed: 110 + rng.nextDouble() * 170,
        radius: 2.0 + rng.nextDouble() * 2.6,
        color: tones[i % tones.length],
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
    _snowCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _tapPass() {
    HapticFeedback.lightImpact();
    _burstCtrl.forward(from: 0);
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
              color: c.ink,
              onRefresh: () =>
                  ref.read(sabkeProvider.notifier).refreshLuckyWinterStatus(),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 108),
                children: [
                  // Minimal obsidian hero with real die-cut raffle pass
                  ClipRect(
                    child: Container(
                      color: const Color(0xFF0E1116),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: AnimatedBuilder(
                              animation: _snowCtrl,
                              builder: (_, _) => CustomPaint(
                                painter: _SubtleSnowPainter(
                                  progress: _snowCtrl.value,
                                  flakes: _flakes,
                                ),
                              ),
                            ),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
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
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.08),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.14),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.arrow_back_rounded,
                                            color: Colors.white,
                                            size: 19,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '$drawDay  ·  $drawTime',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white
                                              .withValues(alpha: 0.66),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 22),
                                  Text(
                                    'LUCKY WINTER',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.8,
                                      color: Colors.white
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Win ₹1,000',
                                    style: TextStyle(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      letterSpacing: -1.3,
                                      height: 0.98,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'One first order of ₹30 or more enters Sunday’s live hostel draw.',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: Colors.white
                                          .withValues(alpha: 0.72),
                                      height: 1.38,
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  // Interactive die-cut physical raffle ticket
                                  GestureDetector(
                                    onPanUpdate: (d) {
                                      setState(() {
                                        _tilt = Offset(
                                          (_tilt.dx + d.delta.dx * 0.007)
                                              .clamp(-0.22, 0.22),
                                          (_tilt.dy - d.delta.dy * 0.007)
                                              .clamp(-0.22, 0.22),
                                        );
                                      });
                                    },
                                    onPanEnd: (_) =>
                                        setState(() => _tilt = Offset.zero),
                                    onTap: _tapPass,
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      transform: Matrix4.identity()
                                        ..setEntry(3, 2, 0.0012)
                                        ..rotateX(_tilt.dy)
                                        ..rotateY(_tilt.dx),
                                      transformAlignment: Alignment.center,
                                      child: _PhysicalRafflePass(
                                        status: status,
                                        isLoggedIn: isLoggedIn,
                                        drawDay: drawDay,
                                        shimmer: _snowCtrl,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // Bare crisp tabular countdown
                                  _MinimalCountdown(remaining: remaining),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Flat editorial sections directly on canvas (no nested card soup)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Queue numbers
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RollingInt(
                                    value: status.totalRegistered,
                                    builder: (_, v) => Text(
                                      '$v',
                                      style: SabkeTheme.mono(
                                        context,
                                        fontSize: 34,
                                        fontWeight: FontWeight.w800,
                                        color: c.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Entered so far',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 44,
                              color: c.border,
                            ),
                            const SizedBox(width: 22),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    status.isRegistered
                                        ? '#${_serial(status.userTicketNumber!)}'
                                        : (status.hasPriorOrderBelowMin
                                            ? '—'
                                            : '#${_serial(status.nextTicketPreview)}'),
                                    style: SabkeTheme.mono(
                                      context,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      color: status.isRegistered
                                          ? c.brand
                                          : c.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    status.isRegistered
                                        ? 'Your ticket'
                                        : (status.hasPriorOrderBelowMin
                                            ? '1st order under ₹30'
                                            : 'Next open spot'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 18),
                        _TicketTapeRow(status: status),
                        const SizedBox(height: 8),
                        Text(
                          'Participant names are kept private.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.inkMuted,
                          ),
                        ),

                        const SizedBox(height: 26),
                        Divider(height: 1, color: c.border),
                        const SizedBox(height: 22),

                        // How it works (01 / 02 / 03 editorial rows)
                        Text(
                          'HOW IT WORKS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3,
                            color: c.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _EditorialStep(
                          numLabel: '01',
                          done: isLoggedIn,
                          title: 'Sign in with your mobile number',
                          sub: isLoggedIn
                              ? 'Account ready.'
                              : 'Takes 20 seconds with SMS OTP.',
                        ),
                        _EditorialStep(
                          numLabel: '02',
                          done: status.isRegistered,
                          title: 'Place your first order of ₹30+',
                          sub: status.isRegistered
                              ? 'Confirmed on order ${status.qualifyingOrderCode ?? ''}.'
                              : 'Your ticket number locks automatically.',
                        ),
                        _EditorialStep(
                          numLabel: '03',
                          done: false,
                          title: 'Winner drawn on $drawDay',
                          sub: '₹1,000 sent directly via UPI.',
                        ),

                        const SizedBox(height: 14),
                        Divider(height: 1, color: c.border),
                        const SizedBox(height: 22),

                        // Terms & Conditions — calm fine print
                        Text(
                          'TERMS & CONDITIONS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3,
                            color: c.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const _FinePrint('Valid on a user’s first order on SabkeSath only.'),
                        const _FinePrint('Minimum order value must be ₹30 (before any 1–9p offset).'),
                        _FinePrint('Draw takes place on $drawDay at $drawTime IST.'),
                        const _FinePrint('One winner receives ₹1,000 via UPI.'),
                        const _FinePrint('Cancelled, rejected, or fully refunded orders do not qualify.'),
                        const _FinePrint('One entry per student account. Admin accounts are excluded.'),
                        const _FinePrint('Only total count and your own ticket number are shown.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Subtle foil-sparkle burst on ticket tap
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _burstCtrl,
                  builder: (_, _) {
                    if (_burstCtrl.value <= 0 || _burstCtrl.value >= 1) {
                      return const SizedBox.shrink();
                    }
                    return CustomPaint(
                      painter: _SparkBurstPainter(
                        progress: _burstCtrl.value,
                        sparks: _sparks,
                      ),
                    );
                  },
                ),
              ),
            ),

            // Clean bottom CTA
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  MediaQuery.of(context).padding.bottom + 14,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: SabkeButton(
                  label: !isLoggedIn
                      ? 'Sign in to enter'
                      : status.isRegistered
                          ? 'Entered · Ticket #${_serial(status.userTicketNumber!)}'
                          : status.isAdminViewer
                              ? 'Back to shop'
                              : status.hasPriorOrderBelowMin
                                  ? 'Browse catalog'
                                  : 'Order ₹30+ to enter',
                  onPressed: () {
                    if (!isLoggedIn) {
                      ref
                          .read(sabkeProvider.notifier)
                          .setPendingReturnRoute('/lucky-winter');
                      context.push('/login');
                    } else if (status.isRegistered) {
                      _tapPass();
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

/// Real die-cut horizontal raffle pass with side notches, tear line & barcode.
class _PhysicalRafflePass extends StatelessWidget {
  const _PhysicalRafflePass({
    required this.status,
    required this.isLoggedIn,
    required this.drawDay,
    required this.shimmer,
  });

  final LuckyWinterStatus status;
  final bool isLoggedIn;
  final String drawDay;
  final Animation<double> shimmer;

  @override
  Widget build(BuildContext context) {
    final isEntered = status.isRegistered;
    final bg = isEntered ? const Color(0xFFECFDF5) : const Color(0xFFF6F4EE);
    const ink = Color(0xFF111318);
    final accent = isEntered ? const Color(0xFF047857) : const Color(0xFF111318);
    final serialText = isEntered
        ? _serial(status.userTicketNumber!)
        : (status.hasPriorOrderBelowMin
            ? '---'
            : _serial(status.nextTicketPreview));

    return ClipPath(
      clipper: const _HorizontalTicketClipper(notchRadius: 10, splitFraction: 0.67),
      child: Container(
        height: 146,
        color: bg,
        child: Stack(
          children: [
            // Soft diagonal satin light sweep
            Positioned.fill(
              child: AnimatedBuilder(
                animation: shimmer,
                builder: (_, _) {
                  final dx = -1.8 + shimmer.value * 3.6;
                  return FractionallySizedBox(
                    widthFactor: 0.4,
                    alignment: Alignment(dx, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0),
                            Colors.white.withValues(alpha: 0.55),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              children: [
                // Main left section (67%)
                Expanded(
                  flex: 67,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                isEntered
                                    ? 'ENTRY CONFIRMED'
                                    : (status.isAdminViewer
                                        ? 'ADMIN PREVIEW'
                                        : 'SABKESATH RAFFLE'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: accent.withValues(alpha: 0.65),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NO. $serialText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.8,
                                color: accent,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isEntered
                                  ? 'Order ${status.qualifyingOrderCode ?? ''}'
                                  : (status.hasPriorOrderBelowMin
                                      ? 'First order was below ₹30'
                                      : (isLoggedIn
                                          ? 'Unlocks on your ₹30+ first order'
                                          : 'Sign in & order ₹30+ to lock')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: ink.withValues(alpha: 0.56),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 18,
                          width: 140,
                          child: CustomPaint(
                            painter: _BarcodePainter(
                              color: ink.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Perforated vertical tear line
                SizedBox(
                  width: 1.5,
                  height: 112,
                  child: CustomPaint(
                    painter: _VerticalDashedPainter(
                      color: ink.withValues(alpha: 0.22),
                    ),
                  ),
                ),

                // Right stub (33%)
                Expanded(
                  flex: 33,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 16, 14, 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'PRIZE',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3,
                            color: ink.withValues(alpha: 0.45),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '₹1,000',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          drawDay.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 8.8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: ink.withValues(alpha: 0.5),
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
    );
  }
}

class _MinimalCountdown extends StatelessWidget {
  const _MinimalCountdown({required this.remaining});
  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final safe = remaining.isNegative ? Duration.zero : remaining;
    final d = safe.inDays.toString().padLeft(2, '0');
    final h = safe.inHours.remainder(24).toString().padLeft(2, '0');
    final m = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = safe.inSeconds.remainder(60).toString().padLeft(2, '0');

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          remaining.isNegative ? 'DRAW LIVE' : 'DRAW IN',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: Colors.white.withValues(alpha: 0.46),
          ),
        ),
        Text(
          '${d}d  ·  ${h}h  ·  ${m}m  ·  ${s}s',
          style: SabkeTheme.mono(
            context,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ),
      ],
    );
  }
}

/// Sleek horizontal anonymous numbered tape — zero names, zero lock icon clutter.
class _TicketTapeRow extends StatelessWidget {
  const _TicketTapeRow({required this.status});
  final LuckyWinterStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = status.totalRegistered;
    final mine = status.userTicketNumber;
    final nextSpot = status.nextTicketPreview;

    final nums = <int>{};
    if (total <= 10) {
      for (var i = 1; i <= math.max(5, total + 1); i++) {
        nums.add(i);
      }
    } else {
      for (var i = 1; i <= 3; i++) {
        nums.add(i);
      }
      if (mine != null) {
        for (var i = mine - 1; i <= mine + 1; i++) {
          if (i >= 1 && i <= total) nums.add(i);
        }
      }
      nums.addAll([total - 1, total, nextSpot]);
    }
    final ordered = nums.toList()..sort();

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: ordered.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final n = ordered[i];
          final isMine = mine == n;
          final isNext = !status.isRegistered &&
              !status.hasPriorOrderBelowMin &&
              n == nextSpot;
          final taken = n <= total && !isMine;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isMine
                  ? c.brand
                  : isNext
                      ? c.ink
                      : taken
                          ? c.surfaceSunken
                          : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isMine
                    ? c.brand
                    : isNext
                        ? c.ink
                        : c.border,
              ),
            ),
            child: Text(
              isMine
                  ? '#${_serial(n)} YOU'
                  : isNext
                      ? '#${_serial(n)} NEXT'
                      : '#${_serial(n)}',
              style: SabkeTheme.mono(
                context,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: (isMine || isNext)
                    ? (isMine ? Colors.white : c.surface)
                    : (taken ? c.inkSecondary : c.inkMuted),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EditorialStep extends StatelessWidget {
  const _EditorialStep({
    required this.numLabel,
    required this.done,
    required this.title,
    required this.sub,
  });

  final String numLabel;
  final bool done;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: done
                ? Icon(Icons.check_circle_rounded, size: 18, color: c.brand)
                : Text(
                    numLabel,
                    style: SabkeTheme.mono(
                      context,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.inkMuted,
                    ),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: done ? c.brand : c.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FinePrint extends StatelessWidget {
  const _FinePrint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        '–  $text',
        style: TextStyle(
          fontSize: 12.2,
          height: 1.38,
          color: context.colors.inkSecondary,
        ),
      ),
    );
  }
}

// ============================================================================
// TICKET CLIPPERS & MINIMAL PAINTERS
// ============================================================================

class _StubClipper extends CustomClipper<Path> {
  const _StubClipper({required this.notchRadius, required this.notchFraction});
  final double notchRadius;
  final double notchFraction;

  @override
  Path getClip(Size size) {
    final r = notchRadius;
    final y = size.height * notchFraction;
    final outer = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(10),
      ));
    final cutouts = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: r))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: r));
    return Path.combine(PathOperation.difference, outer, cutouts);
  }

  @override
  bool shouldReclip(_StubClipper old) => false;
}

class _HorizontalTicketClipper extends CustomClipper<Path> {
  const _HorizontalTicketClipper({
    required this.notchRadius,
    required this.splitFraction,
  });

  final double notchRadius;
  final double splitFraction;

  @override
  Path getClip(Size size) {
    final r = notchRadius;
    final x = size.width * splitFraction;
    final outer = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(14),
      ));
    final cutouts = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: r))
      ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: r));
    return Path.combine(PathOperation.difference, outer, cutouts);
  }

  @override
  bool shouldReclip(_HorizontalTicketClipper old) => false;
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
      x += 7;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) => false;
}

class _VerticalDashedPainter extends CustomPainter {
  _VerticalDashedPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    double y = 0;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 4), paint);
      y += 8;
    }
  }

  @override
  bool shouldRepaint(_VerticalDashedPainter old) => false;
}

class _BarcodePainter extends CustomPainter {
  _BarcodePainter({required this.color});
  final Color color;

  static const _widths = [
    2.0, 1.0, 3.0, 1.0, 1.5, 2.5, 1.0, 2.0, 1.0, 3.0, 1.5, 1.0, 2.0, 2.5, 1.0,
    1.5, 3.0, 1.0, 2.0, 1.0, 2.5, 1.5, 1.0, 2.0,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    double x = 0;
    var i = 0;
    while (x < size.width - 2) {
      final w = _widths[i % _widths.length];
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      }
      x += w + 1.4;
      i++;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter old) => false;
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.r,
    required this.speed,
    required this.phase,
    required this.alpha,
  });

  final double x;
  final double y;
  final double r;
  final double speed;
  final double phase;
  final double alpha;
}

class _SubtleSnowPainter extends CustomPainter {
  _SubtleSnowPainter({required this.progress, required this.flakes});
  final double progress;
  final List<_Flake> flakes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final f in flakes) {
      final fy = ((f.y + progress * f.speed) % 1.0) * size.height;
      final fx = f.x * size.width + math.sin(progress * math.pi * 2 + f.phase) * 8;
      paint.color = Colors.white.withValues(alpha: f.alpha);
      canvas.drawCircle(Offset(fx, fy), f.r, paint);
    }
  }

  @override
  bool shouldRepaint(_SubtleSnowPainter old) => old.progress != progress;
}

class _SparkDot {
  const _SparkDot({
    required this.angle,
    required this.speed,
    required this.radius,
    required this.color,
  });

  final double angle;
  final double speed;
  final double radius;
  final Color color;
}

class _SparkBurstPainter extends CustomPainter {
  _SparkBurstPainter({required this.progress, required this.sparks});
  final double progress;
  final List<_SparkDot> sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.30);
    final t = progress;
    final ease = 1 - math.pow(1 - t, 3).toDouble();
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final s in sparks) {
      final dx = math.cos(s.angle) * s.speed * ease;
      final dy = math.sin(s.angle) * s.speed * ease + 90 * t * t;
      paint.color = s.color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(origin.dx + dx, origin.dy + dy), s.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SparkBurstPainter old) => old.progress != progress;
}
