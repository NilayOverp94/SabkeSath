import 'package:flutter/foundation.dart';

/// Environment configuration injected via `--dart-define`.
///
/// The merchant UPI ID is NEVER stored in client source code or APKs — it lives
/// strictly in Supabase `public.app_secrets` (admin-only RLS) and is returned
/// only at active payment time via the `create_checkout_intent` RPC.
class AppConfig {
  const AppConfig._();

  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'SabkeSath',
  );

  /// Semantic version matched against GitHub Releases for in-app update banner.
  static const String appVersion = '1.17.0';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Feature flag to re-enable Google OAuth login later in 1 line.
  static const bool enableGoogleAuth = false;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isDemoMode => !isSupabaseConfigured;

  static bool get isWebMobileLayout => kIsWeb;
}
