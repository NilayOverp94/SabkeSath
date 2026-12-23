import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight local funnel & diagnostic event tracker.
/// Stores aggregate counts on-device (viewable in Admin → Manage → Funnel Metrics)
/// and avoids adding heavy third-party SDK bloat to the APK.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  static const _prefKey = 'sabkesath_analytics_counts_v1';
  Map<String, int> _counts = {};
  SharedPreferences? _prefs;

  void attachPrefs(SharedPreferences? prefs) {
    _prefs = prefs;
    final raw = prefs?.getString(_prefKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _counts = {
        for (final e in decoded.entries)
          if (e.value is num) e.key: (e.value as num).toInt(),
      };
    } catch (_) {}
  }

  Map<String, int> get counts => Map.unmodifiable(_counts);

  Future<void> track(String eventName) async {
    _counts[eventName] = (_counts[eventName] ?? 0) + 1;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(_prefKey, jsonEncode(_counts));
    } catch (_) {}
  }
}
