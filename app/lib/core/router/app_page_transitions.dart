import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_motion.dart';

/// Intent-based opaque `GoRouter` transitions (zero muddy fades):
/// - [tabFade]: instant swap for sibling bottom-nav tabs (pill glides cleanly).
/// - [drillDown]: native `CupertinoPageTransition` (opaque X push + parallax).
/// - [modalRise]: opaque vertical sheet slide for focused leaf flows.
class AppPageTransitions {
  AppPageTransitions._();

  /// Instant swap for peer bottom-navigation tabs (no cross-fade ghosting).
  static Page<T> tabFade<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return NoTransitionPage<T>(
      key: state.pageKey,
      child: child,
    );
  }

  /// Native solid horizontal push with subtle background parallax and shadow.
  static CustomTransitionPage<T> drillDown<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: AppMotion.medium,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return CupertinoPageTransition(
          primaryRouteAnimation: CurvedAnimation(
            parent: animation,
            curve: AppMotion.enter,
            reverseCurve: AppMotion.exit,
          ),
          secondaryRouteAnimation: CurvedAnimation(
            parent: secondaryAnimation,
            curve: AppMotion.enter,
            reverseCurve: AppMotion.exit,
          ),
          linearTransition: false,
          child: child,
        );
      },
    );
  }

  /// Solid vertical sheet slide for focused leaf flows (New Client, Collect, Sale).
  static CustomTransitionPage<T> modalRise<T>({
    required GoRouterState state,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: AppMotion.medium,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.enter,
          reverseCurve: AppMotion.exit,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }
}
