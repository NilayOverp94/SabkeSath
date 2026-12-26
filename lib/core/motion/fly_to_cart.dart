import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../theme/app_tokens.dart';
import 'app_motion.dart';

/// Inherited accessor allowing any product `+` button to launch a smooth
/// fly-to-cart thumbnail arc straight into the floating emerald Cart Pill.
class FlyToCartScope extends InheritedWidget {
  const FlyToCartScope({
    super.key,
    required this.launch,
    required super.child,
  });

  final void Function({
    required BuildContext fromContext,
    required Product product,
  }) launch;

  static FlyToCartScope? of(BuildContext context) {
    return context.getInheritedWidgetOfExactType<FlyToCartScope>();
  }

  @override
  bool updateShouldNotify(covariant FlyToCartScope oldWidget) =>
      oldWidget.launch != launch;
}

/// Overlay host mounted around `StudentShell` so flying product thumbnails
/// travel seamlessly across tabs directly into [targetKey].
class FlyToCartHost extends StatefulWidget {
  const FlyToCartHost({
    super.key,
    required this.targetKey,
    required this.child,
    this.onArrive,
  });

  final GlobalKey targetKey;
  final VoidCallback? onArrive;
  final Widget child;

  @override
  State<FlyToCartHost> createState() => _FlyToCartHostState();
}

class _FlyToCartHostState extends State<FlyToCartHost> {
  final _hostKey = GlobalKey();
  final List<_FlyingItem> _active = [];
  int _seq = 0;

  String? _resolveImageUrl(Product product) {
    final path = product.imagePath?.trim();
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = AppConfig.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
    if (base.isEmpty) return null;
    return '$base/storage/v1/object/public/product-images/$path';
  }

  void _launch({
    required BuildContext fromContext,
    required Product product,
  }) {
    if (AppMotion.reduced(context)) return;

    final hostBox = _hostKey.currentContext?.findRenderObject() as RenderBox?;
    final fromBox = fromContext.findRenderObject() as RenderBox?;
    if (hostBox == null ||
        fromBox == null ||
        !hostBox.attached ||
        !fromBox.attached ||
        !hostBox.hasSize ||
        !fromBox.hasSize) {
      return;
    }

    final startGlobal =
        fromBox.localToGlobal(fromBox.size.center(Offset.zero));
    final start = hostBox.globalToLocal(startGlobal);

    final targetBox =
        widget.targetKey.currentContext?.findRenderObject() as RenderBox?;
    final end = targetBox != null && targetBox.attached && targetBox.hasSize
        ? hostBox.globalToLocal(
            targetBox.localToGlobal(targetBox.size.center(Offset.zero)),
          )
        : Offset(hostBox.size.width * 0.5, hostBox.size.height - 115);

    final id = ++_seq;
    setState(() {
      _active.add(
        _FlyingItem(
          id: id,
          start: start,
          end: end,
          imageUrl: _resolveImageUrl(product),
        ),
      );
    });
  }

  void _complete(int id) {
    if (!mounted) return;
    setState(() => _active.removeWhere((e) => e.id == id));
    widget.onArrive?.call();
  }

  @override
  Widget build(BuildContext context) {
    return FlyToCartScope(
      launch: _launch,
      child: Stack(
        key: _hostKey,
        children: [
          widget.child,
          for (final item in _active)
            _FlyingArcToken(
              key: ValueKey(item.id),
              item: item,
              onDone: () => _complete(item.id),
            ),
        ],
      ),
    );
  }
}

class _FlyingItem {
  const _FlyingItem({
    required this.id,
    required this.start,
    required this.end,
    required this.imageUrl,
  });

  final int id;
  final Offset start;
  final Offset end;
  final String? imageUrl;
}

class _FlyingArcToken extends StatefulWidget {
  const _FlyingArcToken({
    super.key,
    required this.item,
    required this.onDone,
  });

  final _FlyingItem item;
  final VoidCallback onDone;

  @override
  State<_FlyingArcToken> createState() => _FlyingArcTokenState();
}

class _FlyingArcTokenState extends State<_FlyingArcToken>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _curved = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeInOutCubic,
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onDone();
      }
    });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p0 = widget.item.start;
    final p2 = widget.item.end;
    // Elevated quadratic Bézier arc control point (sweeps crisply upward first)
    final lift = math.max(90.0, (p2.dy - p0.dy).abs() * 0.35);
    final p1 = Offset((p0.dx + p2.dx) * 0.5, math.min(p0.dy, p2.dy) - lift);

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _curved,
          builder: (_, child) {
            final t = _curved.value;
            final u = 1 - t;
            final pos = Offset(
              u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
              u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
            );
            final scale = t < 0.28
                ? 0.85 + (t / 0.28) * 0.32
                : 1.17 - ((t - 0.28) / 0.72) * 0.72;
            final opacity = t > 0.82 ? ((1 - t) / 0.18).clamp(0.0, 1.0) : 1.0;

            return Align(
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: Offset(pos.dx - 21, pos.dy - 21),
                child: Opacity(
                  opacity: opacity,
                  child: Transform.rotate(
                    angle: t * 0.45,
                    child: Transform.scale(scale: scale, child: child),
                  ),
                ),
              ),
            );
          },
          child: Container(
            width: 42,
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: c.brand, width: 2),
              boxShadow: [
                BoxShadow(
                  color: c.brand.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: widget.item.imageUrl != null
                  ? CachedNetworkImage(
                      imageUrl: widget.item.imageUrl!,
                      memCacheWidth: 96,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => Icon(
                        Icons.shopping_bag_rounded,
                        size: 18,
                        color: c.brand,
                      ),
                    )
                  : Icon(
                      Icons.shopping_bag_rounded,
                      size: 18,
                      color: c.brand,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
