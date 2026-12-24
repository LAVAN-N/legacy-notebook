import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'app_page_transitions.dart';
import 'routes.dart';
import '../../data/models/customer.dart';


// Import Screens
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/route/weekday_screen.dart';
import '../../features/route/place_screen.dart';
import '../../features/route/area_screen.dart';
import '../../features/customer/customer_detail_screen.dart';
import '../../features/customer/clients_screen.dart';
import '../../features/customer/client_form_screen.dart';
import '../../features/collection/collect_screen.dart';
import '../../features/sale/sale_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/splash/splash_controller.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/signup_coming_soon_screen.dart';
import '../../features/transactions/transactions_screen.dart';
import '../../features/inventory/inventory_categories_screen.dart';
import '../../features/inventory/inventory_products_screen.dart';
import 'navigation_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ValueNotifier<int>(0);

  ref.listen<SplashState>(splashControllerProvider, (previous, next) {
    refreshListenable.value++;
  });
  ref.listen(authSessionProvider, (previous, next) {
    refreshListenable.value++;
  });
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: Routes.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final splashVisible = ref.read(splashControllerProvider).isSplashVisible;
      if (splashVisible) {
        return state.matchedLocation == Routes.splash ? null : Routes.splash;
      }

      final authState = ref.read(authSessionProvider);
      if (authState.isLoading) {
        return null;
      }
      final session = authState.asData?.value;
      final isAuthenticated = session != null;

      if (!isAuthenticated) {
        final isAuthRoute = state.matchedLocation == Routes.login ||
            state.matchedLocation == Routes.signup;
        return isAuthRoute ? null : Routes.login;
      }

      if (state.matchedLocation == Routes.splash ||
          state.matchedLocation == Routes.login ||
          state.matchedLocation == Routes.signup) {
        return Routes.dashboard;
      }
      return null;
    },
    routes: [
      // Splash screen (root overlay route)
      GoRoute(
        path: Routes.splash,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 450),
          reverseTransitionDuration: const Duration(milliseconds: 350),
          child: const SplashScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
              child: child,
            );
          },
        ),
      ),
      // Login screen (root route, no bottom navigation)
      GoRoute(
        path: Routes.login,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 350),
          child: const LoginScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.03),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      ),
      // Sign-up coming soon screen
      GoRoute(
        path: Routes.signup,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 250),
          child: const SignupComingSoonScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.05, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      ),
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return NavigationShell(child: child);
        },
        routes: [
          GoRoute(
            path: Routes.dashboard,
            pageBuilder: (context, state) => AppPageTransitions.tabFade(
              state: state,
              child: const DashboardScreen(),
            ),
          ),
          GoRoute(
            path: Routes.inventory,
            pageBuilder: (context, state) => AppPageTransitions.tabFade(
              state: state,
              child: const InventoryCategoriesScreen(),
            ),
          ),
          GoRoute(
            path: Routes.inventoryCategoryPattern,
            pageBuilder: (context, state) {
              final rawCatId = state.pathParameters['categoryId'] ?? '';
              final categoryId = Uri.decodeComponent(rawCatId);
              final productId = state.uri.queryParameters['productId'];
              return AppPageTransitions.drillDown(
                state: state,
                child: InventoryProductsScreen(
                  categoryId: categoryId,
                  initialProductId: productId,
                ),
              );
            },
          ),
          GoRoute(
            path: '/transactions',
            pageBuilder: (context, state) => AppPageTransitions.tabFade(
              state: state,
              child: const TransactionsScreen(),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => AppPageTransitions.tabFade(
              state: state,
              child: const ClientsScreen(),
            ),
          ),
          GoRoute(
            path: Routes.weekdayPattern,
            pageBuilder: (context, state) {
              final day = state.pathParameters['day'] ?? 'Monday';
              return AppPageTransitions.drillDown(
                state: state,
                child: WeekdayScreen(dayName: day),
              );
            },
          ),
          GoRoute(
            path: Routes.placePattern,
            pageBuilder: (context, state) {
              final day = state.pathParameters['day'] ?? 'Monday';
              final placeId = state.pathParameters['placeId'] ?? '';
              return AppPageTransitions.drillDown(
                state: state,
                child: PlaceScreen(placeId: placeId, weekday: day),
              );
            },
          ),
          GoRoute(
            path: Routes.areaPattern,
            pageBuilder: (context, state) {
              final day = state.pathParameters['day'] ?? 'Monday';
              final placeId = state.pathParameters['placeId'] ?? '';
              final areaId = state.pathParameters['areaId'] ?? '';
              return AppPageTransitions.drillDown(
                state: state,
                child: AreaScreen(areaId: areaId, placeId: placeId, weekday: day),
              );
            },
          ),
          GoRoute(
            path: Routes.customerPattern,
            pageBuilder: (context, state) {
              final day = state.pathParameters['day'] ?? 'Monday';
              final placeId = state.pathParameters['placeId'] ?? '';
              final areaId = state.pathParameters['areaId'] ?? '';
              final customerId = state.pathParameters['customerId'] ?? '';
              return AppPageTransitions.drillDown(
                state: state,
                child: CustomerDetailScreen(
                  customerId: customerId,
                  weekday: day,
                  placeId: placeId,
                  areaId: areaId,
                ),
              );
            },
          ),
        ],
      ),
      // Leaf actions pushed onto the root navigator (rising over the bottom bar/shell)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: Routes.newClient,
        pageBuilder: (context, state) {
          final customer = state.extra as Customer?;
          return AppPageTransitions.modalRise(
            state: state,
            child: NewClientScreen(customer: customer),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: Routes.collectPattern,
        pageBuilder: (context, state) {
          final customerId = state.pathParameters['customerId'] ?? '';
          return AppPageTransitions.modalRise(
            state: state,
            child: CollectScreen(customerId: customerId),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: Routes.salePattern,
        pageBuilder: (context, state) {
          final customerId = state.pathParameters['customerId'] ?? '';
          return AppPageTransitions.modalRise(
            state: state,
            child: SaleScreen(customerId: customerId),
          );
        },
      ),
    ],
  );
});
