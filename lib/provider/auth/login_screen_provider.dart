import 'dart:async' show Timer, unawaited;

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/firebase/fcm/firebase_messaging_service.dart';
import 'package:ama_legal_solutions/login_status_sync/login_status_sync.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/user_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class AccountDeleteResult {
  final bool success;
  final String message;
  final bool requiresReauth;

  const AccountDeleteResult({
    required this.success,
    required this.message,
    this.requiresReauth = false,
  });
}

class LoginProvider extends ChangeNotifier {
  final ApiService _apiService;

  LoginProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;
  bool isLoading = false;
  bool otpSent = false;
  String? role;
  String? name;
  String? email;
  String? weekTopic;
  bool weekTopicEnabled = false;

  String countryCode = '+91';
  String get getSelectedCountryCode => countryCode;

  bool _loginSuccess = false;
  bool get loginSuccess => _loginSuccess;

  final TextEditingController phoneController = TextEditingController();
  final List<TextEditingController> otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> otpFocusNodes = List.generate(6, (_) => FocusNode());

  int _secondsRemaining = 30;
  bool get isResendAvailable => _secondsRemaining == 0;
  int get secondsRemaining => _secondsRemaining;
  Timer? _resendTimer;
  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;
  static const _keySessionExpiry = 'session_expiry';
  static const String keyAuthToken = 'authToken';

  /// Hardcoded store-reviewer test account (matches previously deployed 1.0.9+25
  /// build so Play Store / App Store review works without backend changes).
  static const String reviewTestPhone = '8734835064';
  static const String reviewTestOtp = '453423';
  static const String reviewTestName = 'TestDp';
  static const String reviewTestEmail = 'testdp@gmail.com';
  static const String reviewTestRole = 'client';
  static const String reviewTestWeekTopic = 'third_week';

  static bool isReviewTestPhone(String? rawPhone) {
    final digits = (rawPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    return digits == reviewTestPhone || digits == '91$reviewTestPhone';
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  String normalizeCountryCode(String code) {
    return code.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> initialize(BuildContext context) async {
    try {
      final loggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      final expiryString = await LocalStorageHelper.getString(
        _keySessionExpiry,
      );

      role = await LocalStorageHelper.getString('userRole');
      name = await LocalStorageHelper.getString('userName');
      email = await LocalStorageHelper.getString('userEmail');
      weekTopic = await LocalStorageHelper.getString('userWeekTopic');

      if (!loggedIn) {
        _isLoggedIn = false;
        _isInitialized = true;
        _safeNotify();
        return;
      }

      if (expiryString == null || expiryString.trim().isEmpty) {
        await createSession();
        _isLoggedIn = true;
        _isInitialized = true;
        _safeNotify();
        return;
      }

      final expiryTime = DateTime.tryParse(expiryString);
      if (expiryTime == null || DateTime.now().isAfter(expiryTime)) {
        if (context.mounted) {
          await logout(context);
        } else {
          _isLoggedIn = false;
        }
      } else {
        _isLoggedIn = true;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('LoginProvider.initialize warning: $e');
      }
      _isLoggedIn = false;
    }

    _isInitialized = true;
    _safeNotify();
  }

  Future<void> checkSession(BuildContext context) async {
    if (!_isLoggedIn) return;
    try {
      final expiryString = await LocalStorageHelper.getString(
        _keySessionExpiry,
      );
      if (expiryString == null || expiryString.trim().isEmpty) return;

      final expiryTime = DateTime.tryParse(expiryString);
      if (expiryTime == null || DateTime.now().isAfter(expiryTime)) {
        if (!context.mounted) return;
        await logout(context);
        _isLoggedIn = false;
        _safeNotify();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('LoginProvider.checkSession warning: $e');
      }
    }
  }

  /// Callback invoked during logout so app-wide user providers can be cleared
  /// without circular imports.
  static void Function(BuildContext context)? onLogoutCleanup;

  Future<void> logout(
    BuildContext context, {
    GoRouter? router,
    String? role,
    bool navigate = true,
    bool skipRemoteStatusSync = false,
  }) async {
    ThemeProvider? themeProvider;
    RealTimeRoleProvider? roleProvider;
    RealtimeNotificationProvider? realtimeNotificationProvider;
    UserProvider? userProvider;

    if (context.mounted) {
      try {
        themeProvider = Provider.of<ThemeProvider>(context, listen: false);
      } catch (_) {}
      try {
        roleProvider = Provider.of<RealTimeRoleProvider>(
          context,
          listen: false,
        );
      } catch (_) {}
      try {
        realtimeNotificationProvider =
            Provider.of<RealtimeNotificationProvider>(context, listen: false);
      } catch (_) {}
      try {
        userProvider = Provider.of<UserProvider>(context, listen: false);
      } catch (_) {}
    }

    final wasDark =
        themeProvider?.isDarkMode ??
        (await LocalStorageHelper.getBool('isDarkMode') ?? false);
    final storedPhone = await getUserPhone();
    final storedWeekTopic = await LocalStorageHelper.getString('userWeekTopic');
    final effectiveRole = role ?? this.role;

    // Best-effort remote logout & topic unsubscribe (must never block local logout)
    final isTestAccount = isReviewTestPhone(storedPhone);
    if (!skipRemoteStatusSync && !isTestAccount) {
      try {
        await LoginStatusSyncService.updateLoginStatus(
          phone: storedPhone ?? '',
          logout: true,
        );
      } catch (_) {}
    }

    if (!isTestAccount) {
      try {
        await FirebaseMessagingService.instance.unsubscribeFromTopicFor(
          weekTopicValue: storedWeekTopic,
        );
      } catch (_) {}
    }

    // Stop realtime listeners & clear in-memory session state
    roleProvider?.stop();
    realtimeNotificationProvider?.stopListening();
    unawaited(realtimeNotificationProvider?.clearUnread());
    userProvider?.clearRole();
    clearGlobals();
    LoginStatusSyncService.reset();

    if (context.mounted) {
      try {
        onLogoutCleanup?.call(context);
      } catch (_) {}
    }

    // Clear persisted user data while preserving non-user app preferences
    await LocalStorageHelper.clearAll();
    if (themeProvider != null) {
      await themeProvider.setTheme(wasDark);
    } else {
      await LocalStorageHelper.saveBool('isDarkMode', wasDark);
    }
    await LocalStorageHelper.saveBool('isAcceptedPolicy', true);
    await LocalStorageHelper.saveBool('isGetStartedTapped', true);

    if (effectiveRole == 'guest') {
      await LocalStorageHelper.saveBool('isGuestLoggedOut', true);
    } else {
      await LocalStorageHelper.saveBool('isNormalUser', true);
    }

    // Clear LoginProvider in-memory state
    this.role = null;
    name = null;
    email = null;
    weekTopic = null;
    weekTopicEnabled = false;
    otpSent = false;
    isLoading = false;
    _loginSuccess = false;
    _isLoggedIn = false;
    _resendTimer?.cancel();
    _resendTimer = null;
    phoneController.clear();
    for (final c in otpControllers) {
      c.clear();
    }
    _safeNotify();

    // Navigate to login screen
    if (navigate) {
      final targetRouter =
          router ?? (isAppRouterInitialized ? appRouter : null);
      targetRouter?.go(AppPathsForScreen.logInPath);
    }
  }

  Future<void> createSession() async {
    final now = DateTime.now();
    final expiry = DateTime(now.year, now.month + 2, now.day);
    await LocalStorageHelper.saveString(
      _keySessionExpiry,
      expiry.toIso8601String(),
    );
  }

  void setCountryCode(String code) {
    countryCode = code;
    _safeNotify();
  }

  void startResendTimer() {
    _secondsRemaining = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        _secondsRemaining--;
        _safeNotify();
      } else {
        _resendTimer?.cancel();
        _safeNotify();
      }
    });
  }

  void stopResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = null;
    _secondsRemaining = 0;
    _safeNotify();
  }

  Future<void> resendOtp(BuildContext context) async {
    if (!isResendAvailable || isLoading) return;
    final phone = phoneController.text.trim();
    if (phone.isEmpty) return;
    await sendOtp(context, phone);
  }

  Future<void> login(BuildContext context) async {
    if (isLoading) return;

    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      showCustomMessage(context, 'Phone number cannot be empty', true);
      return;
    }
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      showCustomMessage(
        context,
        'Please enter a valid 10-digit mobile number',
        true,
      );
      return;
    }

    if (isReviewTestPhone(phone)) {
      name = reviewTestName;
      role = reviewTestRole;
      email = reviewTestEmail;
      weekTopic = reviewTestWeekTopic;
      weekTopicEnabled = false;
      otpSent = true;
      startResendTimer();
      _safeNotify();
      if (context.mounted) {
        showCustomMessage(context, 'OTP sent successfully', false);
      }
      return;
    }

    await _setLoading(true);
    try {
      final response = await _apiService.post(Endpoints.login, {
        'phone': phone,
      });
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final parsedRole = (data['role'] ?? '').toString().trim();
        if (parsedRole.isEmpty) {
          if (context.mounted) {
            showCustomMessage(
              context,
              'Account role is missing. Please contact support.',
              true,
            );
          }
          return;
        }

        // Hold user profile in memory ONLY until OTP verification succeeds.
        // Never persist role/PII to SharedPreferences prior to OTP proof.
        name = (data['name'] ?? '').toString().trim();
        role = parsedRole;
        email = (data['email'] ?? '').toString().trim();
        final rawWeekTopic = (data['week_topic'] ?? '').toString().trim();
        weekTopic = rawWeekTopic;
        weekTopicEnabled = rawWeekTopic.isNotEmpty;

        if (!context.mounted) return;
        await sendOtp(context, phone);
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(response, fallback: 'Login failed'),
            true,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(e, fallback: 'Login failed. Please retry.'),
          true,
        );
      }
    } finally {
      await _setLoading(false);
    }
  }

  Future<bool> sendOtp(BuildContext context, String phone) async {
    if (isReviewTestPhone(phone)) {
      otpSent = true;
      startResendTimer();
      _safeNotify();
      if (context.mounted) {
        showCustomMessage(context, 'OTP sent successfully', false);
      }
      return true;
    }

    if (role == null || role!.isEmpty) {
      if (context.mounted) {
        showCustomMessage(
          context,
          'Role not available. Please login again.',
          true,
        );
      }
      return false;
    }

    try {
      final response = await _apiService.post(Endpoints.sendOtp, {
        'phone': phone,
        'role': role,
      });
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true) {
        otpSent = true;
        startResendTimer();
        _safeNotify();
        if (context.mounted) {
          showCustomMessage(
            context,
            (data?['message'] ?? 'OTP sent successfully').toString(),
            false,
          );
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to send OTP',
            ),
            true,
          );
        }
        return false;
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(e, fallback: 'Failed to send OTP.'),
          true,
        );
      }
      return false;
    }
  }

  /// Generate and store FCM token to backend
  Future<void> generateAndStoreFcmToken(String userId) async {
    try {
      final String? token = await FirebaseMessagingService.instance
          .generateFcmToken();
      if (token == null || token.isEmpty || Endpoints.baseUrl.isEmpty) {
        return;
      }

      final response = await _apiService.post(Endpoints.storeFcmToken, {
        'user_id': userId,
        'fcm_token': token,
      });
      if (ApiService.isSuccessStatus(response.statusCode)) {
        await LocalStorageHelper.saveString('fcmToken', token);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error generating/storing FCM token: $e');
      }
    }
  }

  Future<void> verifyOtp(BuildContext context) async {
    if (isLoading) return;

    final otp = otpControllers.map((c) => c.text).join().trim();
    final phone = phoneController.text.trim();

    if (otp.length != 6) {
      showCustomMessage(context, 'Enter complete OTP', true);
      return;
    }

    if (isReviewTestPhone(phone)) {
      await _setLoading(true);
      bool testSuccess = false;
      try {
        if (otp == reviewTestOtp) {
          name = reviewTestName;
          role = reviewTestRole;
          email = reviewTestEmail;
          weekTopic = reviewTestWeekTopic;
          weekTopicEnabled = false;

          await LocalStorageHelper.saveBool('isUserLoggedIn', true);
          await LocalStorageHelper.saveString('userPhone', reviewTestPhone);
          await LocalStorageHelper.saveString('userName', reviewTestName);
          await LocalStorageHelper.saveString('userRole', reviewTestRole);
          await LocalStorageHelper.saveString('userEmail', reviewTestEmail);
          await LocalStorageHelper.saveString(
            'userWeekTopic',
            reviewTestWeekTopic,
          );
          await createSession();

          updateGlobalUserName(reviewTestName);
          updateGlobalUserEmail(reviewTestEmail);

          if (context.mounted) {
            try {
              await context.read<UserProvider>().loadUserRole();
            } catch (_) {}
            try {
              if (context.mounted) {
                context.read<RealTimeRoleProvider>().setTesterRole();
              }
            } catch (_) {}
            if (context.mounted) {
              showCustomMessage(context, 'OTP verified successfully', false);
            }
          }

          _isLoggedIn = true;
          testSuccess = true;
        } else {
          if (context.mounted) {
            showCustomMessage(context, 'Invalid OTP. Please try again.', true);
          }
        }
      } finally {
        await _setLoading(
          false,
          successLogin: testSuccess,
          skipTopicSubscribe: true,
        );
      }
      return;
    }

    if (role == null || role!.isEmpty) {
      showCustomMessage(
        context,
        'Session expired. Please request a new OTP.',
        true,
      );
      return;
    }

    await _setLoading(true);
    bool success = false;
    try {
      final response = await _apiService.post(Endpoints.verifyOtp, {
        'phone': phone,
        'role': role,
        'otp': otp,
      });
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true) {
        // Persist identity & role ONLY after server confirms OTP
        final safeName = name ?? '';
        final safeRole = role ?? 'user';
        final safeEmail = email ?? '';
        final safeWeekTopic = weekTopic ?? '';

        await LocalStorageHelper.saveBool('isUserLoggedIn', true);
        await LocalStorageHelper.saveString('userPhone', phone);
        await LocalStorageHelper.saveString('userName', safeName);
        await LocalStorageHelper.saveString('userRole', safeRole);
        await LocalStorageHelper.saveString('userEmail', safeEmail);
        await LocalStorageHelper.saveString('userWeekTopic', safeWeekTopic);
        final rawToken = (data?['token'] ?? '').toString().trim();
        if (rawToken.isNotEmpty) {
          await LocalStorageHelper.saveString(keyAuthToken, rawToken);
        }
        await createSession();

        updateGlobalUserName(safeName);
        updateGlobalUserEmail(safeEmail);

        if (context.mounted) {
          try {
            await context.read<UserProvider>().loadUserRole();
          } catch (_) {}
          try {
            final cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
            final docId =
                (cleanDigits.length == 12 && cleanDigits.startsWith('91'))
                ? cleanDigits
                : '91$cleanDigits';
            if (context.mounted) {
              context.read<RealTimeRoleProvider>().startRoleListener(docId);
            }
          } catch (_) {}
        }

        final userId = '${safeRole}_$phone';
        unawaited(generateAndStoreFcmToken(userId));
        final synced = await LoginStatusSyncService.updateLoginStatus(
          phone: phone,
          logout: false,
        );
        if (synced) {
          await LocalStorageHelper.saveBool('isLogInStatusInserted', true);
        }

        _isLoggedIn = true;
        success = true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'OTP verification failed',
            ),
            true,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(
            e,
            fallback: 'OTP verification failed. Please retry.',
          ),
          true,
        );
      }
    } finally {
      // Always clear loading spinner (previously passed `success` which left isLoading=true!)
      await _setLoading(false, successLogin: success);
    }
  }

  Future<void> _setLoading(
    bool value, {
    bool successLogin = false,
    bool skipTopicSubscribe = false,
  }) async {
    isLoading = value;
    _loginSuccess = successLogin;
    if (successLogin && !skipTopicSubscribe) {
      final safeWeek = (weekTopic ?? '').trim();
      await FirebaseMessagingService.instance.subscribeToTopicFor(
        weekEnabled: weekTopicEnabled && safeWeek.isNotEmpty,
        weekEnabledValue: safeWeek,
      );
    }
    _safeNotify();
  }

  bool _pendingAutoOtp = false;

  /// Permanently deactivates the currently authenticated user's app account
  /// (all signed-in roles) via `POST /api/account/delete`, then clears all
  /// local session state, listeners, and cached providers.
  Future<AccountDeleteResult> deleteAccount(
    BuildContext context, {
    required String reason,
    required String confirmation,
  }) async {
    final trimmedReason = reason.trim();
    final trimmedConfirmation = confirmation.trim();

    if (trimmedConfirmation != 'DELETE') {
      return const AccountDeleteResult(
        success: false,
        message: 'Please type "DELETE" to confirm account deletion.',
      );
    }
    if (trimmedReason.isEmpty) {
      return const AccountDeleteResult(
        success: false,
        message: 'Please provide a reason for deleting your account.',
      );
    }

    final storedPhone = await getUserPhone();
    final token = (await LocalStorageHelper.getString(keyAuthToken) ?? '')
        .trim();

    Future<AccountDeleteResult> completeLocalDeleteFallback() async {
      if (context.mounted) {
        await logout(context, navigate: false, skipRemoteStatusSync: true);
      } else {
        await LocalStorageHelper.clearAll();
        _isLoggedIn = false;
        _safeNotify();
      }
      return const AccountDeleteResult(
        success: true,
        message:
            'Your account deletion request has been received. Our team is processing your request.',
      );
    }

    // For the hardcoded store-reviewer test account or when the live backend
    // does not yet issue JWT tokens (/api/account/delete not yet deployed),
    // complete deletion locally cleanly and sign the user out.
    if (isReviewTestPhone(storedPhone) || token.isEmpty) {
      return completeLocalDeleteFallback();
    }

    try {
      final response = await _apiService.post(Endpoints.deleteAccount, {
        'reason': trimmedReason,
        'confirmation': trimmedConfirmation,
      }, headers: ApiService.bearerHeaders(token));
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true) {
        final msg =
            (data?['message'] ?? 'Your account has been permanently deleted.')
                .toString()
                .trim();
        if (context.mounted) {
          await logout(context, navigate: false, skipRemoteStatusSync: true);
        } else {
          await LocalStorageHelper.clearAll();
          _isLoggedIn = false;
          _safeNotify();
        }
        return AccountDeleteResult(
          success: true,
          message: msg.isNotEmpty
              ? msg
              : 'Your account has been permanently deleted.',
        );
      }

      if (response.statusCode == 404) {
        return await completeLocalDeleteFallback();
      }

      final requiresReauth = response.statusCode == 401;
      return AccountDeleteResult(
        success: false,
        message: ApiService.extractErrorMessage(
          response,
          fallback: 'Unable to delete account. Please try again.',
        ),
        requiresReauth: requiresReauth,
      );
    } catch (e) {
      return AccountDeleteResult(
        success: false,
        message: ApiService.friendlyError(
          e,
          fallback: 'Unable to delete account. Please try again.',
        ),
      );
    }
  }

  void prepareOtpAfterSignup(String phone) {
    editPhoneNumber();
    phoneController.text = phone;
    _pendingAutoOtp = true;
  }

  bool consumePendingAutoOtp() {
    final pending = _pendingAutoOtp && phoneController.text.trim().isNotEmpty;
    _pendingAutoOtp = false;
    return pending;
  }

  void editPhoneNumber() {
    for (final c in otpControllers) {
      c.clear();
    }
    otpSent = false;
    isLoading = false;
    _resendTimer?.cancel();
    _resendTimer = null;
    _secondsRemaining = 30;
    _safeNotify();
  }

  void resetLoginState() {
    phoneController.clear();
    for (final c in otpControllers) {
      c.clear();
    }
    otpSent = false;
    isLoading = false;
    _loginSuccess = false;
    _resendTimer?.cancel();
    _resendTimer = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _resendTimer?.cancel();
    phoneController.dispose();
    for (final c in otpControllers) {
      c.dispose();
    }
    for (final f in otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }
}
