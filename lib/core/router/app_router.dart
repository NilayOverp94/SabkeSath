import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../motion/app_motion.dart';
import '../state/app_state.dart';
import '../theme/app_tokens.dart';
import '../../features/admin/admin_console.dart';
import '../../features/student/catalog_screen.dart';
import '../../features/student/checkout_screen.dart';
import '../../features/student/home_screen.dart';
import '../../features/student/orders_and_profile.dart';
import '../../features/student/student_shell.dart';

/// Bridges Riverpod auth/session state into GoRouter's `refreshListenable`
/// so persisted Supabase sessions restore directly to `/home` without ever
/// flashing or forcing `/login` again on app restart.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen<SabkeState>(sabkeProvider, (prev, next) {
      if (prev?.isInitializing != next.isInitializing ||
          prev?.profile?.id != next.profile?.id ||
          prev?.profile?.role != next.profile?.role ||
          prev?.isAdminViewMode != next.isAdminViewMode ||
          prev?.isOnboarded != next.isOnboarded) {
        notifyListeners();
      }
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final rootKey = GlobalKey<NavigatorState>();
  final refreshNotifier = _AuthRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/home',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final appState = ref.read(sabkeProvider);
      final loc = state.matchedLocation;

      // Wait calmly on splash ONLY while restoring an existing saved session
      if (appState.isInitializing) {
        return loc == '/splash' ? null : '/splash';
      }

      // Guest-first browsing: unauthenticated users land directly on `/home`!
      // Only `/admin` is strictly locked; `/login` & `/onboarding` remain optional
      // until the user chooses to sign in or place an order.
      if (appState.profile == null) {
        if (loc == '/splash' ||
            loc.startsWith('/admin') ||
            loc == '/onboarding' ||
            loc == '/verify-phone') {
          return '/home';
        }
        return null;
      }

      // Signed-in user who hasn't completed hostel details yet
      if (!appState.isOnboarded) {
        return loc == '/onboarding' ? null : '/onboarding';
      }

      // Allow signed-in users to complete optional/prompted SMS OTP verification
      if (loc == '/verify-phone') {
        return null;
      }

      // Signed-in & onboarded users leaving splash/login/onboarding go to their pending route or cockpit
      if (loc == '/splash' || loc == '/login' || loc == '/onboarding') {
        if (appState.pendingReturnRoute != null) {
          return appState.pendingReturnRoute;
        }
        return (appState.profile!.isAdmin && appState.isAdminViewMode)
            ? '/admin'
            : '/home';
      }

      if (loc.startsWith('/admin') && !appState.profile!.isAdmin) {
        return '/home';
      }
      if (appState.profile!.isAdmin &&
          appState.isAdminViewMode &&
          !loc.startsWith('/admin')) {
        return '/admin';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const _SplashScreen(),
          beginOffset: Offset.zero,
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const LoginScreen(),
          beginOffset: const Offset(0, 0.03),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const OnboardingScreen(),
          beginOffset: const Offset(0, 0.03),
        ),
      ),
      GoRoute(
        path: '/verify-phone',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const PhoneVerifyScreen(),
          beginOffset: const Offset(0, 0.03),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => StudentShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (context, state) => AppMotion.page(
                  state: state,
                  child: const HomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                pageBuilder: (context, state) => AppMotion.page(
                  state: state,
                  child: CatalogScreen(
                    initialCategory: state.uri.queryParameters['cat'],
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                pageBuilder: (context, state) => AppMotion.page(
                  state: state,
                  child: const OrdersScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const ProfileScreen(),
          beginOffset: const Offset(0.05, 0),
        ),
      ),
      GoRoute(
        path: '/checkout',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const CheckoutScreen(),
          beginOffset: const Offset(0, 0.05),
        ),
      ),
      GoRoute(
        path: '/admin',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const AdminConsoleScreen(),
          beginOffset: const Offset(0.05, 0),
        ),
      ),
    ],
  );
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Center(
        child: Column(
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
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Text('SabkeSath', style: context.text.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              width: 110,
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: c.border,
                color: c.brand,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
