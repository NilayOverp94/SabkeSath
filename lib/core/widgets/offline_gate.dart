import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../config/app_config.dart';
import '../motion/app_motion.dart';
import '../theme/app_tokens.dart';
import '../utils/network_check.dart';
import 'sabke_widgets.dart';

/// Blocks app startup until an active internet connection is confirmed.
///
/// Auto-retries every 5 seconds while offline so the app smoothly opens the
/// moment hostel Wi-Fi or mobile data reconnects.
class OfflineGate extends StatefulWidget {
  const OfflineGate({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<OfflineGate> createState() => _OfflineGateState();
}

class _OfflineGateState extends State<OfflineGate> {
  bool _checking = true;
  bool _online = false;
  Timer? _autoRetry;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled || AppConfig.isDemoMode) {
      _checking = false;
      _online = true;
    } else {
      _checkConnection();
    }
  }

  @override
  void dispose() {
    _autoRetry?.cancel();
    super.dispose();
  }

  Future<void> _checkConnection({bool fromButton = false}) async {
    if (fromButton) {
      HapticFeedback.lightImpact();
    }
    if (mounted) {
      setState(() => _checking = true);
    }
    final ok = await hasInternetConnection();
    if (!mounted) return;
    setState(() {
      _online = ok;
      _checking = false;
    });
    if (ok) {
      _autoRetry?.cancel();
      _autoRetry = null;
    } else {
      _autoRetry ??= Timer.periodic(
        const Duration(seconds: 5),
        (_) {
          if (mounted && !_online && !_checking) {
            _checkConnection();
          }
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_online) return widget.child;

    final c = context.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: AppMotion.easeOutExpo,
                child: _checking && _autoRetry == null
                    ? _CheckingView(key: const ValueKey('checking'), c: c)
                    : _OfflineView(
                        key: const ValueKey('offline'),
                        checking: _checking,
                        onRetry: () => _checkConnection(fromButton: true),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckingView extends StatelessWidget {
  const _CheckingView({super.key, required this.c});
  final SabkeColors c;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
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
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 112,
          child: LinearProgressIndicator(
            minHeight: 3.5,
            backgroundColor: c.border,
            color: c.brand,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ],
    );
  }
}

class _OfflineView extends StatelessWidget {
  const _OfflineView({
    super.key,
    required this.checking,
    required this.onRetry,
  });

  final bool checking;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SabkeCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: c.dangerSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.wifi_off_rounded,
              size: 28,
              color: c.danger,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No internet connection',
            textAlign: TextAlign.center,
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'SabkeSath needs an active connection for live drop slots, stock availability, and UPI orders.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 20),
          SabkeButton(
            label: checking ? 'Checking...' : 'Try Again',
            icon: Icons.refresh_rounded,
            loading: checking,
            onPressed: checking ? null : onRetry,
          ),
          const SizedBox(height: 10),
          Text(
            'Checking automatically every 5 seconds',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: c.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
