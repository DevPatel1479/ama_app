import 'dart:convert';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_comment_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart'
    show buildAppPage, routeObserver;
import 'package:ama_legal_solutions/screens/features/ama/ama_screen.dart'
    show InlineCommentsSection;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class _FakeCommentApiService extends ApiService {
  int postCount = 0;
  int statusCodeToReturn = 201;

  @override
  Future<http.Response> post(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
  }) async {
    postCount++;
    if (statusCodeToReturn == 200 || statusCodeToReturn == 201) {
      return http.Response(
        jsonEncode({
          'id': 'comment_$postCount',
          'content': data['content'] ?? '',
          'commentedBy': data['commentedBy'] ?? 'Test User',
          'userRole': data['userRole'] ?? 'user',
          'phone': data['phone'] ?? '9999999999',
          'profileImgUrl': data['profileImgUrl'] ?? '',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        }),
        statusCodeToReturn,
      );
    }
    return http.Response(
      jsonEncode({'error': 'Comment limit reached. Try again after 4 hours.'}),
      statusCodeToReturn,
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    dotenv.loadFromString(envString: 'API_BASE_URL=https://example.test');
  });

  tearDown(() {
    dismissCustomMessage();
  });

  testWidgets(
    'showCustomMessage with GoRouter never locks Navigator across auto-dismiss, rapid repeats, back press, or router.go',
    (tester) async {
      final router = GoRouter(
        initialLocation: AppPathsForScreen.userHomePath,
        observers: [routeObserver],
        routes: [
          GoRoute(
            path: AppPathsForScreen.userHomePath,
            pageBuilder: (context, state) => buildAppPage(
              context: context,
              key: state.pageKey,
              wrapWithBackScope: false,
              child: HomeBackScope(
                child: Scaffold(
                  body: Column(
                    children: [
                      const Text('Home Screen'),
                      ElevatedButton(
                        key: const Key('go_ama'),
                        onPressed: () => AppNavigation.openTab(
                          context,
                          AppPathsForScreen.amaPath,
                        ),
                        child: const Text('AMA'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          GoRoute(
            path: AppPathsForScreen.amaPath,
            pageBuilder: (context, state) => buildAppPage(
              context: context,
              key: state.pageKey,
              child: Scaffold(
                body: Builder(
                  builder: (ctx) => Column(
                    children: [
                      const Text('AMA Screen'),
                      ElevatedButton(
                        key: const Key('post_comment'),
                        onPressed: () {
                          showCustomMessage(
                            ctx,
                            'Comment posted successfully',
                            false,
                          );
                        },
                        child: const Text('Post Comment'),
                      ),
                      ElevatedButton(
                        key: const Key('post_error'),
                        onPressed: () {
                          showCustomMessage(
                            ctx,
                            'Failed to post comment',
                            true,
                          );
                        },
                        child: const Text('Post Error'),
                      ),
                      ElevatedButton(
                        key: const Key('go_home'),
                        onPressed: () => AppNavigation.openTab(
                          ctx,
                          AppPathsForScreen.userHomePath,
                        ),
                        child: const Text('Home'),
                      ),
                      ElevatedButton(
                        key: const Key('go_back'),
                        onPressed: () => AppNavigation.goBack(ctx),
                        child: const Text('Back'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(platform: TargetPlatform.android),
        ),
      );

      await tester.tap(find.byKey(const Key('go_ama')));
      await tester.pumpAndSettle();

      // 1. Single toast & auto-dismiss (exact timing that crashed another_flushbar)
      await tester.tap(find.byKey(const Key('post_comment')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Comment posted successfully'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Comment posted successfully'), findsNothing);

      // 2. Rapid overlapping toasts (replaces active toast cleanly)
      await tester.tap(find.byKey(const Key('post_comment')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('post_error')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Failed to post comment'), findsOneWidget);
      expect(find.text('Comment posted successfully'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Failed to post comment'), findsNothing);

      // 3. Toast followed immediately by Back navigation
      await tester.tap(find.byKey(const Key('post_comment')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('go_back')));
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // 4. Toast followed immediately by router.go(Home)
      await tester.tap(find.byKey(const Key('go_ama')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('post_comment')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('go_home')));
      await tester.pumpAndSettle();
      expect(find.text('Home Screen'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'showCustomMessage inside a dialog followed immediately by Navigator.pop closes the dialog and keeps toast visible without Navigator lock',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                key: const Key('open_dialog'),
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogCtx) => AlertDialog(
                      title: const Text('Ask Dialog'),
                      actions: [
                        TextButton(
                          key: const Key('submit_and_pop'),
                          onPressed: () {
                            showCustomMessage(
                              dialogCtx,
                              'Question added successfully',
                              false,
                            );
                            Navigator.of(dialogCtx).pop();
                          },
                          child: const Text('Submit'),
                        ),
                      ],
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open_dialog')));
      await tester.pumpAndSettle();
      expect(find.text('Ask Dialog'), findsOneWidget);

      await tester.tap(find.byKey(const Key('submit_and_pop')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Dialog must actually be closed (previously Flushbar swallowed Navigator.pop!)
      expect(find.text('Ask Dialog'), findsNothing);
      // Toast must remain visible in the root Overlay
      expect(find.text('Question added successfully'), findsOneWidget);

      // Auto-dismisses cleanly with zero Navigator assertions
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Question added successfully'), findsNothing);
    },
  );

  testWidgets(
    'Posting multiple comments via InlineCommentsSection and CommentProvider works cleanly with zero Navigator errors',
    (tester) async {
      final fakeApi = _FakeCommentApiService();
      final commentProvider = CommentProvider(apiService: fakeApi);
      final deleteCommentProvider = DeleteCommentProvider();
      int countDeltaTotal = 0;

      final router = GoRouter(
        initialLocation: AppPathsForScreen.amaPath,
        observers: [routeObserver],
        routes: [
          GoRoute(
            path: AppPathsForScreen.amaPath,
            pageBuilder: (context, state) => buildAppPage(
              context: context,
              key: state.pageKey,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: InlineCommentsSection(
                    questionId: 'q_123',
                    userName: 'Harsh',
                    userRole: 'user',
                    userPhone: '9999999999',
                    profileImgUrl: '',
                    onCommentCountDelta: (delta) => countDeltaTotal += delta,
                    onClose: () {},
                  ),
                ),
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CommentProvider>.value(
              value: commentProvider,
            ),
            ChangeNotifierProvider<DeleteCommentProvider>.value(
              value: deleteCommentProvider,
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: ThemeData(platform: TargetPlatform.android),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Post 3 comments back-to-back
      for (int i = 1; i <= 3; i++) {
        await tester.enterText(
          find.byType(TextField),
          'Helpful legal comment $i',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.text('Helpful legal comment $i', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Comment posted successfully'), findsOneWidget);
      }

      expect(countDeltaTotal, 3);
      expect(fakeApi.postCount, 3);

      // Post a rate-limited (429) comment
      fakeApi.statusCodeToReturn = 429;
      await tester.enterText(find.byType(TextField), 'Fourth comment');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        find.text('Comment limit reached. Try again after 4 hours.'),
        findsOneWidget,
      );

      // Tap toast to dismiss early
      await tester.tap(
        find.text('Comment limit reached. Try again after 4 hours.'),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Comment limit reached. Try again after 4 hours.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'showCustomMessage safely defers during build phase and ignores unmounted context',
    (tester) async {
      BuildContext? capturedContext;
      bool triggeredInBuild = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                capturedContext = context;
                if (!triggeredInBuild) {
                  triggeredInBuild = true;
                  showCustomMessage(context, 'Deferred build toast', false);
                }
                return const Text('Host');
              },
            ),
          ),
        ),
      );

      // Post-frame callback inserts toast cleanly without setState-during-build error
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Deferred build toast'), findsOneWidget);

      // Swipe up to dismiss
      await tester.drag(
        find.text('Deferred build toast'),
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      expect(find.text('Deferred build toast'), findsNothing);

      // Unmount tree and verify calling showCustomMessage with stale context is a safe no-op
      await tester.pumpWidget(const SizedBox.shrink());
      await showCustomMessage(capturedContext!, 'Should not crash', true);
      await tester.pump();
    },
  );
}
