import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/otp_input_row.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/user_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/auth/auth_desk_widgets.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart'
    show updateGlobalUserEmail, updateGlobalUserName;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Auto-verifies the 6-digit OTP as soon as all boxes are populated and starts
/// the real-time role listener on successful verification.
Future<void> autoVerify(
  LoginProvider loginProvider,
  BuildContext context,
) async {
  if (loginProvider.isLoading) return;

  final phone = loginProvider.phoneController.text.trim();
  final enteredOtp = loginProvider.otpControllers
      .map((c) => c.text)
      .join()
      .trim();

  if (enteredOtp.length != 6) return;

  await loginProvider.verifyOtp(context);

  if (loginProvider.loginSuccess && context.mounted) {
    if (LoginProvider.isReviewTestPhone(phone)) {
      Provider.of<RealTimeRoleProvider>(
        context,
        listen: false,
      ).setTesterRole();
    } else {
      final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
      final userPhone = digits.startsWith('91') && digits.length > 10
          ? digits
          : '91$digits';
      Provider.of<RealTimeRoleProvider>(
        context,
        listen: false,
      ).startRoleListener(userPhone);
    }
    loginProvider.resetLoginState();
    context.go(AppPathsForScreen.userHomePath);
  }
}

/// Unified Elevated Card Desk Login screen supporting Espresso Refined (light)
/// and Night Desk (dark) palettes via [AppPalette].
class AuthLoginScreen extends StatefulWidget {
  final bool isDark;

  const AuthLoginScreen({super.key, required this.isDark});

  @override
  State<AuthLoginScreen> createState() => _AuthLoginScreenState();
}

class _AuthLoginScreenState extends State<AuthLoginScreen> {
  static const int _otpLength = 6;
  late final List<FocusNode> _otpFocusNodes;
  late final TapGestureRecognizer _createAccountRecognizer;
  bool _isGuestLoading = false;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    _otpFocusNodes = List.generate(_otpLength, (_) => FocusNode());
    _createAccountRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          AppNavigation.switchAuthScreen(context, AppPathsForScreen.signUpPath);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      precacheImage(
        AssetImage(
          widget.isDark
              ? AppAssets.newappLogoWithText2
              : AppAssets.lightAppLogo,
        ),
        context,
      );
      // Coming straight from a successful signup: send the OTP right away.
      final lp = context.read<LoginProvider>();
      if (lp.consumePendingAutoOtp()) lp.login(context);
    });
  }

  @override
  void dispose() {
    for (final node in _otpFocusNodes) {
      node.dispose();
    }
    _createAccountRecognizer.dispose();
    super.dispose();
  }

  Future<void> _handleSendOtp(LoginProvider loginProvider) async {
    if (loginProvider.isLoading) return;
    final phone = loginProvider.phoneController.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() {
        _phoneError = 'Enter a valid 10-digit Indian mobile number';
      });
      return;
    }
    if (_phoneError != null) {
      setState(() => _phoneError = null);
    }
    await loginProvider.login(context);
  }

  Future<void> _handleVerifyOtp(LoginProvider loginProvider) async {
    if (loginProvider.isLoading) return;
    final enteredOtp = loginProvider.otpControllers
        .map((c) => c.text)
        .join()
        .trim();
    if (enteredOtp.length != _otpLength) {
      await loginProvider.verifyOtp(context);
      return;
    }
    await autoVerify(loginProvider, context);
  }

  Future<void> _handleGuestLogin(LoginProvider loginProvider) async {
    if (_isGuestLoading || loginProvider.isLoading) return;
    _isGuestLoading = true;
    try {
      final userProvider = context.read<UserProvider>();
      Provider.of<RealTimeRoleProvider>(context, listen: false).setGuestRole();
      await LocalStorageHelper.saveString('userRole', 'guest');
      await LocalStorageHelper.saveBool('isGuestLoggedOut', false);
      await LocalStorageHelper.saveBool('isNormalUser', false);
      await userProvider.loadUserRole();
      updateGlobalUserName('Guest User');
      updateGlobalUserEmail('guest@gmail.com');
      loginProvider.resetLoginState();
      if (!mounted) return;
      context.go(AppPathsForScreen.userHomePath);
    } finally {
      _isGuestLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(widget.isDark);
    final loginProvider = context.watch<LoginProvider>();

    final overlayStyle = widget.isDark
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          );

    return PopScope(
      canPop: !loginProvider.otpSent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && loginProvider.otpSent) {
          loginProvider.editPhoneNumber();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: p.canvas,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 40).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              children: [
                                const SizedBox(height: 18),
                                // Brand Logo
                                Image.asset(
                                  widget.isDark
                                      ? AppAssets.newappLogoWithText2
                                      : AppAssets.lightAppLogo,
                                  height: 40,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 26),

                                // Elevated Form Card
                                AuthDeskCard(
                                  isDark: widget.isDark,
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    22,
                                    18,
                                    20,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Welcome Back',
                                        style: GoogleFonts.outfit(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w600,
                                          color: p.textPrimary,
                                          height: 1.2,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Let’s reduce your legal stress.',
                                        style: GoogleFonts.outfit(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w400,
                                          color: p.textSecondary,
                                          height: 1.38,
                                        ),
                                      ),
                                      const SizedBox(height: 20),

                                      // Mobile Number Input (Single Border + +91 Chip)
                                      AuthDeskTextField(
                                        isDark: widget.isDark,
                                        label: 'Mobile Number',
                                        hintText: '10-digit mobile number',
                                        controller:
                                            loginProvider.phoneController,
                                        enabled: !loginProvider.otpSent,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.done,
                                        maxLength: 10,
                                        singleLineHeight: 48,
                                        autofillHints: const [
                                          AutofillHints.telephoneNumberNational,
                                        ],
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                        leading: AuthCountryCodeChip(
                                          isDark: widget.isDark,
                                        ),
                                        errorText: _phoneError,
                                        onChanged: (_) {
                                          if (_phoneError != null) {
                                            setState(() => _phoneError = null);
                                          }
                                        },
                                        trailing: loginProvider.otpSent
                                            ? TextButton(
                                                onPressed:
                                                    loginProvider.isLoading
                                                    ? null
                                                    : loginProvider
                                                          .editPhoneNumber,
                                                style: TextButton.styleFrom(
                                                  foregroundColor: p.accent,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 6,
                                                      ),
                                                  minimumSize: Size.zero,
                                                  tapTargetSize:
                                                      MaterialTapTargetSize
                                                          .shrinkWrap,
                                                ),
                                                child: Text(
                                                  'Change',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              )
                                            : null,
                                        onSubmitted: (_) {
                                          if (!loginProvider.otpSent) {
                                            _handleSendOtp(loginProvider);
                                          }
                                        },
                                      ),

                                      // OTP Section (when OTP has been sent)
                                      if (loginProvider.otpSent) ...[
                                        const SizedBox(height: 18),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '6-digit OTP',
                                              style: GoogleFonts.outfit(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w500,
                                                color: p.textSecondary,
                                                height: 1.2,
                                              ),
                                            ),
                                            Text(
                                              'Sent via WhatsApp / SMS',
                                              style: GoogleFonts.outfit(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w400,
                                                color: p.textMuted,
                                                height: 1.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        OtpInputRow(
                                          controllers:
                                              loginProvider.otpControllers,
                                          focusNodes: _otpFocusNodes,
                                          isDark: widget.isDark,
                                          softSurface: true,
                                          onCompleted: () => autoVerify(
                                            loginProvider,
                                            context,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        _ResendOtpRow(
                                          isDark: widget.isDark,
                                          isAvailable:
                                              loginProvider.isResendAvailable &&
                                              !loginProvider.isLoading,
                                          secondsRemaining:
                                              loginProvider.secondsRemaining,
                                          onResend: () {
                                            if (!loginProvider.isLoading) {
                                              loginProvider.resendOtp(context);
                                            }
                                          },
                                        ),
                                      ],

                                      const SizedBox(height: 20),

                                      // Primary CTA
                                      AuthDeskPrimaryButton(
                                        isDark: widget.isDark,
                                        label: loginProvider.otpSent
                                            ? 'Verify & Log in'
                                            : 'Continue',
                                        showArrow: true,
                                        isLoading: loginProvider.isLoading,
                                        onPressed: () => loginProvider.otpSent
                                            ? _handleVerifyOtp(loginProvider)
                                            : _handleSendOtp(loginProvider),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 22),

                                // Sign-up switch link
                                RichText(
                                  textAlign: TextAlign.center,
                                  text: TextSpan(
                                    style: GoogleFonts.outfit(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w400,
                                      color: p.textSecondary,
                                    ),
                                    children: [
                                      const TextSpan(text: 'New here? '),
                                      TextSpan(
                                        text: 'Create an account',
                                        style: GoogleFonts.outfit(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: p.accent,
                                        ),
                                        recognizer: _createAccountRecognizer,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Bottom Guest Access CTA
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 28,
                                bottom: 4,
                              ),
                              child: AuthDeskGuestButton(
                                isDark: widget.isDark,
                                label: 'Continue as Guest',
                                onPressed: () =>
                                    _handleGuestLogin(loginProvider),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ResendOtpRow extends StatelessWidget {
  final bool isDark;
  final bool isAvailable;
  final int secondsRemaining;
  final VoidCallback onResend;

  const _ResendOtpRow({
    required this.isDark,
    required this.isAvailable,
    required this.secondsRemaining,
    required this.onResend,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Didn’t receive it?',
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
            color: p.textMuted,
          ),
        ),
        if (!isAvailable)
          Text(
            'Resend in ${secondsRemaining}s',
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.accent,
            ),
          )
        else
          TextButton(
            onPressed: onResend,
            style: TextButton.styleFrom(
              foregroundColor: p.accent,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Resend OTP',
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: p.accent,
              ),
            ),
          ),
      ],
    );
  }
}
