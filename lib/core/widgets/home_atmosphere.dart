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
  festiveGlow('festiveGlow', 'Festive Glow', Icons.flare_rounded),
  matchNight('matchNight', 'Match Night', Icons.sports_cricket_rounded),
  summerBreeze('summerBreeze', 'Summer Breeze', Icons.wb_sunny_outlined),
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
  if (ist.month == 12 || ist.month == 1) return SeasonTheme.winterSnow;
  if (ist.month >= 7 && ist.month <= 9) return SeasonTheme.monsoonRain;
  if (ist.month >= 4 && ist.month <= 6) return SeasonTheme.summerBreeze;
  return SeasonTheme.none;
}

/// Atmospheric top header inspired by Blinkit's seasonal skies, built strictly
/// in SabkeSath's clean porcelain / emerald / charcoal / amber palette with
/// high visibility in BOTH light and dark modes.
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
    return effective == SeasonTheme.examNight ||
        effective == SeasonTheme.matchNight ||
        mood == HomeMood.midnight;
  }

  /// Concise seasonal pill label + icon for the header status chip.
  static (String, IconData) badgeFor(SeasonTheme season) {
    final effective = resolveEffectiveSeason(season);
    final mood = currentIstMood();
    return switch (effective) {
      SeasonTheme.winterSnow => ('Winter Drop', Icons.ac_unit_rounded),
      SeasonTheme.monsoonRain => ('Monsoon Run', Icons.water_drop_outlined),
      SeasonTheme.examNight => ('Exam Week', Icons.local_cafe_outlined),
      SeasonTheme.festiveGlow => ('Festive Drop', Icons.flare_rounded),
      SeasonTheme.matchNight => ('Match Night', Icons.sports_cricket_rounded),
      SeasonTheme.summerBreeze => ('Summer Cool', Icons.wb_sunny_outlined),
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
      duration: const Duration(seconds: 16),
    )..repeat();

    final rng = math.Random(42);
    _particles = List.generate(
      42,
      (i) => _Particle(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 1.8 + rng.nextDouble() * 3.4,
        speed: 0.4 + rng.nextDouble() * 0.9,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: 0.42 + rng.nextDouble() * 0.50,
        kind: i % 4,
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
          // Crisp 60fps ambient particle canvas (tuned for high light-mode contrast)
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
          // Main header content with comfortable breathing room on web/mobile
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              topPad < 12 ? 14 : topPad + 10,
              16,
              24,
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
        SeasonTheme.winterSnow => (const Color(0xFF142A3D), canvas),
        SeasonTheme.monsoonRain => (const Color(0xFF122330), canvas),
        SeasonTheme.examNight => (const Color(0xFF0F172A), canvas),
        SeasonTheme.festiveGlow => (const Color(0xFF2B1A0B), canvas),
        SeasonTheme.matchNight => (const Color(0xFF0A3D17), canvas),
        SeasonTheme.summerBreeze => (const Color(0xFF122B21), canvas),
        _ => (const Color(0xFF131922), canvas),
      };
    }
    if (season == SeasonTheme.examNight || mood == HomeMood.midnight) {
      return (const Color(0xFF0F172A), const Color(0xFF1E293B));
    }
    if (season == SeasonTheme.matchNight) {
      return (const Color(0xFF094E1A), const Color(0xFF0C831F));
    }
    if (season == SeasonTheme.winterSnow) {
      return switch (mood) {
        HomeMood.evening => (const Color(0xFFB5D2EA), const Color(0xFFE7EFF7)),
        _ => (const Color(0xFFAAD3EE), const Color(0xFFD9EDF9)),
      };
    }
    if (season == SeasonTheme.monsoonRain) {
      return (const Color(0xFFB2C8D8), const Color(0xFFDCE7EE));
    }
    if (season == SeasonTheme.festiveGlow) {
      return (const Color(0xFFF9D49B), const Color(0xFFFEEED2));
    }
    if (season == SeasonTheme.summerBreeze) {
      return (const Color(0xFFC5EBD2), const Color(0xFFEAF7EE));
    }
    return switch (mood) {
      HomeMood.evening => (const Color(0xFFF7D6B5), const Color(0xFFFCEEE0)),
      _ => (const Color(0xFFD4ECDC), const Color(0xFFEEF7F1)),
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
    required this.kind,
  });

  final double x;
  final double y;
  final double radius;
  final double speed;
  final double phase;
  final double opacity;
  final int kind;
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

  void _drawStarSnowflake(Canvas canvas, Offset center, double r, Paint paint) {
    canvas.drawLine(Offset(center.dx - r, center.dy), Offset(center.dx + r, center.dy), paint);
    canvas.drawLine(Offset(center.dx, center.dy - r), Offset(center.dx, center.dy + r), paint);
    final d = r * 0.72;
    canvas.drawLine(Offset(center.dx - d, center.dy - d), Offset(center.dx + d, center.dy + d), paint);
    canvas.drawLine(Offset(center.dx - d, center.dy + d), Offset(center.dx + d, center.dy - d), paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final t = progress * math.pi * 2;

    // Soft ambient corner glow tailored to the active theme
    final glowColor = switch (season) {
      SeasonTheme.festiveGlow =>
        const Color(0xFFEA580C).withValues(alpha: darkSky ? 0.24 : 0.20),
      SeasonTheme.matchNight =>
        const Color(0xFFFFFFFF).withValues(alpha: 0.22),
      SeasonTheme.summerBreeze =>
        const Color(0xFFF59E0B).withValues(alpha: darkSky ? 0.14 : 0.22),
      _ => darkSky
          ? const Color(0xFFE2E8F0).withValues(alpha: 0.15)
          : (mood == HomeMood.evening
              ? const Color(0xFFEA580C).withValues(alpha: 0.16)
              : const Color(0xFFFFFFFF).withValues(alpha: 0.65)),
    };
    final glowCenter = Offset(size.width * 0.85, size.height * 0.14);
    final glowRadius = size.width * 0.38;
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [glowColor, glowColor.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    if (season == SeasonTheme.winterSnow) {
      for (final p in particles) {
        final yFrac = (p.y + progress * p.speed * 2.0) % 1.0;
        final drift = math.sin(t * 2 + p.phase) * 0.028;
        final xFrac = (p.x + drift).clamp(0.0, 1.0);
        final pos = Offset(xFrac * size.width, yFrac * size.height);

        if (p.kind == 0) {
          // Crisp star crystal snowflake
          final starPaint = Paint()
            ..color = (darkSky ? Colors.white : const Color(0xFFFFFFFF))
                .withValues(alpha: math.min(0.95, p.opacity + 0.18))
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round;
          if (!darkSky) {
            _drawStarSnowflake(
              canvas,
              pos,
              p.radius * 1.45,
              Paint()
                ..color = const Color(0xFF3B82B6).withValues(alpha: 0.22)
                ..strokeWidth = 2.6
                ..strokeCap = StrokeCap.round,
            );
          }
          _drawStarSnowflake(canvas, pos, p.radius * 1.45, starPaint);
        } else {
          // Subtle blue rim halo in light mode so snow pops cleanly against sky
          if (!darkSky) {
            canvas.drawCircle(
              pos,
              p.radius + 0.8,
              Paint()..color = const Color(0xFF3B82B6).withValues(alpha: 0.14),
            );
          }
          canvas.drawCircle(
            pos,
            p.radius,
            Paint()
              ..color = Colors.white.withValues(
                alpha: darkSky
                    ? p.opacity * 0.78
                    : math.min(0.98, p.opacity + 0.22),
              ),
          );
        }
      }
      return;
    }

    if (season == SeasonTheme.monsoonRain) {
      final paint = Paint()..strokeCap = StrokeCap.round;
      for (final p in particles) {
        final yFrac = (p.y + progress * p.speed * 5.0) % 1.0;
        final xFrac = (p.x - progress * p.speed * 1.15) % 1.0;
        final start = Offset(
          (xFrac < 0 ? xFrac + 1 : xFrac) * size.width,
          yFrac * size.height,
        );
        paint
          ..strokeWidth = p.kind == 0 ? 1.8 : 1.35
          ..color = (darkSky
                  ? const Color(0xFFBAE6FD)
                  : const Color(0xFF1E3A5F))
              .withValues(alpha: p.opacity * (darkSky ? 0.45 : 0.42));
        canvas.drawLine(start, start + Offset(-5.5, p.kind == 0 ? 20 : 14), paint);
      }
      return;
    }

    if (season == SeasonTheme.festiveGlow) {
      // Rising warm diya sparks / floating amber lanterns
      for (final p in particles) {
        final yFrac = (1.0 - ((p.y + progress * p.speed * 1.6) % 1.0));
        final sway = math.sin(t * 2 + p.phase) * 0.025;
        final pos = Offset(
          ((p.x + sway).clamp(0.0, 1.0)) * size.width,
          yFrac * size.height,
        );
        final pulse = 0.65 + 0.35 * math.sin(t * 4 + p.phase);
        final baseColor = p.kind == 0
            ? const Color(0xFFEA580C)
            : const Color(0xFFD97706);
        // Warm outer halo
        canvas.drawCircle(
          pos,
          p.radius * 2.1,
          Paint()..color = baseColor.withValues(alpha: p.opacity * pulse * 0.22),
        );
        // Crisp inner spark core
        canvas.drawCircle(
          pos,
          p.radius * 0.85,
          Paint()
            ..color = (darkSky ? const Color(0xFFFDE68A) : baseColor)
                .withValues(alpha: math.min(0.95, p.opacity * pulse + 0.2)),
        );
      }
      return;
    }

    if (season == SeasonTheme.matchNight) {
      // Sweeping stadium floodlight cones from top corners
      final beamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      final sway = math.sin(t) * 28;
      final leftBeam = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * 0.12, 0)
        ..lineTo(size.width * 0.56 + sway, size.height)
        ..lineTo(size.width * 0.22 + sway, size.height)
        ..close();
      canvas.drawPath(leftBeam, beamPaint);

      // Floating stadium confetti specks (crisp white + emerald gold)
      for (final p in particles) {
        final yFrac = (p.y + progress * p.speed * 1.8) % 1.0;
        final drift = math.sin(t * 3 + p.phase) * 0.03;
        final pos = Offset(
          ((p.x + drift).clamp(0.0, 1.0)) * size.width,
          yFrac * size.height,
        );
        final color = p.kind == 0
            ? const Color(0xFFFDE047)
            : (p.kind == 1 ? const Color(0xFFEA580C) : Colors.white);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(t * 2 + p.phase);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.radius * 2.1, height: p.radius * 1.1),
            const Radius.circular(1.5),
          ),
          Paint()..color = color.withValues(alpha: p.opacity * 0.85),
        );
        canvas.restore();
      }
      return;
    }

    if (season == SeasonTheme.summerBreeze) {
      // Soft diagonal sunbeams + floating warm bokeh motes
      final rayPaint = Paint()
        ..color = (darkSky ? const Color(0xFF4ADE80) : const Color(0xFFF59E0B))
            .withValues(alpha: darkSky ? 0.06 : 0.11);
      final ray = Path()
        ..moveTo(size.width * 0.65, 0)
        ..lineTo(size.width * 0.92, 0)
        ..lineTo(size.width * 0.42, size.height)
        ..lineTo(size.width * 0.18, size.height)
        ..close();
      canvas.drawPath(ray, rayPaint);

      for (final p in particles) {
        final yFrac = (p.y - progress * p.speed * 0.7) % 1.0;
        final xFrac = (p.x + math.sin(t + p.phase) * 0.025).clamp(0.0, 1.0);
        final pos = Offset(
          xFrac * size.width,
          (yFrac < 0 ? yFrac + 1 : yFrac) * size.height,
        );
        final color = p.kind.isEven
            ? const Color(0xFFF59E0B)
            : const Color(0xFF0C831F);
        canvas.drawCircle(
          pos,
          p.radius * 1.35,
          Paint()..color = color.withValues(alpha: p.opacity * (darkSky ? 0.24 : 0.28)),
        );
      }
      return;
    }

    if (season == SeasonTheme.examNight || darkSky) {
      // Bright twinkling stars + subtle crescent moon accent
      final moonCenter = Offset(size.width * 0.84, size.height * 0.26);
      canvas.drawCircle(
        moonCenter,
        14,
        Paint()..color = const Color(0xFFF8FAFC).withValues(alpha: 0.72),
      );
      canvas.drawCircle(
        moonCenter + const Offset(5, -3),
        12,
        Paint()..color = const Color(0xFF131D30).withValues(alpha: 0.92),
      );

      for (final p in particles) {
        final twinkle = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 3.5 + p.phase));
        final pos = Offset(p.x * size.width, p.y * size.height * 0.88);
        canvas.drawCircle(
          pos,
          p.radius * 0.72,
          Paint()..color = Colors.white.withValues(alpha: p.opacity * twinkle * 0.88),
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
