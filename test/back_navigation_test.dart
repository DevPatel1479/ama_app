import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart' show buildAppPage;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

GoRouter _createTestRouter({
  String initialLocation = AppPathsForScreen.userHomePath,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppPathsForScreen.userHomePath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: HomeBackScope(
            child: _TestPage(
              title: 'Home Screen',
              actions: [
                ElevatedButton(
                  key: const Key('open_services'),
                  onPressed: () => AppNavigation.openTab(
                    context,
                    AppPathsForScreen.amaServicesPath,
                  ),
                  child: const Text('Go Services'),
                ),
                ElevatedButton(
                  key: const Key('open_ama'),
                  onPressed: () =>
                      AppNavigation.openTab(context, AppPathsForScreen.amaPath),
                  child: const Text('Go AMA'),
                ),
                ElevatedButton(
                  key: const Key('open_casedesk'),
                  onPressed: () => AppNavigation.openTab(
                    context,
                    AppPathsForScreen.overviewCaseDeskPath,
                  ),
                  child: const Text('Go Casedesk'),
                ),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.amaServicesPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: _TestPage(
            title: 'Services Screen',
            actions: [
              ElevatedButton(
                key: const Key('services_to_ama'),
                onPressed: () =>
                    AppNavigation.openTab(context, AppPathsForScreen.amaPath),
                child: const Text('Open AMA'),
              ),
              ElevatedButton(
                key: const Key('services_to_casedesk'),
                onPressed: () => AppNavigation.openTab(
                  context,
                  AppPathsForScreen.overviewCaseDeskPath,
                ),
                child: const Text('Open Casedesk'),
              ),
              ElevatedButton(
                key: const Key('services_to_home'),
                onPressed: () => AppNavigation.openTab(
                  context,
                  AppPathsForScreen.userHomePath,
                ),
                child: const Text('Open Home'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.amaPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: _TestPage(
            title: 'AMA Screen',
            actions: [
              ElevatedButton(
                key: const Key('ama_to_casedesk'),
                onPressed: () => AppNavigation.openTab(
                  context,
                  AppPathsForScreen.overviewCaseDeskPath,
                ),
                child: const Text('Open Casedesk'),
              ),
              ElevatedButton(
                key: const Key('ama_to_services'),
                onPressed: () => AppNavigation.openTab(
                  context,
                  AppPathsForScreen.amaServicesPath,
                ),
                child: const Text('Open Services'),
              ),
              ElevatedButton(
                key: const Key('ama_back_btn'),
                onPressed: () => AppNavigation.goBack(context),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.overviewCaseDeskPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: _TestPage(
            title: 'Casedesk Screen',
            actions: [
              ElevatedButton(
                key: const Key('casedesk_to_payment'),
                onPressed: () =>
                    context.push(AppPathsForScreen.paymentViewPath),
                child: const Text('Open Payment'),
              ),
              ElevatedButton(
                key: const Key('casedesk_back_btn'),
                onPressed: () => AppNavigation.goBack(context),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.paymentViewPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: _TestPage(
            title: 'Payment Screen',
            actions: [
              ElevatedButton(
                key: const Key('payment_back_btn'),
                onPressed: () => AppNavigation.goBack(context),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.getStartedPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: _TestPage(
            title: 'Get Started Screen',
            actions: [
              ElevatedButton(
                key: const Key('get_started_login'),
                onPressed: () => context.push(AppPathsForScreen.logInPath),
                child: const Text('Sign In'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.logInPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: _TestPage(
            title: 'Login Screen',
            actions: [
              ElevatedButton(
                key: const Key('login_to_signup'),
                onPressed: () => AppNavigation.switchAuthScreen(
                  context,
                  AppPathsForScreen.signUpPath,
                ),
                child: const Text('Create Account'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.signUpPath,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          fallbackPath: AppPathsForScreen.logInPath,
          child: _TestPage(
            title: 'Signup Screen',
            actions: [
              ElevatedButton(
                key: const Key('signup_to_login'),
                onPressed: () => AppNavigation.switchAuthScreen(
                  context,
                  AppPathsForScreen.logInPath,
                ),
                child: const Text('Log In'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _TestPage extends StatelessWidget {
  final String title;
  final List<Widget> actions;

  const _TestPage({required this.title, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(children: actions),
    );
  }
}

List<String> _stackPaths(GoRouter router) => router
    .routerDelegate
    .currentConfiguration
    .matches
    .map((match) => match.matchedLocation)
    .toList();

void main() {
  testWidgets(
    'Multi-screen back chain walks Home -> Services -> AMA -> Casedesk -> Payment and back step-by-step',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      expect(find.text('Home Screen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();
      expect(find.text('Services Screen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('services_to_ama')));
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ama_to_casedesk')));
      await tester.pumpAndSettle();
      expect(find.text('Casedesk Screen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('casedesk_to_payment')));
      await tester.pumpAndSettle();
      expect(find.text('Payment Screen'), findsOneWidget);

      // System back (phone back button / Android edge-slide-back gesture)
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Casedesk Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Services Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'Revisiting a tab never repeats a screen on back and ends at Home',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('services_to_ama')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ama_to_services')));
      await tester.pumpAndSettle();
      expect(find.text('Services Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
      expect(router.canPop(), isFalse);
    },
  );

  testWidgets('Switching tabs many times keeps one copy of each screen', (
    tester,
  ) async {
    final router = _createTestRouter();
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: ThemeData(platform: TargetPlatform.android),
      ),
    );

    await tester.tap(find.byKey(const Key('open_services')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(const Key('services_to_ama')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ama_to_services')));
      await tester.pumpAndSettle();
    }

    expect(_stackPaths(router), [
      AppPathsForScreen.userHomePath,
      AppPathsForScreen.amaPath,
      AppPathsForScreen.amaServicesPath,
    ]);
  });

  testWidgets(
    'Opening a tab again with a new question replaces the older copy',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('open_ama')));
      await tester.pumpAndSettle();
      AppNavigation.openTab(
        tester.element(find.text('AMA Screen')),
        '${AppPathsForScreen.amaPath}?questionId=q1',
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.queryParameters['questionId'], 'q1');
      expect(_stackPaths(router), [
        AppPathsForScreen.userHomePath,
        AppPathsForScreen.amaPath,
      ]);
    },
  );

  testWidgets(
    'Revisiting the screen the app was opened on still goes back to Home',
    (tester) async {
      final router = _createTestRouter(
        initialLocation: AppPathsForScreen.amaPath,
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('ama_to_services')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('services_to_ama')));
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Services Screen'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
      expect(router.canPop(), isFalse);
    },
  );

  testWidgets('Second back press on Home exits the app', (tester) async {
    final exits = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final router = _createTestRouter();
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: ThemeData(platform: TargetPlatform.android),
      ),
    );
    await tester.tap(find.byKey(const Key('open_services')));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home Screen'), findsOneWidget);
    expect(exits, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, ['SystemNavigator.pop']);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'Cold-start non-root screen falls back to Home on system back instead of closing app',
    (tester) async {
      final router = _createTestRouter(
        initialLocation: AppPathsForScreen.amaPath,
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      expect(find.text('AMA Screen'), findsOneWidget);
      expect(router.canPop(), isFalse);

      // Simulate phone back button / swipe-back on cold-start AMA screen
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Navigates to Home rather than letting the OS close the app
      expect(find.text('Home Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'AppNavigation.goBack safely navigates to Home when stack has no previous route',
    (tester) async {
      final router = _createTestRouter(
        initialLocation: AppPathsForScreen.amaPath,
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      expect(find.text('AMA Screen'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ama_back_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'Root Home screen guards accidental single back press with double-back-to-exit SnackBar',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      expect(find.text('Home Screen'), findsOneWidget);

      // First back press on root Home -> shows confirmation SnackBar & stays open
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Press back again to exit'), findsOneWidget);
      expect(find.text('Home Screen'), findsOneWidget);

      // After 2 seconds, exit guard disarms automatically
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Home Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'Auth switch between Login and SignUp avoids ping-pong stack loops and returns to Get Started',
    (tester) async {
      final router = _createTestRouter(
        initialLocation: AppPathsForScreen.getStartedPath,
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('get_started_login')));
      await tester.pumpAndSettle();
      expect(find.text('Login Screen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_to_signup')));
      await tester.pumpAndSettle();
      expect(find.text('Signup Screen'), findsOneWidget);

      // Switching back to Login pops SignUp instead of pushing a duplicate Login
      await tester.tap(find.byKey(const Key('signup_to_login')));
      await tester.pumpAndSettle();
      expect(find.text('Login Screen'), findsOneWidget);

      // Back from Login goes straight back to Get Started
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Get Started Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'iOS routes use CupertinoPage and support interactive left-edge swipe-back gesture',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.iOS),
        ),
      );

      await tester.tap(find.byKey(const Key('open_ama')));
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      // Verify CupertinoPage is active on iOS (enables interactive swipe-back)
      final route = ModalRoute.of(tester.element(find.text('AMA Screen')));
      expect(route?.settings, isA<CupertinoPage<void>>());

      // Perform native iOS left-edge swipe-back gesture
      await tester.dragFrom(const Offset(5, 300), const Offset(500, 0));
      await tester.pumpAndSettle();

      expect(find.text('Home Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'Android routes use MaterialPage so predictive-back transitions apply',
    (tester) async {
      final router = _createTestRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('open_ama')));
      await tester.pumpAndSettle();
      expect(find.text('AMA Screen'), findsOneWidget);

      final route = ModalRoute.of(tester.element(find.text('AMA Screen')));
      expect(route?.settings, isA<MaterialPage<void>>());
    },
  );
}
