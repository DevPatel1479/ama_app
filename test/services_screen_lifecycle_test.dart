import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/custom_widgets/custom_ama_screen_widgets.dart';
import 'package:ama_legal_solutions/custom_widgets/feedback_bottom_sheet.dart';
import 'package:ama_legal_solutions/custom_widgets/resolve_query_bottom_sheet.dart';
import 'package:ama_legal_solutions/models/check_service_type_response_model.dart';
import 'package:ama_legal_solutions/models/comments_model.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/models/services_model.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/client/check_service_type_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/resolve_query_provider.dart';
import 'package:ama_legal_solutions/provider/services/service_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart' show buildAppPage;
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_services_screen.dart';
import 'package:ama_legal_solutions/screens/features/services/services_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeServicesProvider extends ChangeNotifier implements ServicesProvider {
  @override
  bool get loading => false;

  @override
  String? get errorMessage => null;

  @override
  void retry() {}

  @override
  List<ServiceModel> get services => [
    ServiceModel(
      id: '1',
      title: 'Loan Settlement',
      preview: 'Negotiate & settle overdue loans',
      description: 'Full loan settlement representation.',
      order: 1,
      isActive: true,
    ),
    ServiceModel(
      id: '2',
      title: 'Banking & Finance',
      preview: 'Account freeze & NBFC disputes',
      description: 'Banking legal advice.',
      order: 2,
      isActive: true,
    ),
  ];
}

class _FakeRoleProvider extends ChangeNotifier implements RealTimeRoleProvider {
  String? _role;
  _FakeRoleProvider(this._role);

  @override
  String? get role => _role;

  @override
  String? get actualRole => _role;

  @override
  void setGuestRole() {
    _role = 'guest';
    notifyListeners();
  }

  @override
  void startRoleListener(String docId) {}

  @override
  void stop() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCheckServiceTypeProvider extends ChangeNotifier
    implements CheckServiceTypeProvider {
  _FakeCheckServiceTypeProvider({this.activeServiceType});

  final String? activeServiceType;

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  bool get isLoanSettlement =>
      activeServiceType?.toLowerCase().contains('loan') ?? false;

  @override
  CheckServiceTypeResponseModel? get response => activeServiceType == null
      ? null
      : CheckServiceTypeResponseModel(
          success: true,
          message: 'OK',
          isLoanSettlement: isLoanSettlement,
          serviceType: activeServiceType!,
        );

  @override
  Future<bool> checkServiceType(
    BuildContext context,
    String phone, {
    bool silent = false,
  }) async => true;

  @override
  void clear() {}
}

class _FakeQueryProvider extends ChangeNotifier implements QueryProvider {
  bool _isLoading = false;
  bool _isFileDisputeLoading = false;
  String? _successMessage;
  int submitCount = 0;
  String? lastQueryText;
  String? lastSelectedService;

  @override
  bool get isLoading => _isLoading;

  @override
  bool get isFileDisputeLoading => _isFileDisputeLoading;

  @override
  String? get successMessage => _successMessage;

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
    _isLoading = true;
    _isFileDisputeLoading = fileDispute == true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    submitCount++;
    lastQueryText = queryText;
    lastSelectedService = selectedService;
    _isLoading = false;
    _isFileDisputeLoading = false;
    _successMessage = customSuccessMessage ?? 'Submitted!';
    notifyListeners();
    if (showSuccessToast && context.mounted) {
      showCustomMessage(context, _successMessage!, false);
    }
    return true;
  }

  @override
  bool get isFetchingMore => false;

  @override
  set isFetchingMore(bool value) {}

  @override
  String? get nextPageCursor => null;

  @override
  List<QueryModel> get pendingQueries => const [];

  @override
  List<QueryModel> get queries => const [];

  @override
  List<QueryModel> get resolvedQueries => const [];

  @override
  void clearAllCaches({String activeStatus = 'pending'}) {}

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
  }) async {}

  @override
  void removeQueryById(String id) {}

  @override
  void upsertQueryInCache(QueryModel q) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResolveQueryProvider extends ChangeNotifier
    implements ResolveQueryProvider {
  bool _loading = false;
  String? lastRemarks;
  int resolveCount = 0;

  @override
  bool get isLoading => _loading;

  @override
  Future<bool> resolveQuery({
    required BuildContext context,
    required String operatorRole,
    required String operatorName,
    String? operatorPhone,
    required String queryId,
    String? parentDocId,
    String? remarks,
  }) async {
    _loading = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    resolveCount++;
    lastRemarks = remarks;
    _loading = false;
    notifyListeners();
    if (context.mounted) {
      showCustomMessage(context, 'Query resolved', false);
    }
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCommentProvider extends CommentProvider {
  _FakeCommentProvider() : super(apiService: ApiService());

  int postedCount = 0;
  final List<Comment> _fakeComments = [];

  @override
  List<Comment> get comments => _fakeComments;

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  bool get hasMore => false;

  @override
  void clearExistingComments() {
    _fakeComments.clear();
    notifyListeners();
  }

  @override
  Future<void> fetchComments(
    String questionId, {
    int limit = 10,
    bool reset = false,
  }) async {}

  @override
  Future<bool> postComment({
    required BuildContext context,
    required String questionId,
    required String content,
    required String commentedBy,
    String? userRole,
    String? phone,
    String? profileImgUrl,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    postedCount++;
    _fakeComments.insert(
      0,
      Comment(
        id: 'c$postedCount',
        content: content,
        commentedBy: commentedBy,
        userRole: userRole ?? 'user',
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    notifyListeners();
    if (context.mounted) {
      showCustomMessage(context, 'Comment posted', false);
    }
    return true;
  }
}

class _FakeQuestion {
  _FakeQuestion({
    required this.userName,
    required this.content,
    required this.timestamp,
  });

  final String userName;
  final String content;
  final int timestamp;
  final String? profileImgUrl = null;
  final dynamic answer = null;
}

Future<Widget> _buildServicesApp({
  required String role,
  required GoRouter router,
  required _FakeQueryProvider queryProvider,
  String? clientActiveService,
}) async {
  SharedPreferences.setMockInitialValues({
    'userName': 'Test User',
    'userPhone': '9876543210',
    'userRole': role,
  });
  final themeProvider = await ThemeProvider.create();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
      ChangeNotifierProvider<RealTimeRoleProvider>.value(
        value: _FakeRoleProvider(role),
      ),
      ChangeNotifierProvider<ServicesProvider>.value(
        value: _FakeServicesProvider(),
      ),
      ChangeNotifierProvider<CheckServiceTypeProvider>.value(
        value: _FakeCheckServiceTypeProvider(
          activeServiceType: clientActiveService,
        ),
      ),
      ChangeNotifierProvider<QueryProvider>.value(value: queryProvider),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(platform: TargetPlatform.android),
    ),
  );
}

GoRouter _createRouter() {
  return GoRouter(
    initialLocation: AppPathsForScreen.userHomePath,
    routes: [
      GoRoute(
        path: AppPathsForScreen.userHomePath,
        name: AppScreenNames.userHome,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: Scaffold(
            body: ElevatedButton(
              key: const Key('open_services'),
              onPressed: () => AppNavigation.openTab(
                context,
                AppPathsForScreen.amaServicesPath,
              ),
              child: const Text('Open Services'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.amaServicesPath,
        name: AppScreenNames.amaServices,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: const ServicesScreen(),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.overviewCaseDeskPath,
        name: AppScreenNames.overviewCaseDeskScreen,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          wrapWithBackScope: false,
          child: const Scaffold(body: Center(child: Text('Casedesk Screen'))),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.signUpPath,
        name: AppScreenNames.signUp,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: const Scaffold(body: Center(child: Text('SignUp Screen'))),
        ),
      ),
      GoRoute(
        path: AppPathsForScreen.logInPath,
        name: AppScreenNames.logIn,
        pageBuilder: (context, state) => buildAppPage(
          context: context,
          key: state.pageKey,
          child: const Scaffold(body: Center(child: Text('Login Screen'))),
        ),
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    dismissCustomMessage();
  });

  testWidgets('1. Registered user submits Step 2 Hero form cleanly', (
    tester,
  ) async {
    final queryProvider = _FakeQueryProvider();
    addTearDown(queryProvider.dispose);
    final router = _createRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      await _buildServicesApp(
        role: 'user',
        router: router,
        queryProvider: queryProvider,
      ),
    );
    await tester.tap(find.byKey(const Key('open_services')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue with Loan Settlement'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Need settlement help');
    await tester.tap(find.text('Submit Request'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(queryProvider.submitCount, 1);
    expect(queryProvider.lastSelectedService, 'Loan Settlement');
    // Consultation requests keep the urgency tag for the legal team.
    expect(
      queryProvider.lastQueryText,
      '[TODAY (URGENT)] Need settlement help',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '2. Registered user repeatedly opens, types, dismisses, and submits Service Detail bottom sheet without _dependents.isEmpty or disposed controller errors',
    (tester) async {
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);
      final router = _createRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        await _buildServicesApp(
          role: 'user',
          router: router,
          queryProvider: queryProvider,
        ),
      );
      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();

      // Repeat open -> focus -> type -> submit 3 times
      for (int i = 1; i <= 3; i++) {
        await tester.scrollUntilVisible(
          find.text('Negotiate & settle overdue loans'),
          200,
        );
        await tester.tap(find.text('Negotiate & settle overdue loans'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('This Week'));
        await tester.pump();
        await tester.enterText(find.byType(TextField).last, 'Sheet query #$i');
        await tester.tap(find.text('Submit Request'));
        // Step through modal exit transition frames explicitly
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Open -> focus TextField -> dismiss via close icon
      await tester.tap(find.text('Negotiate & settle overdue loans'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Will cancel');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // Open -> focus TextField -> dismiss via system back
      await tester.tap(find.text('Negotiate & settle overdue loans'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Back dismiss');
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(queryProvider.submitCount, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '3. Guest taps Sign In in Service Detail bottom sheet and opens LoginRequiredDialog',
    (tester) async {
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);
      final router = _createRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        await _buildServicesApp(
          role: 'guest',
          router: router,
          queryProvider: queryProvider,
        ),
      );
      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Negotiate & settle overdue loans'),
        200,
      );
      await tester.tap(find.text('Negotiate & settle overdue loans'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Guest Name');
      await tester.enterText(find.byType(TextField).at(1), '9876543210');
      await tester.enterText(find.byType(TextField).at(2), 'Guest concern');
      await tester.tap(find.text('Sign In'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // Verify bottom sheet closed AND LoginRequiredDialog opened
      expect(find.text('Create free account'), findsOneWidget);
      expect(find.text('I already have an account'), findsOneWidget);

      await tester.tap(find.text('Create free account'));
      await tester.pumpAndSettle();
      expect(find.text('SignUp Screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '4. Guest taps Sign In in Step 2 Hero form and opens LoginRequiredDialog',
    (tester) async {
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);
      final router = _createRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        await _buildServicesApp(
          role: 'guest',
          router: router,
          queryProvider: queryProvider,
        ),
      );
      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with Loan Settlement'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Guest Name');
      await tester.enterText(find.byType(TextField).at(1), '9876543210');
      await tester.enterText(find.byType(TextField).at(2), 'Guest concern');
      await tester.tap(find.text('Sign In'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Create free account'), findsOneWidget);
      expect(find.text('I already have an account'), findsOneWidget);

      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();
      expect(find.text('Login Screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '5. Client with active service opens Casedesk from Service Detail sheet cleanly',
    (tester) async {
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);
      final router = _createRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        await _buildServicesApp(
          role: 'client',
          router: router,
          queryProvider: queryProvider,
          clientActiveService: 'Loan Settlement',
        ),
      );
      await tester.tap(find.byKey(const Key('open_services')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Negotiate & settle overdue loans'),
        200,
      );
      await tester.tap(find.text('Negotiate & settle overdue loans'));
      await tester.pumpAndSettle();

      expect(find.text('Enrolled Active Service'), findsOneWidget);
      await tester.tap(find.text('Casedesk ›'));
      await tester.pumpAndSettle();

      expect(find.text('Casedesk Screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final fromSheet in [false, true]) {
    testWidgets(
      '5${fromSheet ? 'b' : 'a'}. Active service ${fromSheet ? 'sheet' : 'hero form'} requires a description and sends it without tags',
      (tester) async {
        final queryProvider = _FakeQueryProvider();
        addTearDown(queryProvider.dispose);
        final router = _createRouter();
        addTearDown(router.dispose);
        const error = 'Please describe your query before sending.';

        await tester.pumpWidget(
          await _buildServicesApp(
            role: 'client',
            router: router,
            queryProvider: queryProvider,
            clientActiveService: 'Loan Settlement',
          ),
        );
        await tester.tap(find.byKey(const Key('open_services')));
        await tester.pumpAndSettle();

        if (fromSheet) {
          final row = find.text('Negotiate & settle overdue loans');
          await tester.scrollUntilVisible(row, 200);
          await tester.tap(row);
        } else {
          await tester.tap(find.text('Continue with Loan Settlement'));
        }
        await tester.pumpAndSettle();

        // Urgency is not sent for an active service, so it is not offered.
        expect(find.text('Today (Urgent)'), findsNothing);

        final send = find.text('Message Advocate');
        await tester.ensureVisible(send);
        await tester.enterText(find.byType(TextField).last, '   ');
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(find.text(error), findsOneWidget);
        expect(queryProvider.submitCount, 0);

        await tester.enterText(find.byType(TextField).last, ' I have a query ');
        await tester.pumpAndSettle();
        expect(find.text(error), findsNothing);

        await tester.ensureVisible(send);
        await tester.tap(send);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        expect(queryProvider.submitCount, 1);
        expect(queryProvider.lastQueryText, 'I have a query');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    '6. Repeated Services navigation, focus changes, and back pops leave no dangling dependencies',
    (tester) async {
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);
      final router = _createRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        await _buildServicesApp(
          role: 'user',
          router: router,
          queryProvider: queryProvider,
        ),
      );

      for (int i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('open_services')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Continue with Loan Settlement'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).last, 'Round $i');
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('open_services')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    '7. showRaiseQueryBottomSheet (dark_services_screen) submits and cancels without disposed controller errors',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'userName': 'Client User',
        'userPhone': '9876543210',
        'userRole': 'client',
      });
      final themeProvider = await ThemeProvider.create();
      final queryProvider = _FakeQueryProvider();
      addTearDown(queryProvider.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<QueryProvider>.value(value: queryProvider),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () =>
                        showRaiseQueryBottomSheet(context, 'Loan Settlement'),
                    child: const Text('Open Dark Query Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Submit flow
      await tester.tap(find.text('Open Dark Query Sheet'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Need urgent callback');
      await tester.tap(find.text('Submit'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(queryProvider.submitCount, 1);
      expect(tester.takeException(), isNull);

      // Cancel flow
      await tester.tap(find.text('Open Dark Query Sheet'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Cancel me');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '8. openResolveQueryBottomSheet disposes controller cleanly on submit and dismiss',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'userName': 'Advocate A',
        'userPhone': '9999999999',
        'userRole': 'advocate',
      });
      final themeProvider = await ThemeProvider.create();
      final resolveProvider = _FakeResolveQueryProvider();
      addTearDown(resolveProvider.dispose);

      final sampleQuery = QueryModel(
        id: 'q1',
        query: 'Sample legal query',
        submittedAt: 1700000000,
        status: 'pending',
        postedBy: 'Client',
        parentDocId: 'doc1',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<ResolveQueryProvider>.value(
              value: resolveProvider,
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () =>
                        openResolveQueryBottomSheet(context, sampleQuery),
                    child: const Text('Resolve Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Open -> toggle remark -> type -> submit
      await tester.tap(find.text('Resolve Sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Resolved with client');
      await tester.tap(find.text('Submit'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(resolveProvider.resolveCount, 1);
      expect(resolveProvider.lastRemarks, 'Resolved with client');
      expect(tester.takeException(), isNull);

      // Open -> toggle remark -> type -> close via back button
      await tester.tap(find.text('Resolve Sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Unsaved remark');
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '9. showFeedbackBottomSheet pops safely and shows SnackBar on host ScaffoldMessenger',
    (tester) async {
      final themeProvider = await ThemeProvider.create();

      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>.value(
          value: themeProvider,
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showFeedbackBottomSheet(context, 'u123'),
                    child: const Text('Open Feedback'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Feedback'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Great legal support');
      await tester.tap(find.text('Submit Feedback'));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '10. showAskDoubtBottomSheet disposes FocusNode cleanly on post and dismiss',
    (tester) async {
      final themeProvider = await ThemeProvider.create();
      final commentProvider = _FakeCommentProvider();
      addTearDown(commentProvider.dispose);

      final fakeQuestion = _FakeQuestion(
        userName: 'Aarav',
        content: 'How does loan settlement affect credit score?',
        timestamp: DateTime(2026, 1, 1).millisecondsSinceEpoch,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<CommentProvider>.value(
              value: commentProvider,
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAskDoubtBottomSheet(
                      context,
                      commentProvider,
                      'light',
                      'q1',
                      'Tester',
                      'user',
                      '9876543210',
                      '',
                      fakeQuestion,
                    ),
                    child: const Text('Open Comments'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      for (int i = 1; i <= 2; i++) {
        await tester.tap(find.text('Open Comments'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Comment #$i');
        await tester.tap(find.byIcon(Icons.send));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(commentProvider.postedCount, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
