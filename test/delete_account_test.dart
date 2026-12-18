import 'dart:convert';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:ama_legal_solutions/screens/delete_account_request/delete_account_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.example.test/api',
    );
    SharedPreferences.setMockInitialValues({});
  });

  test('Endpoints.deleteAccount and guest route guard work correctly', () {
    expect(
      Endpoints.deleteAccount,
      'https://api.example.test/api/account/delete',
    );

    // Guests & unauthenticated users are redirected away from Delete Account
    expect(
      evaluateAppRedirect(
        location: AppPathsForScreen.deleteAccountRequestPath,
        isInitialized: true,
        isLoggedIn: false,
        effectiveRole: 'guest',
      ),
      AppPathsForScreen.logInPath,
    );

    // All signed-in roles can access Delete Account
    for (final role in [
      'user',
      'client',
      'advocate',
      'legal_expert',
      'admin',
    ]) {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.deleteAccountRequestPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: role,
        ),
        isNull,
      );
    }
  });

  testWidgets(
    'DeleteAccountRequestScreen enforces typing DELETE in popup, sends Bearer token, clears session, and navigates to login',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'isUserLoggedIn': true,
        'userPhone': '9876543210',
        'userName': 'Aarav Sharma',
        'userRole': 'client',
        'userEmail': 'aarav@example.com',
        'isDarkMode': true,
        LoginProvider.keyAuthToken: 'signed.jwt.token',
      });

      final capturedRequests = <http.Request>[];
      final mockClient = MockClient((request) async {
        capturedRequests.add(request);
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Your account has been permanently deleted.',
          }),
          200,
        );
      });

      final loginProvider = LoginProvider(
        apiService: ApiService(client: mockClient),
      );
      addTearDown(loginProvider.dispose);

      final router = GoRouter(
        initialLocation: AppPathsForScreen.deleteAccountRequestPath,
        routes: [
          GoRoute(
            path: AppPathsForScreen.deleteAccountRequestPath,
            builder: (_, __) => const DeleteAccountRequestScreen(isDark: true),
          ),
          GoRoute(
            path: AppPathsForScreen.logInPath,
            builder: (_, __) =>
                const Scaffold(body: Center(child: Text('LOGIN_SCREEN'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<LoginProvider>.value(
          value: loginProvider,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure no email-draft copy remains anywhere
      expect(find.textContaining('email draft'), findsNothing);
      expect(find.textContaining('info@amalegalsolutions.com'), findsNothing);

      // 1. Empty reason blocks opening popup
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Account'));
      await tester.pumpAndSettle();
      expect(find.text('Please provide a reason.'), findsOneWidget);
      expect(find.text('Confirm Account Deletion'), findsNothing);
      expect(capturedRequests, isEmpty);

      // 2. Fill reason and open confirmation dialog
      await tester.enterText(
        find.byType(TextFormField),
        'No longer using this app',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Account'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Account Deletion'), findsOneWidget);

      // 3. Final red button MUST be disabled until exact "DELETE" is typed
      ElevatedButton confirmButton() => tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Delete Permanently'),
      );
      expect(confirmButton().onPressed, isNull);

      final dialogTextField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );

      // Partial or lowercase text keeps button disabled
      await tester.enterText(dialogTextField, 'DEL');
      await tester.pump();
      expect(confirmButton().onPressed, isNull);

      await tester.enterText(dialogTextField, 'delete');
      await tester.pump();
      expect(confirmButton().onPressed, isNull);

      // Cancel makes zero API calls
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(capturedRequests, isEmpty);

      // Re-open dialog, type exact "DELETE", and confirm
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Account'));
      await tester.pumpAndSettle();
      await tester.enterText(dialogTextField, 'DELETE');
      await tester.pump();
      expect(confirmButton().onPressed, isNotNull);

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Delete Permanently'),
      );
      await tester.pumpAndSettle();

      // Verify exact HTTP call
      expect(capturedRequests, hasLength(1));
      final req = capturedRequests.first;
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://api.example.test/api/account/delete');
      expect(req.headers['Authorization'], 'Bearer signed.jwt.token');
      final sentBody = jsonDecode(req.body) as Map<String, dynamic>;
      expect(sentBody['reason'], 'No longer using this app');
      expect(sentBody['confirmation'], 'DELETE');

      // Verify local session cleared and navigated to login
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('isUserLoggedIn'), isNot(true));
      expect(prefs.getString(LoginProvider.keyAuthToken), isNull);
      expect(prefs.getString('userPhone'), isNull);
      expect(prefs.getBool('isDarkMode'), isTrue);
      expect(find.text('LOGIN_SCREEN'), findsOneWidget);
    },
  );

  testWidgets(
    'LoginProvider.deleteAccount falls back cleanly when backend token is absent/404 and preserves session on HTTP 500',
    (WidgetTester tester) async {
      // Missing token case (existing live backend without JWT / hardcoded test account)
      SharedPreferences.setMockInitialValues({
        'isUserLoggedIn': true,
        'userPhone': LoginProvider.reviewTestPhone,
        'userRole': 'client',
      });
      var networkCalls = 0;
      final noTokenProvider = LoginProvider(
        apiService: ApiService(
          client: MockClient((_) async {
            networkCalls++;
            return http.Response('{}', 200);
          }),
        ),
      );
      addTearDown(noTokenProvider.dispose);

      AccountDeleteResult? fallbackResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                fallbackResult = await noTokenProvider.deleteAccount(
                  context,
                  reason: 'Leaving',
                  confirmation: 'DELETE',
                );
              },
              child: const Text('run'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('run'));
      await tester.pumpAndSettle();

      expect(fallbackResult?.success, isTrue);
      expect(networkCalls, 0);
      final prefsAfterFallback = await SharedPreferences.getInstance();
      expect(prefsAfterFallback.getBool('isUserLoggedIn'), isNot(true));

      // Server error 500 keeps local session intact
      SharedPreferences.setMockInitialValues({
        'isUserLoggedIn': true,
        'userPhone': '9876543210',
        LoginProvider.keyAuthToken: 'valid.token',
      });
      final errProvider = LoginProvider(
        apiService: ApiService(
          client: MockClient(
            (_) async => http.Response(
              '{"success":false,"message":"Temporary failure"}',
              500,
            ),
          ),
        ),
      );
      addTearDown(errProvider.dispose);

      AccountDeleteResult? serverErrResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                serverErrResult = await errProvider.deleteAccount(
                  context,
                  reason: 'Leaving',
                  confirmation: 'DELETE',
                );
              },
              child: const Text('runErr'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('runErr'));
      await tester.pumpAndSettle();

      expect(serverErrResult?.success, isFalse);
      expect(serverErrResult?.message, 'Temporary failure');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('isUserLoggedIn'), isTrue);
      expect(prefs.getString(LoginProvider.keyAuthToken), 'valid.token');
    },
  );
}
