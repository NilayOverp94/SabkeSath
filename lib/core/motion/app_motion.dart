import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// SabkeSath Framer-quality spring & deceleration physics toolkit.
///
/// Every transition, press, toggle, counter, and list collapse shares these
/// tuned physics and automatically respects `MediaQuery.disableAnimations`.
class AppMotion {
  const AppMotion._();

  /// Crisp snap for buttons, pills, steppers & tab indicators.
  static const SpringDescription springSnappy = SpringDescription(
    mass: 1,
    stiffness: 520,
    damping: 34,
  );

  /// Weighted fluid spring for progress bars, floating cart bars & list shifts.
  static const SpringDescription springFluid = SpringDescription(
    mass: 1,
    stiffness: 280,
    damping: 29,
  );

  /// Calm gentle settle for hero cards & entrance cascades.
  static const SpringDescription springGentle = SpringDescription(
    mass: 1,
    stiffness: 180,
    damping: 24,
  );

  /// Signature Apple/Linear deceleration curve.
  static const Curve easeOutExpo = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve easeInOutCubic = Cubic(0.65, 0.0, 0.35, 1.0);

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 460);

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Smooth directional slide+fade page transition for GoRouter routes.
  static CustomTransitionPage<void> page({
    required GoRouterState state,
    required Widget child,
    Offset beginOffset = const Offset(0.035, 0),
  }) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (reduced(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: easeOutExpo,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: beginOffset,
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}

/// Mechanical press-scale wrapper (`0.97` snap) with optional light haptic.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.965,
    this.enableHaptics = true,
    this.borderRadius,
    this.cursor = SystemMouseCursors.click,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool enableHaptics;
  final BorderRadius? borderRadius;
  final MouseCursor cursor;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (AppMotion.reduced(context)) {
      _ctrl.value = target;
      return;
    }
    _ctrl.animateWith(
      SpringSimulation(AppMotion.springSnappy, _ctrl.value, target, 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return MouseRegion(
      cursor: enabled ? widget.cursor : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _animateTo(widget.scale) : null,
        onTapUp: enabled ? (_) => _animateTo(_hovered ? 1.008 : 1.0) : null,
        onTapCancel: enabled ? () => _animateTo(1.0) : null,
        onTap: enabled
            ? () {
                if (widget.enableHaptics) {
                  HapticFeedback.lightImpact();
                }
                widget.onTap?.call();
              }
            : null,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, child) => Transform.scale(
            scale: _ctrl.value.clamp(0.85, 1.08),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Capped entrance reveal (opacity + subtle upward slide) with spring feel.
class StaggerReveal extends StatefulWidget {
  const StaggerReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.stepMs = 45,
    this.offsetY = 14,
    this.duration = const Duration(milliseconds: 440),
  });

  final Widget child;
  final int index;
  final int stepMs;
  final double offsetY;
  final Duration duration;

  @override
  State<StaggerReveal> createState() => _StaggerRevealState();
}

class _StaggerRevealState extends State<StaggerReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _ctrl, curve: AppMotion.easeOutExpo);
    final delay = Duration(milliseconds: math.min(widget.index, 7) * widget.stepMs);
    if (delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) {
        final v = _anim.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * widget.offsetY),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Framer `layoutId`-style sliding segmented control.
class SlidingSegment<T> extends StatelessWidget {
  const SlidingSegment({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.labelBuilder,
    required this.trackColor,
    required this.thumbColor,
    required this.activeTextColor,
    required this.inactiveTextColor,
    required this.borderColor,
    this.height = 44,
  });

  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelBuilder;
  final Color trackColor;
  final Color thumbColor;
  final Color activeTextColor;
  final Color inactiveTextColor;
  final Color borderColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final activeIdx = math.max(0, options.indexOf(value));
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segWidth = constraints.maxWidth / options.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: AppMotion.reduced(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: AppMotion.easeOutExpo,
                left: activeIdx * segWidth,
                top: 0,
                bottom: 0,
                width: segWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: thumbColor,
                    borderRadius: BorderRadius.circular(8.5),
                    border: Border.all(color: borderColor, width: 0.8),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final option in options)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (option != value) {
                            HapticFeedback.selectionClick();
                            onChanged(option);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            curve: AppMotion.easeOutExpo,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: option == value
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: option == value
                                  ? activeTextColor
                                  : inactiveTextColor,
                            ),
                            child: Text(
                              labelBuilder(option),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Smoothly rolling numeric currency counter (`₹130 -> ₹150`).
class RollingInt extends StatelessWidget {
  const RollingInt({
    super.key,
    required this.value,
    required this.builder,
    this.duration = const Duration(milliseconds: 520),
  });

  final int value;
  final Widget Function(BuildContext, int) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: duration,
      curve: AppMotion.easeOutExpo,
      builder: (context, val, _) => builder(context, val.round()),
    );
  }
}

/// Vertical clipped flip transition for countdown digits (zero horizontal jitter).
class FlipText extends StatelessWidget {
  const FlipText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return Text(text, style: style);
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: AppMotion.easeOutExpo,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) {
          final isIncoming = child.key == ValueKey<String>(text);
          final offset = isIncoming
              ? Tween<Offset>(begin: const Offset(0, 0.55), end: Offset.zero)
              : Tween<Offset>(begin: const Offset(0, -0.55), end: Offset.zero);
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(position: offset.animate(anim), child: child),
          );
        },
        child: Text(text, key: ValueKey<String>(text), style: style),
      ),
    );
  }
}

/// Crisp stroke-drawn checkmark (`CustomPainter`) for copy pills, receipts & buy list.
class AnimatedCheckPath extends StatelessWidget {
  const AnimatedCheckPath({
    super.key,
    required this.checked,
    required this.color,
    this.size = 18,
    this.strokeWidth = 2.2,
  });

  final bool checked;
  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: checked ? 1.0 : 0.0),
      duration: AppMotion.reduced(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: AppMotion.easeOutExpo,
      builder: (_, progress, _) {
        return CustomPaint(
          size: Size.square(size),
          painter: _CheckPainter(
            progress: progress,
            color: color,
            strokeWidth: strokeWidth,
          ),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.01) return;
    final path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.52)
      ..lineTo(size.width * 0.42, size.height * 0.76)
      ..lineTo(size.width * 0.84, size.height * 0.26);

    final metric = path.computeMetrics().first;
    final extracted = metric.extractPath(0, metric.length * progress);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(extracted, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// Calm breathing live dot (no flashy strobe).
class BreathingDot extends StatefulWidget {
  const BreathingDot({
    super.key,
    required this.color,
    this.size = 8,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<BreathingDot> createState() => _BreathingDotState();
}

class _BreathingDotState extends State<BreathingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant BreathingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s * 2.1,
      height: s * 2.1,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.active && !AppMotion.reduced(context))
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) {
                final t = _ctrl.value;
                return Transform.scale(
                  scale: 1.0 + t * 1.15,
                  child: Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: (1 - t) * 0.35),
                    ),
                  ),
                );
              },
            ),
          Container(
            width: s,
            height: s,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Neutral warm-paper loading skeleton (zero cold grey/blue slop).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = 10,
    required this.baseColor,
    required this.highlightColor,
  });

  final double width;
  final double height;
  final double radius;
  final Color baseColor;
  final Color highlightColor;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          color: widget.baseColor,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          color: Color.lerp(widget.baseColor, widget.highlightColor, _ctrl.value),
        ),
      ),
    );
  }
}

/// Triggers a crisp Framer-style spring pop whenever [trigger] changes.
/// Automatically skips scaling when reduced motion is enabled.
class PopOnChange extends StatefulWidget {
  const PopOnChange({
    super.key,
    required this.trigger,
    required this.child,
    this.peakScale = 1.06,
  });

  final Object? trigger;
  final Widget child;
  final double peakScale;

  @override
  State<PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<PopOnChange>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void didUpdateWidget(covariant PopOnChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger != widget.trigger && !AppMotion.reduced(context)) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        final t = _ctrl.value;
        // Fast pop out (0 -> 0.35), smooth settle back (0.35 -> 1.0)
        final factor = t < 0.35
            ? Curves.easeOutCubic.transform(t / 0.35)
            : 1.0 - Curves.easeOutBack.transform((t - 0.35) / 0.65).clamp(0.0, 1.0);
        final scale = 1.0 + (widget.peakScale - 1.0) * factor;
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// Vertically rolling search placeholder prompt (keeps the Home search pill alive).
class CyclingSearchHint extends StatefulWidget {
  const CyclingSearchHint({
    super.key,
    required this.hints,
    required this.style,
    this.interval = const Duration(milliseconds: 2600),
  });

  final List<String> hints;
  final TextStyle style;
  final Duration interval;

  @override
  State<CyclingSearchHint> createState() => _CyclingSearchHintState();
}

class _CyclingSearchHintState extends State<CyclingSearchHint>
    with SingleTickerProviderStateMixin {
  int _idx = 0;
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.interval,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          if (!AppMotion.reduced(context) && widget.hints.length > 1) {
            setState(() => _idx = (_idx + 1) % widget.hints.length);
          }
          _ctrl.forward(from: 0);
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context) || widget.hints.length <= 1) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final text = widget.hints[_idx % widget.hints.length];
    final height = (widget.style.fontSize ?? 13.5) * 1.45;
    return SizedBox(
      height: height,
      child: ClipRect(
        child: AnimatedSwitcher(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 280),
          switchInCurve: AppMotion.easeOutExpo,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            if (reduced) return child;
            final isEntering = child.key == ValueKey(_idx);
            return FadeTransition(
              opacity: isEntering
                  ? CurvedAnimation(
                      parent: anim,
                      curve: const Interval(0.35, 1.0, curve: Curves.easeOut),
                    )
                  : CurvedAnimation(
                      parent: anim,
                      curve: const Interval(0.0, 0.35, curve: Curves.easeIn),
                    ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin:
                      isEntering ? const Offset(0, 0.45) : const Offset(0, -0.45),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            );
          },
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.centerLeft,
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              ?currentChild,
            ],
          ),
          child: Align(
            key: ValueKey(_idx),
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: widget.style,
            ),
          ),
        ),
      ),
    );
  }
}
