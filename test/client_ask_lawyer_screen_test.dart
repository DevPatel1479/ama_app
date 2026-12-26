import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/client_ask_lawyer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RoleProvider extends ChangeNotifier implements RealTimeRoleProvider {
  @override
  String? get role => 'client';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UserInfoProvider extends UserInfoProvider {
  _UserInfoProvider(this._info, {this.failure});

  final UserCompleteInfoModel? _info;
  final String? failure;

  @override
  UserCompleteInfoModel? get userInfo => _info;

  @override
  String? get error => failure;

  @override
  Future<void> fetchUserInfo(
    BuildContext context,
    bool onlyBankInfoFetching, {
    bool silent = false,
  }) async {}
}

class _QueryProvider extends QueryProvider {
  final List<String> sent = [];
  final List<String?> fetched = [];

  @override
  Future<void> fetchQueries({
    required BuildContext context,
    required String role,
    required String phone,
    int limit = 10,
    String? lastDocId,
    bool append = false,
    bool reset = false,
    String? status,
    bool silent = false,
  }) async => fetched.add(status);

  @override
  Future<bool> raiseQuery({
    required BuildContext context,
    required String role,
    required String phone,
    required String name,
    required String queryText,
    bool? fileDispute,
    String? selectedService,
    String? customSuccessMessage,
    bool showSuccessToast = true,
  }) async {
    expect(fileDispute, isFalse);
    sent.add(queryText);
    return true;
  }
}

QueryModel _query(String id, String text, int ageMinutes, {String? remark}) {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return QueryModel.fromJson({
    'id': id,
    'query': text,
    'status': remark == null ? 'pending' : 'resolved',
    'submitted_at': now - ageMinutes * 60,
    if (remark != null) ...{
      'remarks': remark,
      'resolved_at': now,
      'resolved_by': {'role': 'advocate', 'name': 'Adv. Test'},
    },
  });
}

Future<void> _pump(
  WidgetTester tester,
  _QueryProvider queries, {
  UserInfoProvider? info,
  bool autoOpen = false,
  VoidCallback? onConsumed,
}) async {
  // Tall, because the test font is much wider than Outfit and wraps more.
  tester.view.physicalSize = const Size(1080, 3600);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  addTearDown(queries.dispose);
  SharedPreferences.setMockInitialValues({
    'userRole': 'client',
    'userPhone': '9999999999',
    'userName': 'Test Client',
  });
  final theme = await ThemeProvider.create();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>.value(value: theme),
        ChangeNotifierProvider<RealTimeRoleProvider>(
          create: (_) => _RoleProvider(),
        ),
        ChangeNotifierProvider<UserInfoProvider>(
          create: (_) =>
              info ??
              _UserInfoProvider(
                UserCompleteInfoModel.fromJson({'alloc_adv': 'Adv. Test'}),
              ),
        ),
        ChangeNotifierProvider<QueryProvider>.value(value: queries),
      ],
      child: MaterialApp(
        home: ClientAskLawyerScreen(
          autoOpenQueryPopup: autoOpen,
          onAutoOpenConsumed: onConsumed,
          attachListener:
              ({
                required queryProvider,
                required role,
                required phone,
                required isActive,
              }) => null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(dismissCustomMessage);

  testWidgets('shows the advocate and the queries in counted tabs', (
    tester,
  ) async {
    final queries = _QueryProvider()
      ..upsertQueryInCache(
        _query('1', '[Loan Settlement] [TODAY (URGENT)] Older', 20),
      )
      ..upsertQueryInCache(_query('2', 'Newer', 10))
      ..upsertQueryInCache(_query('3', 'Answered one', 30, remark: 'All done'));
    await _pump(tester, queries);

    expect(find.text('Your assigned advocate'), findsOneWidget);
    expect(find.text('Adv. Test'), findsOneWidget);
    expect(queries.fetched, ['resolved', 'pending']);
    expect(find.text('Pending 2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Newer')).dy,
      lessThan(tester.getTopLeft(find.text('Older')).dy),
    );
    expect(find.text('Answered one'), findsNothing);

    await tester.tap(find.text('Resolved 1'));
    await tester.pumpAndSettle();
    expect(queries.fetched.last, 'resolved');
    expect(find.text('Answered one'), findsOneWidget);
    expect(find.text('Verified Expert Remark'), findsOneWidget);
    expect(find.text('All done', findRichText: true), findsOneWidget);
    expect(find.text('Adv. Test · Advocate'), findsOneWidget);
    expect(find.text('Newer'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ask a new query sends from the pop-up and shows Pending', (
    tester,
  ) async {
    final queries = _QueryProvider()
      ..upsertQueryInCache(_query('1', 'Answered one', 30, remark: 'All done'));
    await _pump(tester, queries);
    expect(find.text('No pending queries.'), findsOneWidget);
    await tester.tap(find.text('Resolved 1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ask a new query'));
    await tester.pumpAndSettle();
    expect(find.text('Talk to a Lawyer'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'My question');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Query'));
    await tester.pumpAndSettle();

    expect(queries.sent, ['My question']);
    expect(find.text('Talk to a Lawyer'), findsNothing);
    expect(queries.fetched.last, 'pending');
    expect(find.text('No pending queries.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens the pop-up by itself when asked to', (tester) async {
    var consumed = 0;
    await _pump(
      tester,
      _QueryProvider(),
      autoOpen: true,
      onConsumed: () => consumed++,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Talk to a Lawyer'), findsOneWidget);
    expect(consumed, 1);
  });

  testWidgets('says so when no advocate is assigned or it fails to load', (
    tester,
  ) async {
    await _pump(
      tester,
      _QueryProvider(),
      info: _UserInfoProvider(
        UserCompleteInfoModel.fromJson({'alloc_adv': 'N/A'}),
      ),
    );
    expect(find.text('Not assigned yet'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(
      tester,
      _QueryProvider(),
      info: _UserInfoProvider(null, failure: 'offline'),
    );
    expect(find.text('Not available right now'), findsOneWidget);
  });
}
