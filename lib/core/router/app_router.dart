import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../motion/app_motion.dart';
import '../state/app_state.dart';
import '../../features/admin/admin_console.dart';
import '../../features/student/catalog_screen.dart';
import '../../features/student/checkout_screen.dart';
import '../../features/student/home_screen.dart';
import '../../features/student/orders_and_profile.dart';
import '../../features/student/student_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final rootKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/home',
    redirect: (context, state) {
      final appState = ref.read(sabkeProvider);
      final loc = state.matchedLocation;
      if (appState.profile == null && loc != '/login' && loc != '/onboarding') {
        return '/login';
      }
      if (appState.profile != null && !appState.isOnboarded && loc != '/onboarding') {
        return '/onboarding';
      }
      if (loc.startsWith('/admin') && appState.profile?.isAdmin != true) {
        return '/home';
      }
      return null;
    },
    routes: [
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                pageBuilder: (context, state) => AppMotion.page(
                  state: state,
                  child: const ProfileScreen(),
                ),
              ),
            ],
          ),
        ],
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
