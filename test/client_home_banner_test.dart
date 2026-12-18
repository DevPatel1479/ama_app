import 'package:ama_legal_solutions/models/remark_response_model.dart';
import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/dark_theme/dark_user_home_screen.dart'
    show RealtimeImageCarousel;
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_blogs_section.dart'
    show HomeBlogHeroSlider;
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRemarksProvider extends RemarksProvider {
  @override
  bool get loading => false;

  @override
  String? get errorMessage => null;

  @override
  List<RemarkItem> get remarks => const [];

  @override
  Future<void> fetchRemarks(String baseUrl, String phone) async {}
}

class _FakeUserInfoProvider extends UserInfoProvider {
  final UserCompleteInfoModel? _fakeInfo;
  final bool _fakeLoading;

  _FakeUserInfoProvider({UserCompleteInfoModel? userInfo, bool isLoading = false})
    : _fakeInfo = userInfo,
      _fakeLoading = isLoading;

  @override
  bool get isLoading => _fakeLoading;

  @override
  UserCompleteInfoModel? get userInfo => _fakeInfo;

  @override
  Future<void> fetchUserInfo(
    BuildContext context,
    bool onlyBankInfoFetching, {
    bool silent = false,
  }) async {}
}

UserCompleteInfoModel _clientInfo({String? allocAdv}) {
  return UserCompleteInfoModel(
    email: 'client@example.com',
    documents: const [],
    monthlyFees: '5000',
    leadId: 'L-1',
    banks: const [],
    tenure: '12',
    dob: '1990-01-01',
    phone: '9876543210',
    name: 'Client User',
    city: 'Delhi',
    panNumber: 'ABCDE1234F',
    aadharNumber: '123456789012',
    occupation: 'Salaried',
    status: 'Active',
    allocAdv: allocAdv,
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final isDark in const [false, true]) {
    testWidgets(
      'Client HomeSections displays HomeBlogHeroSlider and primary advocate (isDark=$isDark)',
      (tester) async {
        SharedPreferences.setMockInitialValues({'userRole': 'client'});
        final roleProvider = RealTimeRoleProvider()
          ..setDebugPreviewRole('client');
        final remarksProvider = _FakeRemarksProvider();
        final userInfoProvider = _FakeUserInfoProvider(
          userInfo: _clientInfo(allocAdv: 'Adv. Rajesh Sharma'),
        );
        addTearDown(roleProvider.dispose);
        addTearDown(remarksProvider.dispose);
        addTearDown(userInfoProvider.dispose);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<RealTimeRoleProvider>.value(
                value: roleProvider,
              ),
              ChangeNotifierProvider<RemarksProvider>.value(
                value: remarksProvider,
              ),
              ChangeNotifierProvider<UserInfoProvider>.value(
                value: userInfoProvider,
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: HomeSections(isDark: isDark, userName: 'Client'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(HomeBlogHeroSlider), findsOneWidget);
        expect(find.byType(RealtimeImageCarousel), findsNothing);
        expect(find.text('Ask your lawyer'), findsOneWidget);
        expect(find.text('Primary Advocate'), findsOneWidget);
        expect(find.text('Adv. Rajesh Sharma'), findsOneWidget);
        expect(find.text('Track My Case'), findsOneWidget);
        expect(find.text('Your case toolkit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Client Ask your lawyer card shows fallback when primary advocate is unassigned',
    (tester) async {
      SharedPreferences.setMockInitialValues({'userRole': 'client'});
      final roleProvider = RealTimeRoleProvider()
        ..setDebugPreviewRole('client');
      final remarksProvider = _FakeRemarksProvider();
      final userInfoProvider = _FakeUserInfoProvider(
        userInfo: _clientInfo(allocAdv: '  '),
      );
      addTearDown(roleProvider.dispose);
      addTearDown(remarksProvider.dispose);
      addTearDown(userInfoProvider.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<RealTimeRoleProvider>.value(
              value: roleProvider,
            ),
            ChangeNotifierProvider<RemarksProvider>.value(
              value: remarksProvider,
            ),
            ChangeNotifierProvider<UserInfoProvider>.value(
              value: userInfoProvider,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: HomeSections(isDark: false, userName: 'Client'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Primary Advocate'), findsOneWidget);
      expect(find.text('Not assigned yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
