import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;
import '../config/app_config.dart';

/// Checks real browser connectivity + lightweight Supabase health ping on Web.
Future<bool> hasInternetConnection() async {
  if (!web.window.navigator.onLine) return false;
  if (!AppConfig.isSupabaseConfigured) return true;
  try {
    final uri = Uri.parse('${AppConfig.supabaseUrl}/auth/v1/health');
    final res = await http.get(
      uri,
      headers: {'apikey': AppConfig.supabaseAnonKey},
    ).timeout(const Duration(seconds: 4));
    return res.statusCode >= 200 && res.statusCode < 500;
  } catch (_) {
    return false;
  }
}
