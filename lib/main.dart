import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/offline_gate.dart';
import 'features/student/promo_popups.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Graceful global error handling & clean fallback card instead of red crash screen.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught error: $error');
    return true;
  };
  ErrorWidget.builder = (details) => Material(
        color: const Color(0xFFF4F5F7),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, color: Color(0xFF0C831F), size: 30),
                  SizedBox(height: 10),
                  Text(
                    'Something went wrong here',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Pull to refresh or reopen the screen.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  // Lock orientation to portrait across phones and tablets.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);

  // Initialize local OS notification channels (safe no-op on Web).
  await NotificationService.instance.init();

  // Preload SharedPreferences once so cached profile hydrates synchronously on
  // frame 1 (zero login flash / zero re-login on app restart).
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {}

  // Initialize Supabase only when real project credentials are supplied.
  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const SabkeSathApp(),
    ),
  );
}

class SabkeSathApp extends ConsumerWidget {
  const SabkeSathApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(sabkeProvider.select((s) => s.themeMode));

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: SabkeTheme.light(),
      darkTheme: SabkeTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => OfflineGate(
        child: FreeCokeUnlockWatcher(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
