import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_casedesk_screen.dart'
    show BankCard;
import 'package:ama_legal_solutions/screens/features/profile/user_account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  testWidgets('LoginRequiredDialog renders title, message, and login CTA', (
    WidgetTester tester,
  ) async {
    bool tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LoginRequiredDialog(
            isDarkTheme: true,
            title: 'Sign in required',
            message: 'Please log in to continue.',
            onLoginPressed: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Sign in required'), findsOneWidget);
    expect(find.text('Please log in to continue.'), findsOneWidget);

    final loginButton = find.byType(OutlinedButton);
    expect(loginButton, findsOneWidget);
    await tester.tap(loginButton);
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('BankCard strips duplicate currency prefixes cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BankCard(
            bankName: 'HDFC Bank',
            accountNumber: 'XXXX 4444',
            type: 'Credit Card',
            typeColor: Color(0xFF337EFF),
            amount: '₹2,50,000',
            amountColor: Color(0xFFFF5858),
            settled: true,
          ),
        ),
      ),
    );

    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.text('₹2,50,000'), findsOneWidget);
    expect(find.text('₹₹2,50,000'), findsNothing);
    expect(find.text('Settled'), findsOneWidget);
  });

  testWidgets(
    'UserAccountScreen renders cleanly when profilePhotoUrl is null (guest & signed-in)',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final themeProvider = ThemeProvider();
      final roleProvider = RealTimeRoleProvider();
      final profileProvider = ProfileProvider();
      addTearDown(themeProvider.dispose);
      addTearDown(roleProvider.dispose);
      addTearDown(profileProvider.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RealTimeRoleProvider>.value(
              value: roleProvider,
            ),
            ChangeNotifierProvider<ProfileProvider>.value(
              value: profileProvider,
            ),
          ],
          child: const MaterialApp(
            home: UserAccountScreen(
              name: 'Aarav Sharma',
              email: 'aarav@example.com',
              profilePhoto: '',
              phone: '9876543210',
              role: 'client',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('AS'), findsOneWidget);
      expect(find.text('Delete Account'), findsOneWidget);
    },
  );
}
