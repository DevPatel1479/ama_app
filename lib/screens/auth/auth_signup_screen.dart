import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/config/constants/form_data.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/auth/signup_screen_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/user_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/auth/auth_desk_widgets.dart';
import 'package:ama_legal_solutions/screens/features/services/services_catalog_meta.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Unified Elevated Card Desk Register screen supporting Espresso Refined
/// (light) and Night Desk (dark) palettes via [AppPalette].
class AuthSignupScreen extends StatefulWidget {
  final bool isDark;

  const AuthSignupScreen({super.key, required this.isDark});

  @override
  State<AuthSignupScreen> createState() => _AuthSignupScreenState();
}

class _AuthSignupScreenState extends State<AuthSignupScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _queryController = TextEditingController();
  final TextEditingController _otherSourceController = TextEditingController();

  final ValueNotifier<String?> _selectedState = ValueNotifier<String?>(null);
  final ValueNotifier<String?> _selectedReference = ValueNotifier<String?>(
    null,
  );

  late final List<String> _uniqueStates;
  late final List<String> _uniqueReferences;
  late final TapGestureRecognizer _loginRecognizer;
  bool _isSubmitting = false;
  bool _isGuestLoading = false;

  @override
  void initState() {
    super.initState();
    _uniqueStates = FormData.indianStates.toSet().toList();
    _uniqueReferences = FormData.sourceReference.toSet().toList();
    _loginRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          AppNavigation.switchAuthScreen(context, AppPathsForScreen.logInPath);

    WidgetsBinding.instance.addPostFrameCallback((_) => _applyPendingPrefill());
  }

  Future<void> _applyPendingPrefill() async {
    final prefill = await PendingSignupPrefill.consume();
    if (prefill == null || !mounted) return;
    final provider = context.read<SignupProvider>();
    if (prefill.name.isNotEmpty) {
      _fullNameController.text = prefill.name;
      provider.setFullName(prefill.name);
    }
    if (prefill.phone.isNotEmpty) {
      _phoneController.text = prefill.phone;
      provider.setPhoneNumber(prefill.phone);
    }
    if (prefill.query.isNotEmpty) {
      _queryController.text = prefill.query;
      provider.setQueries(prefill.query);
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _queryController.dispose();
    _otherSourceController.dispose();
    _selectedState.dispose();
    _selectedReference.dispose();
    _loginRecognizer.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit(SignupProvider signupProvider) async {
    if (_isSubmitting || signupProvider.isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final isValid = signupProvider.validateForm();
    if (!isValid) {
      setState(() {});
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await signupProvider.submitSignup();

      if (!mounted) return;
      if (signupProvider.resultMessage != null) {
        await showCustomMessage(
          context,
          signupProvider.resultMessage!,
          signupProvider.isError,
        );
        if (!signupProvider.isError && mounted) {
          // Open Login with the number pre-filled and auto-send the OTP.
          context.read<LoginProvider>().prepareOtpAfterSignup(
            signupProvider.phoneNumber.trim(),
          );
          context.pushReplacement(AppPathsForScreen.logInPath);
        }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleGuestLogin() async {
    if (_isGuestLoading || _isSubmitting) return;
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
      if (!mounted) return;
      context.go(AppPathsForScreen.userHomePath);
    } finally {
      _isGuestLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AuthDeskStyle(widget.isDark);
    final p = s.p;
    final signupProvider = context.watch<SignupProvider>();
    final isOtherSourceSelected = _selectedReference.value == 'Other';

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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Compact Centered Brand Logo
                    Center(
                      child: Image.asset(
                        widget.isDark
                            ? AppAssets.newappLogoWithText2
                            : AppAssets.lightAppLogo,
                        height: 36,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Elevated Card Form
                    AuthDeskCard(
                      isDark: widget.isDark,
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create Your Account',
                            style: GoogleFonts.outfit(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                              height: 1.2,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Legal assistance is just a step away.',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: p.textSecondary,
                              height: 1.38,
                            ),
                          ),

                          const SizedBox(height: 16),
                          Divider(color: s.hairline, height: 1, thickness: 1),
                          const SizedBox(height: 16),

                          // Section 1: Personal Details
                          AuthDeskSectionEyebrow(
                            isDark: widget.isDark,
                            title: 'Your Details',
                          ),
                          const SizedBox(height: 12),

                          AuthDeskTextField(
                            isDark: widget.isDark,
                            label: 'Full Name',
                            hintText: 'Enter your full name',
                            controller: _fullNameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            onChanged: signupProvider.setFullName,
                            errorText: signupProvider.fullNameError,
                          ),
                          const SizedBox(height: 13),

                          AuthDeskTextField(
                            isDark: widget.isDark,
                            label: 'Email ID',
                            hintText: 'name@example.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            onChanged: signupProvider.setEmail,
                            errorText: signupProvider.emailError,
                          ),
                          const SizedBox(height: 13),

                          AuthDeskTextField(
                            isDark: widget.isDark,
                            label: 'Phone Number',
                            hintText: '10-digit mobile number',
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [
                              AutofillHints.telephoneNumberNational,
                            ],
                            leading: AuthCountryCodeChip(isDark: widget.isDark),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            onChanged: signupProvider.setPhoneNumber,
                            errorText: signupProvider.phoneError,
                          ),
                          const SizedBox(height: 13),

                          AuthDeskDropdownField(
                            isDark: widget.isDark,
                            label: 'State',
                            hintText: 'Select your State',
                            items: _uniqueStates,
                            valueListenable: _selectedState,
                            errorText: signupProvider.stateError,
                            onChanged: (newValue) {
                              _selectedState.value = newValue;
                              if (newValue != null) {
                                signupProvider.setState(newValue);
                              }
                            },
                          ),

                          const SizedBox(height: 18),
                          Divider(color: s.hairline, height: 1, thickness: 1),
                          const SizedBox(height: 16),

                          // Section 2: Case Context
                          AuthDeskSectionEyebrow(
                            isDark: widget.isDark,
                            title: 'Case Context',
                          ),
                          const SizedBox(height: 12),

                          AuthDeskTextField(
                            isDark: widget.isDark,
                            label: 'Legal Concern',
                            optionalTag: 'Optional',
                            hintText: 'Tell us briefly about your matter...',
                            controller: _queryController,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            minLines: 3,
                            maxLines: 5,
                            onChanged: signupProvider.setQueries,
                          ),
                          const SizedBox(height: 13),

                          AuthDeskDropdownField(
                            isDark: widget.isDark,
                            label: 'How did you hear about us?',
                            hintText: 'Select source',
                            items: _uniqueReferences,
                            valueListenable: _selectedReference,
                            errorText: isOtherSourceSelected
                                ? null
                                : signupProvider.sourceError,
                            onChanged: (newValue) {
                              _selectedReference.value = newValue;
                              if (newValue != null) {
                                signupProvider.setSourceReference(newValue);
                                if (newValue != 'Other') {
                                  _otherSourceController.clear();
                                  signupProvider.setOtherSource('');
                                }
                              }
                              setState(() {});
                            },
                          ),

                          if (isOtherSourceSelected) ...[
                            const SizedBox(height: 12),
                            AuthDeskTextField(
                              isDark: widget.isDark,
                              label: 'Please specify',
                              hintText: 'Where did you hear about us?',
                              controller: _otherSourceController,
                              textCapitalization: TextCapitalization.sentences,
                              onChanged: signupProvider.setOtherSource,
                              errorText: signupProvider.sourceError,
                            ),
                          ],

                          const SizedBox(height: 20),

                          AuthDeskPrimaryButton(
                            isDark: widget.isDark,
                            label: 'Create Account',
                            isLoading:
                                _isSubmitting || signupProvider.isLoading,
                            onPressed: () => _handleSubmit(signupProvider),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Switch to Login
                    Center(
                      child: RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: p.textSecondary,
                          ),
                          children: [
                            const TextSpan(text: 'Already have an account? '),
                            TextSpan(
                              text: 'Log in',
                              style: GoogleFonts.outfit(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                              recognizer: _loginRecognizer,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Dashed Guest Action
                    AuthDeskGuestButton(
                      isDark: widget.isDark,
                      label: 'Continue as Guest',
                      onPressed: _handleGuestLogin,
                    ),

                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
