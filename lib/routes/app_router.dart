import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/auth/signup_screen_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screen_helpers/accept_policy/accept_policy_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/app_complaint/delete_account_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/app_complaint/privacy_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/app_complaint/terms_and_conditions_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/auth_helper/login_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/auth_helper/signup_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/delete_account/delete_account_request_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/admin_ama_leads_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/advocate_casedesk_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/ama_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/ama_leads_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/ask_laywer_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/bank_details_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/casedesk_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/home_screen_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/live_case_status_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/meet_team_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/overview_casedesk_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/payment_view_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/raise_query_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/main_content_helper/services_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/onboarding_helper/splash_screen_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/portfolio_helper/portfolio_helper.dart';
import 'package:ama_legal_solutions/screen_helpers/profile_helper/profile_helper.dart';
import 'package:ama_legal_solutions/screens/notifications/dark_notification_history_screen.dart';
import 'package:ama_legal_solutions/screens/notifications/dark_notification_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

/// Builds a platform-native page so BOTH mobile swipe-back gestures and the
/// phone back button work consistently across every screen:
/// - iOS: [CupertinoPage] (native interactive edge swipe-back gesture)
/// - Android / other: [MaterialPage] (native Android back button + predictive
///   back edge-slide transition)
Page<void> buildAppPage({
  required BuildContext context,
  required LocalKey key,
  required Widget child,
  bool wrapWithBackScope = true,
  String fallbackPath = AppPathsForScreen.userHomePath,
}) {
  final wrappedChild = wrapWithBackScope
      ? AppBackScope(fallbackPath: fallbackPath, child: child)
      : child;

  final platform = Theme.of(context).platform;
  if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
    return CupertinoPage<void>(key: key, child: wrappedChild);
  }

  return MaterialPage<void>(key: key, child: wrappedChild);
}

/// Initial route used when [appRouter] is constructed.
/// [AmaAppBootstrap] sets this via [initAppRouter] right before mounting the
/// main app so the Editorial Curtain splash never plays twice.
String initialAppRoute = AppPathsForScreen.splashPath;

GoRouter? _appRouterInstance;

bool get isAppRouterInitialized => _appRouterInstance != null;

GoRouter get appRouter =>
    _appRouterInstance ??= createAppRouter(initialLocation: initialAppRoute);

/// Initializes the singleton [appRouter] with the single shared [LoginProvider]
/// and [RealTimeRoleProvider] instances owned by [AmaAppBootstrap].
GoRouter initAppRouter({
  required LoginProvider loginProvider,
  required RealTimeRoleProvider realTimeRoleProvider,
  required String initialLocation,
}) {
  initialAppRoute = initialLocation;
  _appRouterInstance?.dispose();
  _appRouterInstance = createAppRouter(
    initialLocation: initialLocation,
    loginProvider: loginProvider,
    realTimeRoleProvider: realTimeRoleProvider,
  );
  return _appRouterInstance!;
}

const Set<String> _adminOnlyPaths = {
  AppPathsForScreen.adminAmaLeadsPath,
  AppPathsForScreen.notificationHistoryPath,
};

const Set<String> _staffLeadsPaths = {AppPathsForScreen.amaLeadsPath};

const Set<String> _staffOrClientCaseDeskPaths = {
  AppPathsForScreen.caseDeskPath,
};

const Set<String> _authenticatedNonGuestPaths = {
  AppPathsForScreen.deleteAccountRequestPath,
  AppPathsForScreen.overviewCaseDeskPath,
  AppPathsForScreen.liveCaseStatusPath,
  AppPathsForScreen.bankDetailsPath,
  AppPathsForScreen.paymentViewPath,
  AppPathsForScreen.askLawyerPath,
  AppPathsForScreen.notificationPath,
  AppPathsForScreen.advocateCaseDeskPath,
};

/// Evaluates route access guards cleanly so it can be unit-tested directly.
String? evaluateAppRedirect({
  required String location,
  required bool isInitialized,
  required bool isLoggedIn,
  String? effectiveRole,
}) {
  if (!isInitialized) return null;

  final role = (effectiveRole ?? '').trim().toLowerCase();

  if (location == AppPathsForScreen.getStartedPath) {
    return (isLoggedIn && role != 'guest')
        ? AppPathsForScreen.userHomePath
        : AppPathsForScreen.logInPath;
  }

  if (isLoggedIn &&
      role != 'guest' &&
      location == AppPathsForScreen.logInPath) {
    return AppPathsForScreen.userHomePath;
  }

  if (_adminOnlyPaths.contains(location)) {
    if (!isLoggedIn || (role.isNotEmpty && role != 'admin')) {
      return AppPathsForScreen.userHomePath;
    }
  }

  if (_staffLeadsPaths.contains(location)) {
    if (!isLoggedIn ||
        (role.isNotEmpty &&
            !const {'admin', 'advocate', 'legal_expert'}.contains(role))) {
      return AppPathsForScreen.userHomePath;
    }
  }

  if (_staffOrClientCaseDeskPaths.contains(location)) {
    if (!isLoggedIn ||
        (role.isNotEmpty &&
            !const {
              'admin',
              'advocate',
              'legal_expert',
              'client',
            }.contains(role))) {
      return AppPathsForScreen.userHomePath;
    }
  }

  if (_authenticatedNonGuestPaths.contains(location)) {
    if (!isLoggedIn || role == 'guest') {
      return AppPathsForScreen.logInPath;
    }
  }

  return null;
}

GoRouter createAppRouter({
  required String initialLocation,
  LoginProvider? loginProvider,
  RealTimeRoleProvider? realTimeRoleProvider,
}) {
  final listenables = <Listenable>[
    if (loginProvider != null) loginProvider,
    if (realTimeRoleProvider != null) realTimeRoleProvider,
  ];

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: listenables.isEmpty
        ? null
        : Listenable.merge(listenables),
    redirect: (context, state) {
      if (loginProvider == null) return null;
      final role = realTimeRoleProvider?.role ?? loginProvider.role;
      return evaluateAppRedirect(
        location: state.matchedLocation,
        isInitialized: loginProvider.isInitialized,
        isLoggedIn: loginProvider.isLoggedIn,
        effectiveRole: role,
      );
    },
    errorBuilder: (context, state) => _RouteNotFoundScreen(uri: state.uri),
    observers: [routeObserver],
    routes: [
      // Splash
      GoRoute(
        path: AppPathsForScreen.splashPath,
        name: AppScreenNames.splash,
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            opaque: true,
            transitionDuration: Duration.zero,
            child: SplashScreenHelper.getScreen(context),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return child;
                },
          );
        },
      ),

      // Home (root destination with double-back-to-exit guard)
      GoRoute(
        path: AppPathsForScreen.userHomePath,
        name: AppScreenNames.userHome,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            wrapWithBackScope: false,
            child: const HomeBackScope(child: HomeScreenHelper()),
          );
        },
      ),

      // Legacy Get Started path permanently redirects to Login
      GoRoute(
        path: AppPathsForScreen.getStartedPath,
        name: AppScreenNames.getStarted,
        redirect: (context, state) => AppPathsForScreen.logInPath,
      ),

      // SignUp
      GoRoute(
        path: AppPathsForScreen.signUpPath,
        name: AppScreenNames.signUp,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            fallbackPath: AppPathsForScreen.logInPath,
            child: ChangeNotifierProvider(
              create: (_) => SignupProvider(),
              child: SignupScreenHelper.getScreen(context),
            ),
          );
        },
      ),

      // LogIn
      GoRoute(
        path: AppPathsForScreen.logInPath,
        name: AppScreenNames.logIn,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            wrapWithBackScope: false,
            child: LoginScreenHelper.getScreen(context),
          );
        },
      ),

      // User Account / Profile
      GoRoute(
        path: AppPathsForScreen.userAccountPath,
        name: AppScreenNames.userAccount,
        pageBuilder: (context, state) {
          final String name = state.uri.queryParameters["name"] ?? "";
          final String email = state.uri.queryParameters["email"] ?? "";
          final String profilePhoto =
              state.uri.queryParameters["profile_photo"] ?? "";
          final String role = state.uri.queryParameters["role"] ?? "";
          final String phone = state.uri.queryParameters["phone"] ?? "";

          final child = AppBackScope(
            child: ProfileScreenHelper.getScreen(
              context,
              name,
              email,
              profilePhoto,
              phone,
              role,
            ),
          );

          final platform = Theme.of(context).platform;
          if (platform == TargetPlatform.iOS ||
              platform == TargetPlatform.macOS) {
            return CupertinoPage<void>(key: state.pageKey, child: child);
          }

          return CustomTransitionPage(
            key: state.pageKey,
            opaque: true,
            transitionDuration: const Duration(milliseconds: 250),
            child: child,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  const begin = Offset(-1.0, 0.0);
                  const end = Offset.zero;
                  const curve = Curves.easeInOut;

                  final tween = Tween(
                    begin: begin,
                    end: end,
                  ).chain(CurveTween(curve: curve));

                  return SlideTransition(
                    position: animation.drive(tween),
                    child: child,
                  );
                },
          );
        },
      ),

      // Portfolio
      GoRoute(
        path: AppPathsForScreen.portfolioPath,
        name: AppScreenNames.portfolio,
        pageBuilder: (context, state) {
          final userRole = state.uri.queryParameters["userRole"] ?? "N/A";
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: PortfolioSreenHelper.getScreen(context, userRole),
          );
        },
      ),

      // AMA
      GoRoute(
        path: AppPathsForScreen.amaPath,
        name: AppScreenNames.ama,
        pageBuilder: (context, state) {
          final questionId = state.uri.queryParameters['questionId'];
          final commentId = state.uri.queryParameters['commentId'];
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: AmaScreenHelper.getScreen(
              context,
              tappedQuestionId: questionId,
              tappedCommentId: commentId,
            ),
          );
        },
      ),

      // CaseDesk
      GoRoute(
        path: AppPathsForScreen.caseDeskPath,
        name: AppScreenNames.caseDesk,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: CaseDeskScreenHelper.getScreen(context),
          );
        },
      ),

      // Advocate CaseDesk
      GoRoute(
        path: AppPathsForScreen.advocateCaseDeskPath,
        name: AppScreenNames.advocateCaseDesk,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: AdvocateCasedeskScreenHelper.getScreen(context),
          );
        },
      ),

      // AMA Services (manages its own 2-step PopScope + Home fallback)
      GoRoute(
        path: AppPathsForScreen.amaServicesPath,
        name: AppScreenNames.amaServices,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            wrapWithBackScope: false,
            child: ServicesScreenHelper.getScreen(context),
          );
        },
      ),

      // Raise Query
      GoRoute(
        path: AppPathsForScreen.raiseQueryPath,
        name: AppScreenNames.raiseQuery,
        pageBuilder: (context, state) {
          final String isQuestionPosting =
              state.uri.queryParameters["isQuestionPosting"] ?? "";
          final String isFilingDispute =
              state.uri.queryParameters["isFilingDispute"] ?? "";
          final bool questionPosting = isQuestionPosting == "true";
          final bool filingDispute = isFilingDispute == "true";
          final String? service = state.uri.queryParameters["service"];
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: RaiseQueryScreenHelper.getScreen(
              context,
              questionPosting,
              filingDispute,
              service,
            ),
          );
        },
      ),

      // Notifications
      GoRoute(
        path: AppPathsForScreen.notificationPath,
        name: AppScreenNames.notificationScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const NotificationScreen(),
          );
        },
      ),

      // Notification History
      GoRoute(
        path: AppPathsForScreen.notificationHistoryPath,
        name: AppScreenNames.notificationHistoryScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const NotificationHistoryScreen(),
          );
        },
      ),

      // Privacy Policy
      GoRoute(
        path: AppPathsForScreen.policyScreenPath,
        name: AppScreenNames.policyScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: PrivacyScreenHelper.getScreen(context),
          );
        },
      ),

      // Terms & Conditions
      GoRoute(
        path: AppPathsForScreen.termsAndConditionsPath,
        name: AppScreenNames.termsAndConditionsScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: TermsAndConditionsScreenHelper.getScreen(context),
          );
        },
      ),

      // Delete Account
      GoRoute(
        path: AppPathsForScreen.deleteAccountPath,
        name: AppScreenNames.deleteAccountScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: DeleteAccountScreenHelper.getScreen(context),
          );
        },
      ),

      // Accept Policy (onboarding root)
      GoRoute(
        path: AppPathsForScreen.acceptPolicyPath,
        name: AppScreenNames.acceptPolicyScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            wrapWithBackScope: false,
            child: AcceptPolicyScreenHelper.getScreen(context),
          );
        },
      ),

      // Delete Account Request
      GoRoute(
        path: AppPathsForScreen.deleteAccountRequestPath,
        name: AppScreenNames.deleteAccountRequestScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: DeleteAccountRequestScreenHelper.getScreen(context),
          );
        },
      ),

      // Client CaseDesk Overview
      GoRoute(
        path: AppPathsForScreen.overviewCaseDeskPath,
        name: AppScreenNames.overviewCaseDeskScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const OverviewCasedeskHelper(),
          );
        },
      ),

      // Payment View
      GoRoute(
        path: AppPathsForScreen.paymentViewPath,
        name: AppScreenNames.paymentViewScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const PaymentViewHelper(),
          );
        },
      ),

      // Live Case Status
      GoRoute(
        path: AppPathsForScreen.liveCaseStatusPath,
        name: AppScreenNames.liveCaseStatusScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const LiveCaseStatusHelper(),
          );
        },
      ),

      // Bank Details
      GoRoute(
        path: AppPathsForScreen.bankDetailsPath,
        name: AppScreenNames.bankDetailsScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const BankDetailsHelper(),
          );
        },
      ),

      // Ask Lawyer
      GoRoute(
        path: AppPathsForScreen.askLawyerPath,
        name: AppScreenNames.askLawyerScreen,
        pageBuilder: (context, state) {
          final openPopup = state.uri.queryParameters['openPopup'] == 'true';
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: AskLaywerHelper(autoOpenQueryPopup: openPopup),
          );
        },
      ),

      // Meet Team
      GoRoute(
        path: AppPathsForScreen.meetTeamPath,
        name: AppScreenNames.meetTeamScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: const MeetTeamHelper(),
          );
        },
      ),

      // Advocate AMA Leads
      GoRoute(
        path: AppPathsForScreen.amaLeadsPath,
        name: AppScreenNames.amaLeadsScreen,
        pageBuilder: (context, state) {
          final name = state.uri.queryParameters["name"] ?? "";
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: AmaLeadsScreenHelper.getScreen(context, name),
          );
        },
      ),

      // Admin AMA Leads
      GoRoute(
        path: AppPathsForScreen.adminAmaLeadsPath,
        name: AppScreenNames.adminAmaLeadsScreen,
        pageBuilder: (context, state) {
          return buildAppPage(
            context: context,
            key: state.pageKey,
            child: AdminAmaLeadsHelper.getScreen(context),
          );
        },
      ),
    ],
  );
}

class _RouteNotFoundScreen extends StatelessWidget {
  final Uri uri;

  const _RouteNotFoundScreen({required this.uri});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.explore_off_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'We could not find that page.',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => context.go(AppPathsForScreen.userHomePath),
                child: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
