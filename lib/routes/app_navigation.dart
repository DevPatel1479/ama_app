import 'dart:async';

import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Centralized app-wide navigation helpers that preserve the back stack so
/// the device back button and mobile swipe-back gesture always return to the
/// previous screen instead of closing the application.
class AppNavigation {
  AppNavigation._();

  static const int _maxTabStackDepth = 12;

  /// Returns the matched path of the route directly beneath the current route,
  /// or `null` if the current route is the only route in the stack.
  static String? previousPath(BuildContext context) {
    final matches = GoRouter.of(
      context,
    ).routerDelegate.currentConfiguration.matches;
    if (matches.length < 2) return null;
    return matches[matches.length - 2].matchedLocation;
  }

  /// Navigates to a main tab or top-level section (`Home`, `Services`, `AMA`,
  /// `Casedesk`) while maintaining the route history stack.
  static void openTab(BuildContext context, String location) {
    if (!context.mounted) return;
    final router = GoRouter.of(context);
    final targetUri = Uri.parse(location);
    final currentUri = router.state.uri;

    if (currentUri.path == targetUri.path &&
        currentUri.query == targetUri.query) {
      return;
    }

    // Returning to Home cleanly resets to the root Home screen so intermediate
    // tab instances are disposed and Home remains the root destination.
    if (targetUri.path == AppPathsForScreen.userHomePath &&
        targetUri.queryParameters.isEmpty) {
      router.go(AppPathsForScreen.userHomePath);
      return;
    }

    final matches = router.routerDelegate.currentConfiguration.matches;
    if (matches.length >= _maxTabStackDepth) {
      router.pushReplacement(location);
      return;
    }

    router.push(location);
  }

  /// Safely navigates back to the previous screen.
  ///
  /// If a previous route exists in either the local [Navigator] (e.g., dialog
  /// or bottom sheet) or [GoRouter], pops it. Otherwise falls back to
  /// [fallbackPath] (defaults to Home) so back actions never crash or exit
  /// unexpectedly from non-root screens.
  static void goBack(
    BuildContext context, {
    Object? result,
    String fallbackPath = AppPathsForScreen.userHomePath,
  }) {
    if (!context.mounted) return;
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop(result);
      return;
    }

    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop(result);
      return;
    }

    router.go(fallbackPath);
  }

  /// Switches between Login and SignUp while keeping whatever screen is
  /// underneath (Get Started or a Guest's previous screen) and avoiding
  /// ping-pong loops like `[Login, SignUp, Login, SignUp]`.
  static void switchAuthScreen(BuildContext context, String targetPath) {
    if (!context.mounted) return;
    final router = GoRouter.of(context);
    if (router.state.uri.path == targetPath) return;

    if (previousPath(context) == targetPath && router.canPop()) {
      router.pop();
      return;
    }

    router.push(targetPath);
  }

  /// Opens a push-notification deep link without discarding the current stack
  /// when the user is already inside the app.
  static void openDeepLink(String uri) {
    if (!isAppRouterInitialized) return;
    final matches = appRouter.routerDelegate.currentConfiguration.matches;
    final currentPath = matches.isNotEmpty
        ? matches.last.matchedLocation
        : AppPathsForScreen.splashPath;

    if (currentPath == AppPathsForScreen.splashPath) {
      appRouter.go(uri);
    } else {
      appRouter.push(uri);
    }
  }
}

/// Wraps every non-root in-app route so pressing the phone back button or
/// sliding back ALWAYS returns to the previous screen instead of closing the
/// app.
///
/// - When `GoRouter.canPop()` is `true` (normal case), `PopScope.canPop` stays
///   `true` so native iOS interactive edge-swipe-back and Android predictive
///   back work natively with full animations.
/// - When `GoRouter.canPop()` is `false` (e.g., cold-start deep link directly
///   into AMA), intercepts the system back action and navigates to
///   [fallbackPath] (Home by default) instead of closing the application.
class AppBackScope extends StatelessWidget {
  final Widget child;
  final String fallbackPath;

  const AppBackScope({
    super.key,
    required this.child,
    this.fallbackPath = AppPathsForScreen.userHomePath,
  });

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final canPop = router.canPop();
        return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            // If didPop is true, Navigator already popped cleanly.
            // If router.canPop() is true and didPop is false, an inner
            // PopScope (e.g. a multi-step form) intentionally handled back.
            if (didPop || router.canPop()) return;
            router.go(fallbackPath);
          },
          child: child,
        );
      },
    );
  }
}

/// Wraps the root Home screen so a single accidental back press or edge swipe
/// on Home does not immediately close the application.
///
/// If there is a route beneath Home (`canPop == true`), pops normally.
/// When Home is the root screen, the first back press shows a brief
/// "Press back again to exit" prompt and arms native exit for 2 seconds so a
/// deliberate second back press exits cleanly (including Android predictive
/// back).
class HomeBackScope extends StatefulWidget {
  final Widget child;

  const HomeBackScope({super.key, required this.child});

  @override
  State<HomeBackScope> createState() => _HomeBackScopeState();
}

class _HomeBackScopeState extends State<HomeBackScope> {
  bool _exitArmed = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _armExit(BuildContext context) {
    _resetTimer?.cancel();
    setState(() => _exitArmed = true);

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Press back again to exit'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, 92),
      ),
    );

    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _exitArmed = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final canPopRoute = router.canPop();
        return PopScope(
          canPop: canPopRoute || _exitArmed,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || router.canPop()) return;
            if (!_exitArmed) {
              _armExit(context);
            }
          },
          child: widget.child,
        );
      },
    );
  }
}
