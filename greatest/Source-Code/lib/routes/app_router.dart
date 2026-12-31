import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/add_item/add_item_screen.dart';
import '../screens/camera/camera_capture_screen.dart';
import '../screens/categories/categories_screen.dart';
import '../screens/compression/smart_compression_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/gallery/gallery_optimizer_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/items/items_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/recovery/recovery_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/splash/splash_screen.dart';

/// Provides the application's route configuration.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (BuildContext context, GoRouterState state) {
          return const SplashScreen();
        },
      ),
      GoRoute(
        path: '/onboarding',
        builder: (BuildContext context, GoRouterState state) {
          return const OnboardingScreen();
        },
      ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) {
              return HomeShell(navigationShell: navigationShell);
            },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext context, GoRouterState state) {
                  return const DashboardScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/compression',
                builder: (BuildContext context, GoRouterState state) {
                  return const SmartCompressionScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/camera',
                builder: (BuildContext context, GoRouterState state) {
                  return const CameraCaptureScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/gallery',
                builder: (BuildContext context, GoRouterState state) {
                  return const GalleryOptimizerScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/recovery',
                builder: (BuildContext context, GoRouterState state) {
                  return const RecoveryScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/history',
                builder: (BuildContext context, GoRouterState state) {
                  return const HistoryScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/settings',
                builder: (BuildContext context, GoRouterState state) {
                  return const SettingsScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/items',
                builder: (BuildContext context, GoRouterState state) {
                  return const ItemsScreen();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/categories',
                builder: (BuildContext context, GoRouterState state) {
                  return const CategoriesScreen();
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/add-item',
        builder: (BuildContext context, GoRouterState state) {
          return const AddItemScreen();
        },
      ),
      GoRoute(
        path: '/edit-item/:id',
        builder: (BuildContext context, GoRouterState state) {
          return AddItemScreen(itemId: state.pathParameters['id']);
        },
      ),
    ],
  );
});
