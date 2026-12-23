import 'dart:io';
import '../config/app_config.dart';

/// Verifies real internet reachability (catches captive/dead hostel Wi-Fi
/// where the phone shows Wi-Fi bars but has no upstream internet).
Future<bool> hasInternetConnection() async {
  try {
    final host = AppConfig.isSupabaseConfigured
        ? Uri.parse(AppConfig.supabaseUrl).host
        : 'one.one.one.one';
    final result = await InternetAddress.lookup(host)
        .timeout(const Duration(seconds: 4));
    return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}
