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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
