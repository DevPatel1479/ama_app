import 'dart:async';
import 'dart:ui';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/firebase/fcm/fcm_sync_token_manager.dart';
import 'package:ama_legal_solutions/firebase/fcm/firebase_messaging_service.dart';
import 'package:ama_legal_solutions/firebase/firebase_options.dart';
import 'package:ama_legal_solutions/login_status_sync/login_status_sync.dart';
import 'package:ama_legal_solutions/provider/ama/ama_leads_provider.dart';
import 'package:ama_legal_solutions/provider/ama/answer_provider.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_question_provider.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/billcut/billcut_leads_provider.dart';
import 'package:ama_legal_solutions/provider/client/check_service_type_provider.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/images/realtime_image_provider.dart';
import 'package:ama_legal_solutions/provider/leading_organisation/leading_organisation_slider_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_history_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/scheduled_notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/weekly_client_count_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/qr/qr_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/resolve_query_provider.dart';
import 'package:ama_legal_solutions/provider/resolve_query/query_remarks_provider.dart';
import 'package:ama_legal_solutions/provider/services/service_provider.dart';
import 'package:ama_legal_solutions/provider/teams/team_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/user_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:ama_legal_solutions/screens/onboarding/splash_screen.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:ama_legal_solutions/utils/notification_navigation_helper.dart';
import 'package:ama_legal_solutions/utils/session_cleanup.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';

String _formatFirestoreRoleDocId(String rawPhone) {
  final digits = rawPhone.trim().replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.length == 12 && digits.startsWith('91')) {
    return digits;
  }
  return '91$digits';
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global Flutter framework & asynchronous error boundaries
  FlutterError.onError = (FlutterErrorDetails details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    } else {
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    if (kDebugMode) {
      debugPrint('Unhandled platform error: $error\n$stack');
    } else {
      debugPrint('Unhandled platform error: ${error.runtimeType}');
    }
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    if (kDebugMode) {
      return ErrorWidget(details.exception);
    }
    return const Material(
      color: Color(0xFF121417),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Something went wrong rendering this view. Please restart or go back.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ),
      ),
    );
  };

  // Register centralized provider reset callback so logout never bleeds PII
  LoginProvider.onLogoutCleanup = resetUserSessionProviders;

  // Make app truly immersive (behind home indicator)
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  ThemeProvider themeProvider;
  try {
    themeProvider = await ThemeProvider.create();
  } catch (e) {
    if (kDebugMode) {
      debugPrint('ThemeProvider init fallback: $e');
    }
    themeProvider = ThemeProvider();
  }

  runApp(AmaAppBootstrap(themeProvider: themeProvider));
}

class _BootstrappedServices {
  final UserProvider userProvider;
  final RealTimeRoleProvider realTimeRoleProvider;
  final LoginProvider loginProvider;
  final String initialRoute;
  final bool firebaseReady;

  const _BootstrappedServices({
    required this.userProvider,
    required this.realTimeRoleProvider,
    required this.loginProvider,
    required this.initialRoute,
    required this.firebaseReady,
  });
}

/// Immediately mounts the live Editorial Curtain [SplashScreen] on Frame 1
/// while running dotenv, Firebase, auth-state, and role initialization in the
/// background. Once the reveal reaches its calm hold phase, mounts the full
/// [MultiProvider] + [AmaLegalSolutionsApp] silently underneath and smoothly
/// cross-dissolves the splash away — zero black screen and zero animation jank.
class AmaAppBootstrap extends StatefulWidget {
  final ThemeProvider themeProvider;

  const AmaAppBootstrap({super.key, required this.themeProvider});

  @override
  State<AmaAppBootstrap> createState() => _AmaAppBootstrapState();
}

class _AmaAppBootstrapState extends State<AmaAppBootstrap> {
  final Completer<void> _readyToExit = Completer<void>();

  _BootstrappedServices? _services;
  bool _holdPhaseReached = false;
  bool _mountMainApp = false;
  bool _splashDismissed = false;
  String? _lastSyncedRole;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrapServices());
  }

  @override
  void dispose() {
    _services?.loginProvider.dispose();
    _services?.realTimeRoleProvider.dispose();
    _services?.userProvider.dispose();
    super.dispose();
  }

  Future<void> _bootstrapServices() async {
    final userProvider = UserProvider();
    final realTimeRoleProvider = RealTimeRoleProvider();
    final loginProvider = LoginProvider();
    bool firebaseReady = false;
    String destination = AppPathsForScreen.acceptPolicyPath;

    try {
      try {
        await dotenv.load(fileName: 'app.env');
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error loading app.env: $e');
        }
      }

      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        }
        firebaseReady = Firebase.apps.isNotEmpty;
        if (firebaseReady) {
          FirebaseMessaging.onBackgroundMessage(
            firebaseMessagingBackgroundHandler,
          );
        }
      } catch (e) {
        firebaseReady = Firebase.apps.isNotEmpty;
        if (kDebugMode) {
          debugPrint('Firebase init warning: $e');
        }
      }

      await userProvider.loadUserRole();

      final savedName = await LocalStorageHelper.getString('userName');
      final savedEmail = await LocalStorageHelper.getString('userEmail');
      updateGlobalUserName(savedName);
      updateGlobalUserEmail(savedEmail);

      final isLoggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      final savedPhone = (await LocalStorageHelper.getString('userPhone') ?? '')
          .trim();
      final isTestAccount = LoginProvider.isReviewTestPhone(savedPhone);
      if (isLoggedIn && savedPhone.isNotEmpty && !isTestAccount) {
        LoginStatusSyncService.syncLoginStatusIfNeeded(savedPhone);
      }

      final initialRole =
          (await LocalStorageHelper.getString('userRole') ?? 'N/A')
              .trim()
              .toLowerCase();

      if (initialRole == 'guest') {
        realTimeRoleProvider.setGuestRole();
      } else if (isLoggedIn && isTestAccount) {
        realTimeRoleProvider.setTesterRole();
      } else if (firebaseReady && isLoggedIn && savedPhone.isNotEmpty) {
        final docId = _formatFirestoreRoleDocId(savedPhone);
        if (docId.isNotEmpty) {
          realTimeRoleProvider.startRoleListener(docId);
        }
      }

      destination = await _resolveInitialDestination(
        isLoggedIn: isLoggedIn,
        userProvider: userProvider,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Bootstrap recovery fallback triggered: $e');
      }
      destination = AppPathsForScreen.acceptPolicyPath;
    }

    if (!mounted) {
      loginProvider.dispose();
      realTimeRoleProvider.dispose();
      userProvider.dispose();
      return;
    }

    _services = _BootstrappedServices(
      userProvider: userProvider,
      realTimeRoleProvider: realTimeRoleProvider,
      loginProvider: loginProvider,
      initialRoute: destination,
      firebaseReady: firebaseReady,
    );
    _maybeMountMainApp();
  }

  Future<String> _resolveInitialDestination({
    required bool isLoggedIn,
    required UserProvider userProvider,
  }) async {
    final bool? isGuestLoggedOut = await LocalStorageHelper.getBool(
      'isGuestLoggedOut',
    );
    final bool? isNormalUser = await LocalStorageHelper.getBool('isNormalUser');
    final bool? isPolicyAccepted = await LocalStorageHelper.getBool(
      'isAcceptedPolicy',
    );
    final String savedRole =
        (await LocalStorageHelper.getString('userRole') ?? '')
            .trim()
            .toLowerCase();

    if (isLoggedIn) {
      return AppPathsForScreen.userHomePath;
    }
    if (isPolicyAccepted != true) {
      return AppPathsForScreen.acceptPolicyPath;
    }
    if (isGuestLoggedOut == true || isNormalUser == true) {
      return AppPathsForScreen.logInPath;
    }

    if (savedRole == 'guest') {
      await userProvider.loadUserRole();
      updateGlobalUserName('Guest User');
      updateGlobalUserEmail('guest@gmail.com');
      return AppPathsForScreen.userHomePath;
    }

    return AppPathsForScreen.logInPath;
  }

  void _onSplashHoldPhaseReached() {
    if (_holdPhaseReached) return;
    _holdPhaseReached = true;
    _maybeMountMainApp();
  }

  void _maybeMountMainApp() {
    if (_mountMainApp || !_holdPhaseReached || _services == null) return;
    initAppRouter(
      loginProvider: _services!.loginProvider,
      realTimeRoleProvider: _services!.realTimeRoleProvider,
      initialLocation: _services!.initialRoute,
    );
    setState(() {
      _mountMainApp = true;
    });

    // Give the mounted destination screen one painted frame underneath before
    // letting the Editorial Curtain splash begin its smooth 300ms fade-out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_readyToExit.isCompleted) {
        _readyToExit.complete();
      }
    });
  }

  void _onSplashExitComplete() {
    if (!mounted || _splashDismissed) return;
    setState(() {
      _splashDismissed = true;
    });
  }

  Widget _buildMainApp(_BootstrappedServices services) {
    return KeyedSubtree(
      key: const ValueKey('ama_main_app_root'),
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<LoginProvider>.value(
            value: services.loginProvider,
          ),
          ChangeNotifierProvider<ThemeProvider>.value(
            value: widget.themeProvider,
          ),
          ChangeNotifierProvider<UserProvider>.value(
            value: services.userProvider,
          ),
          ChangeNotifierProvider<RealTimeRoleProvider>.value(
            value: services.realTimeRoleProvider,
          ),
          ChangeNotifierProvider(
            create: (_) => LeadingOrganisationSliderProvider()..init(),
          ),
          ChangeNotifierProxyProvider<
            RealTimeRoleProvider,
            RealtimeNotificationProvider
          >(
            create: (_) => RealtimeNotificationProvider(),
            update: (_, roleProvider, notificationProvider) {
              final provider =
                  notificationProvider ?? RealtimeNotificationProvider();
              final currentRole = roleProvider.role;
              // Never mutate/notify synchronously during widget build, and
              // avoid wiping persisted unread state while initial role is null.
              if (currentRole != null && currentRole != _lastSyncedRole) {
                _lastSyncedRole = currentRole;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  provider.onRoleChanged(currentRole);
                });
              }
              return provider;
            },
          ),
          ChangeNotifierProvider(create: (_) => ServicesProvider()),
          ChangeNotifierProvider(create: (_) => RealtimeImageProvider()),
          ChangeNotifierProvider(create: (_) => DeleteQuestionProvider()),
          ChangeNotifierProvider(create: (_) => DeleteCommentProvider()),
          ChangeNotifierProvider(
            create: (_) => TeamProvider(apiService: ApiService()),
          ),
          ChangeNotifierProvider(
            create: (_) => QueryRemarksProvider(apiService: ApiService()),
          ),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => CheckServiceTypeProvider()),
          ChangeNotifierProvider(
            create: (_) => ScheduledNotificationProvider(),
          ),
          ChangeNotifierProvider(create: (_) => UserInfoProvider()),
          ChangeNotifierProvider(create: (_) => QueryProvider()),
          ChangeNotifierProvider(
            create: (_) => QuestionProvider(apiService: ApiService()),
          ),
          ChangeNotifierProvider(
            create: (_) => CommentProvider(apiService: ApiService()),
          ),
          ChangeNotifierProvider(create: (_) => AmaLeadsProvider()),
          ChangeNotifierProvider(create: (_) => BillCutLeadsProvider()),
          ChangeNotifierProvider(create: (_) => RemarksProvider()),
          ChangeNotifierProvider(create: (_) => ResolveQueryProvider()),
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider(create: (_) => AnswerProvider()),
          ChangeNotifierProvider(create: (_) => WeeklyClientCountProvider()),
          ChangeNotifierProvider(create: (_) => NotificationHistoryProvider()),
          ChangeNotifierProvider(create: (_) => QrProvider()),
        ],
        child: AmaLegalSolutionsApp(firebaseReady: services.firebaseReady),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.themeProvider.isDarkMode;

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        if (_mountMainApp && _services != null) _buildMainApp(_services!),
        if (!_splashDismissed)
          MaterialApp(
            key: const ValueKey('ama_live_splash_overlay'),
            debugShowCheckedModeBanner: false,
            color: Colors.transparent,
            theme: buildAppTheme(isDark: false).copyWith(
              scaffoldBackgroundColor: Colors.transparent,
              canvasColor: Colors.transparent,
            ),
            darkTheme: buildAppTheme(isDark: true).copyWith(
              scaffoldBackgroundColor: Colors.transparent,
              canvasColor: Colors.transparent,
            ),
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, _) => SplashScreen(
              isDarkOverride: isDark,
              autoNavigate: false,
              readyToExit: _readyToExit.future,
              onHoldPhaseReached: _onSplashHoldPhaseReached,
              onExitComplete: _onSplashExitComplete,
            ),
          ),
      ],
    );
  }
}

class AmaLegalSolutionsApp extends StatefulWidget {
  final bool firebaseReady;

  const AmaLegalSolutionsApp({super.key, this.firebaseReady = true});

  @override
  State<AmaLegalSolutionsApp> createState() => _AmaLegalSolutionsAppState();
}

class _AmaLegalSolutionsAppState extends State<AmaLegalSolutionsApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LoginProvider>().initialize(context);
      context.read<LoginProvider>().checkSession(context);
      unawaited(_initRealtimeNotifications());
      unawaited(_initMessagingAndDeepLink());
    });
  }

  Future<void> _initMessagingAndDeepLink() async {
    if (widget.firebaseReady) {
      await FirebaseMessagingService.instance.initialize();
      FcmSyncTokenManager().start();
    }
    _consumePendingDeepLink();
  }

  Future<void> _initRealtimeNotifications() async {
    if (!widget.firebaseReady) return;
    try {
      final bool isLoggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      if (!isLoggedIn) return;

      final String userRole =
          (await LocalStorageHelper.getString('userRole') ?? 'guest')
              .trim()
              .toLowerCase();
      if (userRole.isEmpty || userRole == 'guest' || !mounted) return;

      final provider = Provider.of<RealtimeNotificationProvider>(
        context,
        listen: false,
      );
      await provider.restoreUnreadState();
      provider.startListening(userRole);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Notification listener init skipped: $e');
      }
    }
  }

  void _consumePendingDeepLink({int retries = 5}) {
    if (!mounted || pendingDeepLink == null) return;
    if (isRouterReady) {
      final link = pendingDeepLink!;
      pendingDeepLink = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isRouterReady) {
          AppNavigation.openDeepLink(link);
        }
      });
    } else if (retries > 0) {
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (mounted) {
          _consumePendingDeepLink(retries: retries - 1);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<LoginProvider>().checkSession(context);
      _consumePendingDeepLink();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    return MaterialApp.router(
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(isDark: false),
      darkTheme: buildAppTheme(isDark: true),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
    );
  }
}
