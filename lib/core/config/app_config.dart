import 'package:flutter/foundation.dart';

/// Environment configuration injected via `--dart-define`.
///
/// If [supabaseUrl] and [supabaseAnonKey] are not provided, the app runs in
/// interactive local Demo Mode (clearly badged) with all 68 SabkeSath SKUs,
/// live IST countdowns, real UPI QR generation (`8920221807@superyes`), and
/// full Student + Admin flows so you can test every screen and animation
/// immediately before linking Supabase Cloud.
class AppConfig {
  const AppConfig._();

  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'SabkeSath',
  );

  static const String defaultUpiId = String.fromEnvironment(
    'MERCHANT_UPI_ID',
    defaultValue: '8920221807@superyes',
  );

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isDemoMode => !isSupabaseConfigured;

  static bool get isWebMobileLayout => kIsWeb;
}
