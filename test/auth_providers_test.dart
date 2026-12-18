import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/auth/signup_screen_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(
      envString: 'API_BASE_URL=https://api.example.test/api',
    );
    SharedPreferences.setMockInitialValues({});
  });

  group('SignupProvider', () {
    test(
      'validates required fields, email, 10-digit phone, and Other source',
      () {
        final provider = SignupProvider();
        addTearDown(provider.dispose);

        expect(provider.validateForm(), isFalse);
        expect(provider.fullNameError, isNotNull);
        expect(provider.emailError, isNotNull);
        expect(provider.phoneError, isNotNull);
        expect(provider.stateError, isNotNull);
        expect(provider.sourceError, isNotNull);

        provider.setFullName('Riya Verma');
        provider.setEmail('not-an-email');
        provider.setPhoneNumber('12345');
        provider.setState('Delhi');
        provider.setSourceReference('Other');
        expect(provider.validateForm(), isFalse);
        expect(provider.emailError, isNotNull);
        expect(provider.phoneError, isNotNull);
        expect(provider.sourceError, 'Please specify the source');

        provider.setOtherSource('Friend');
        provider.setEmail('riya.verma@example.com');
        provider.setPhoneNumber('9876543210');
        expect(provider.validateForm(), isTrue);
        expect(provider.getFormData()['source'], 'Friend');

        // Switching away from Other clears otherSource
        provider.setSourceReference('Instagram');
        expect(provider.otherSource, isEmpty);
        expect(provider.getFormData()['source'], 'Instagram');
      },
    );

    test('submitSignup handles success and HTTP 409 error cleanly', () async {
      final okProvider = SignupProvider(
        apiService: ApiService(
          client: MockClient((_) async => http.Response('{"ok":true}', 201)),
        ),
      );
      addTearDown(okProvider.dispose);

      okProvider.setFullName('Riya');
      okProvider.setEmail('riya@example.com');
      okProvider.setPhoneNumber('9876543210');
      okProvider.setState('Delhi');
      okProvider.setSourceReference('Google');
      await okProvider.submitSignup();

      expect(okProvider.isLoading, isFalse);
      expect(okProvider.isError, isFalse);
      expect(okProvider.resultMessage, 'Signup successful!');

      final errProvider = SignupProvider(
        apiService: ApiService(
          client: MockClient(
            (_) async =>
                http.Response('{"message":"Phone already registered"}', 409),
          ),
        ),
      );
      addTearDown(errProvider.dispose);
      await errProvider.submitSignup();

      expect(errProvider.isLoading, isFalse);
      expect(errProvider.isError, isTrue);
      expect(errProvider.resultMessage, 'Phone already registered');
    });
  });

  group('LoginProvider', () {
    testWidgets(
      'initialize restores active session and handles corrupt expiry',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({
          'isUserLoggedIn': true,
          'userRole': 'client',
          'userName': 'Kabir',
          'session_expiry': DateTime.now()
              .add(const Duration(days: 10))
              .toIso8601String(),
        });

        final provider = LoginProvider();
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => provider.initialize(context),
                  child: const Text('init'),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('init'));
        await tester.pumpAndSettle();

        expect(provider.isInitialized, isTrue);
        expect(provider.isLoggedIn, isTrue);
        expect(provider.role, 'client');
        expect(provider.name, 'Kabir');
      },
    );

    testWidgets('initialize logs out safely when session_expiry is corrupt', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'isUserLoggedIn': true,
        'userRole': 'user',
        'session_expiry': 'not-a-timestamp',
      });

      final provider = LoginProvider();
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => provider.initialize(context),
                child: const Text('init'),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('init'));
      await tester.pumpAndSettle();

      expect(provider.isInitialized, isTrue);
      expect(provider.isLoggedIn, isFalse);
    });

    testWidgets(
      'login does not persist isUserLoggedIn before OTP verification',
      (WidgetTester tester) async {
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return http.Response(
              '{"role":"user","name":"Test User","email":"t@e.com"}',
              200,
            );
          }
          if (request.url.path.endsWith('/otp/send-otp')) {
            return http.Response('{"success":true}', 200);
          }
          return http.Response('{}', 404);
        });

        final provider = LoginProvider(apiService: ApiService(client: client));
        addTearDown(provider.dispose);
        provider.phoneController.text = '9876543210';

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => provider.login(context),
                  child: const Text('login'),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('login'));
        await tester.pumpAndSettle(const Duration(seconds: 4));

        final prefs = await SharedPreferences.getInstance();
        expect(provider.otpSent, isTrue);
        expect(provider.isLoggedIn, isFalse);
        expect(prefs.getBool('isUserLoggedIn'), isNot(true));
      },
    );

    testWidgets(
      'hardcoded store-reviewer account logs in with 453423 and rejects wrong OTP with zero HTTP calls',
      (WidgetTester tester) async {
        var httpCalls = 0;
        final client = MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 500);
        });

        final provider = LoginProvider(apiService: ApiService(client: client));
        addTearDown(provider.dispose);
        provider.phoneController.text = LoginProvider.reviewTestPhone;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                return Column(
                  children: [
                    TextButton(
                      onPressed: () => provider.login(context),
                      child: const Text('send'),
                    ),
                    TextButton(
                      onPressed: () => provider.verifyOtp(context),
                      child: const Text('verify'),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('send'));
        await tester.pumpAndSettle(const Duration(seconds: 4));
        expect(provider.otpSent, isTrue);
        expect(provider.isLoggedIn, isFalse);
        expect(httpCalls, 0);

        // Wrong OTP must be rejected
        const wrongOtp = '000000';
        for (var i = 0; i < 6; i++) {
          provider.otpControllers[i].text = wrongOtp[i];
        }
        await tester.tap(find.text('verify'));
        await tester.pumpAndSettle(const Duration(seconds: 4));
        expect(provider.isLoggedIn, isFalse);
        expect(provider.loginSuccess, isFalse);
        expect(httpCalls, 0);

        // Correct hardcoded OTP logs in cleanly
        for (var i = 0; i < 6; i++) {
          provider.otpControllers[i].text = LoginProvider.reviewTestOtp[i];
        }
        await tester.tap(find.text('verify'));
        await tester.pumpAndSettle(const Duration(seconds: 4));

        final prefs = await SharedPreferences.getInstance();
        expect(provider.isLoggedIn, isTrue);
        expect(provider.loginSuccess, isTrue);
        expect(prefs.getBool('isUserLoggedIn'), isTrue);
        expect(prefs.getString('userPhone'), LoginProvider.reviewTestPhone);
        expect(prefs.getString('userRole'), LoginProvider.reviewTestRole);
        expect(prefs.getString('userName'), LoginProvider.reviewTestName);
        expect(httpCalls, 0);
      },
    );
  });
}
