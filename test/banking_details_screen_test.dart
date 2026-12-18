import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/banking_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _TestUserInfoProvider extends UserInfoProvider {
  final UserCompleteInfoModel? _info;

  _TestUserInfoProvider(this._info);

  @override
  bool get isLoading => false;

  @override
  UserCompleteInfoModel? get userInfo => _info;

  @override
  Future<void> fetchUserInfo(
    BuildContext context,
    bool onlyBankInfoFetching, {
    bool silent = false,
  }) async {}
}

UserCompleteInfoModel _sampleUserInfo() => UserCompleteInfoModel(
  email: 'client@amalegal.in',
  documents: const [],
  monthlyFees: '₹12,000',
  leadId: 'AMA-1',
  banks: [
    BankModel(
      id: 'b1',
      bankName: 'HDFC Bank',
      loanAmount: '₹4,20,000',
      accountNumber: 'XXXX 4821',
      loanType: 'Personal Loan',
      settled: true,
    ),
    BankModel(
      id: 'b2',
      bankName: 'ICICI Bank',
      loanAmount: '420000',
      accountNumber: 'XXXX 7930',
      loanType: 'Personal Loan',
      settled: false,
    ),
    BankModel(
      id: 'b3',
      bankName: 'Axis Bank',
      loanAmount: '₹2,10,000',
      accountNumber: 'XXXX 6152',
      loanType: 'Credit Card',
      settled: true,
    ),
    BankModel(
      id: 'b4',
      bankName: 'SBI Card',
      loanAmount: '₹1,50,000',
      accountNumber: 'XXXX 3084',
      loanType: 'Credit Card',
      settled: false,
    ),
  ],
  tenure: '12',
  dob: '',
  phone: '9999999999',
  name: 'Aarav',
  city: 'Gurugram',
  panNumber: '',
  aadharNumber: '',
  occupation: '',
  status: 'Active',
);

void main() {
  testWidgets(
    'BankingDetailsScreen renders Bento summary, avoids double rupee, and filters accounts',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final provider = _TestUserInfoProvider(_sampleUserInfo());
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<UserInfoProvider>.value(
          value: provider,
          child: const MaterialApp(home: BankingDetailsScreen(isDark: false)),
        ),
      );
      await tester.pumpAndSettle();

      // Bento summary
      expect(find.text('TOTAL ENROLLED'), findsOneWidget);
      expect(find.text('₹12,00,000'), findsOneWidget);
      expect(find.text('4 Accounts · 2 Settled'), findsOneWidget);
      expect(find.text('₹8.4L'), findsOneWidget);
      expect(find.text('₹3.6L'), findsOneWidget);

      // No double rupee symbol anywhere
      expect(find.textContaining('₹₹'), findsNothing);

      // All 4 accounts shown initially
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('ICICI Bank'), findsOneWidget);
      expect(find.text('Axis Bank'), findsOneWidget);
      expect(find.text('SBI Card'), findsOneWidget);

      // Filter: Personal Loan
      await tester.tap(find.text('Personal Loan'));
      await tester.pumpAndSettle();
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('ICICI Bank'), findsOneWidget);
      expect(find.text('Axis Bank'), findsNothing);
      expect(find.text('SBI Card'), findsNothing);

      // Filter: Credit Card
      await tester.tap(find.text('Credit Card'));
      await tester.pumpAndSettle();
      expect(find.text('Axis Bank'), findsOneWidget);
      expect(find.text('SBI Card'), findsOneWidget);
      expect(find.text('HDFC Bank'), findsNothing);

      // Filter: All
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('SBI Card'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
