import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../motion/app_motion.dart';
import '../theme/app_tokens.dart';

/// Admin-selectable seasonal atmosphere for the SabkeSath Home header.
enum SeasonTheme {
  auto('auto', 'Auto (Seasonal)', Icons.auto_awesome_rounded),
  winterSnow('winterSnow', 'Winter Snow', Icons.ac_unit_rounded),
  monsoonRain('monsoonRain', 'Monsoon Rain', Icons.grain_rounded),
  examNight('examNight', 'Exam Night', Icons.auto_stories_rounded),
  none('none', 'Minimal', Icons.remove_circle_outline_rounded);

  const SeasonTheme(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  static SeasonTheme fromId(String? id) {
    return SeasonTheme.values.firstWhere(
      (s) => s.id == id,
      orElse: () => SeasonTheme.auto,
    );
  }
}

enum HomeMood { day, evening, midnight }

HomeMood currentIstMood() {
  final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  final hour = ist.hour;
  if (hour >= 6 && hour < 17) return HomeMood.day;
  if (hour >= 17 && hour < 20) return HomeMood.evening;
  return HomeMood.midnight;
}

SeasonTheme resolveEffectiveSeason(SeasonTheme selected) {
  if (selected != SeasonTheme.auto) return selected;
  final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  // Default to cozy winter snow in Dec–Jan, monsoon rain in Jul–Sep,
  // clean minimal otherwise (still paired with dynamic time-of-day sky!).
  if (ist.month == 12 || ist.month == 1) return SeasonTheme.winterSnow;
  if (ist.month >= 7 && ist.month <= 9) return SeasonTheme.monsoonRain;
  return SeasonTheme.none;
}

/// Atmospheric top header inspired by Blinkit's seasonal skies, built strictly
/// in SabkeSath's clean porcelain / emerald / charcoal / amber palette.
class AtmosphericHeader extends StatefulWidget {
  const AtmosphericHeader({
    super.key,
    required this.season,
    required this.child,
  });

  final SeasonTheme season;
  final Widget child;

  /// Whether foreground text inside the header should render light (for dark skies).
  static bool isDarkSky(BuildContext context, SeasonTheme season) {
    if (context.colors.isDark) return true;
    final effective = resolveEffectiveSeason(season);
    final mood = currentIstMood();
    return effective == SeasonTheme.examNight || mood == HomeMood.midnight;
  }

  /// Concise seasonal pill label + icon for the header status chip.
  static (String, IconData) badgeFor(SeasonTheme season) {
    final effective = resolveEffectiveSeason(season);
    final mood = currentIstMood();
    return switch (effective) {
      SeasonTheme.winterSnow => ('Winter Drop', Icons.ac_unit_rounded),
      SeasonTheme.monsoonRain => ('Monsoon Run', Icons.water_drop_outlined),
      SeasonTheme.examNight => ('Exam Week', Icons.local_cafe_outlined),
      _ => switch (mood) {
          HomeMood.day => ('Fresh Drops', Icons.wb_sunny_outlined),
          HomeMood.evening => ('Evening Run', Icons.wb_twilight_rounded),
          HomeMood.midnight => ('Midnight Run', Icons.nights_stay_outlined),
        },
    };
  }

  @override
  State<AtmosphericHeader> createState() => _AtmosphericHeaderState();
}

class _AtmosphericHeaderState extends State<AtmosphericHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    final rng = math.Random(42);
    _particles = List.generate(
      34,
      (i) => _Particle(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 1.4 + rng.nextDouble() * 3.1,
        speed: 0.35 + rng.nextDouble() * 0.85,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: 0.25 + rng.nextDouble() * 0.55,
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduced = AppMotion.reduced(context);
    final effective = resolveEffectiveSeason(widget.season);
    final mood = currentIstMood();
    final darkSky = AtmosphericHeader.isDarkSky(context, widget.season);

    final (topColor, bottomColor) = _paletteFor(
      darkApp: c.isDark,
      mood: mood,
      season: effective,
      canvas: c.canvas,
    );

    final topPad = MediaQuery.of(context).padding.top;

    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [topColor, bottomColor],
                ),
              ),
            ),
          ),
          // Subtle 60fps ambient particle canvas (snow / rain / stars)
          Positioned.fill(
            child: IgnorePointer(
              child: reduced
                  ? CustomPaint(
                      painter: _AtmospherePainter(
                        particles: _particles,
                        progress: 0.25,
                        season: effective,
                        mood: mood,
                        darkSky: darkSky,
                      ),
                    )
                  : AnimatedBuilder(
                      animation: _ctrl,
                      builder: (_, _) => CustomPaint(
                        painter: _AtmospherePainter(
                          particles: _particles,
                          progress: _ctrl.value,
                          season: effective,
                          mood: mood,
                          darkSky: darkSky,
                        ),
                      ),
                    ),
            ),
          ),
          // Main header content
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              topPad < 12 ? 14 : topPad + 10,
              16,
              22,
            ),
            child: widget.child,
          ),
          // Soft curved porcelain lip blending smoothly into the Home canvas
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 16,
            child: CustomPaint(
              painter: _CurvedLipPainter(color: c.canvas),
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color) _paletteFor({
    required bool darkApp,
    required HomeMood mood,
    required SeasonTheme season,
    required Color canvas,
  }) {
    if (darkApp) {
      return switch (season) {
        SeasonTheme.winterSnow => (const Color(0xFF132230), canvas),
        SeasonTheme.monsoonRain => (const Color(0xFF121E28), canvas),
        SeasonTheme.examNight => (const Color(0xFF111827), canvas),
        _ => (const Color(0xFF131922), canvas),
      };
    }
    if (season == SeasonTheme.examNight || mood == HomeMood.midnight) {
      return (const Color(0xFF0F172A), const Color(0xFF1E293B));
    }
    if (season == SeasonTheme.winterSnow) {
      return switch (mood) {
        HomeMood.evening => (const Color(0xFFE7EFF6), const Color(0xFFF3EFEA)),
        _ => (const Color(0xFFD9EEF9), const Color(0xFFEDF6FB)),
      };
    }
    if (season == SeasonTheme.monsoonRain) {
      return (const Color(0xFFDCE7EE), const Color(0xFFECF1F4));
    }
    return switch (mood) {
      HomeMood.evening => (const Color(0xFFFCEBDA), const Color(0xFFF6F1EC)),
      _ => (const Color(0xFFE6F4EA), const Color(0xFFF2F7F4)),
    };
  }
}

class _Particle {
  const _Particle({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.opacity,
  });

  final double x;
  final double y;
  final double radius;
  final double speed;
  final double phase;
  final double opacity;
}

class _AtmospherePainter extends CustomPainter {
  const _AtmospherePainter({
    required this.particles,
    required this.progress,
    required this.season,
    required this.mood,
    required this.darkSky,
  });

  final List<_Particle> particles;
  final double progress;
  final SeasonTheme season;
  final HomeMood mood;
  final bool darkSky;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Subtle moon/sun radial glow tucked cleanly in top-right corner
    final glowColor = darkSky
        ? const Color(0xFFE2E8F0).withValues(alpha: 0.11)
        : (mood == HomeMood.evening
            ? const Color(0xFFEA580C).withValues(alpha: 0.12)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.55));
    final glowCenter = Offset(size.width * 0.86, size.height * 0.18);
    final glowRadius = size.width * 0.34;
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [glowColor, glowColor.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    final t = progress * math.pi * 2;

    if (season == SeasonTheme.winterSnow) {
      for (final p in particles) {
        final yFrac = (p.y + progress * p.speed * 2.0) % 1.0;
        final drift = math.sin(t * 2 + p.phase) * 0.025;
        final xFrac = (p.x + drift).clamp(0.0, 1.0);
        final color = darkSky
            ? Colors.white.withValues(alpha: p.opacity * 0.65)
            : Colors.white.withValues(alpha: math.min(0.95, p.opacity + 0.2));
        canvas.drawCircle(
          Offset(xFrac * size.width, yFrac * size.height),
          p.radius,
          Paint()..color = color,
        );
      }
      return;
    }

    if (season == SeasonTheme.monsoonRain) {
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2;
      for (final p in particles) {
        final yFrac = (p.y + progress * p.speed * 5.0) % 1.0;
        final xFrac = (p.x - progress * p.speed * 1.1) % 1.0;
        final start = Offset(
          (xFrac < 0 ? xFrac + 1 : xFrac) * size.width,
          yFrac * size.height,
        );
        paint.color = (darkSky ? const Color(0xFFBAE6FD) : const Color(0xFF475569))
            .withValues(alpha: p.opacity * 0.28);
        canvas.drawLine(start, start + const Offset(-4.5, 13), paint);
      }
      return;
    }

    if (season == SeasonTheme.examNight || darkSky) {
      for (final p in particles) {
        final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 3 + p.phase));
        canvas.drawCircle(
          Offset(p.x * size.width, p.y * size.height * 0.85),
          p.radius * 0.55,
          Paint()..color = Colors.white.withValues(alpha: p.opacity * twinkle * 0.72),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter old) =>
      old.progress != progress ||
      old.season != season ||
      old.mood != mood ||
      old.darkSky != darkSky;
}

class _CurvedLipPainter extends CustomPainter {
  const _CurvedLipPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.55)
      ..quadraticBezierTo(size.width / 2, -size.height * 0.45, size.width, size.height * 0.55)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CurvedLipPainter old) => old.color != color;
}
