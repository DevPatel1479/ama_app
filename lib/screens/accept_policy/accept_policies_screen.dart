import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class AcceptPoliciesScreen extends StatefulWidget {
  final bool isDark;
  const AcceptPoliciesScreen({super.key, required this.isDark});

  @override
  State<AcceptPoliciesScreen> createState() => _AcceptPoliciesScreenState();
}

class _AcceptPoliciesScreenState extends State<AcceptPoliciesScreen> {
  bool _acceptedPrivacy = false;
  bool _acceptedTerms = false;
  bool _isSubmitting = false;

  Future<void> _handleContinue() async {
    if (_isSubmitting || !(_acceptedPrivacy && _acceptedTerms)) return;
    setState(() => _isSubmitting = true);
    try {
      await LocalStorageHelper.saveBool("isAcceptedPolicy", true);

      if (!mounted) return;
      context.go(AppPathsForScreen.logInPath);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canContinue =
        _acceptedPrivacy && _acceptedTerms && !_isSubmitting;
    final size = MediaQuery.of(context).size;

    // Theme colors (Espresso Refined / Night Desk)
    final p = HomePalette(widget.isDark);
    final Color bgColor = p.canvas;
    final Color cardColor = p.surface;
    final Color textColor = p.textPrimary;
    final Color accentColor = p.accent;
    final Color disabledColor = p.border;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: bgColor,
      statusBarIconBrightness: widget.isDark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: widget.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarIconBrightness: widget.isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              // Center logo
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Image.asset(
                      widget.isDark
                          ? AppAssets.appLogoWithText2
                          : AppAssets.lightAppLogo,
                      width: (size.width * 0.55).clamp(140.0, 260.0),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),

              // Bottom policy acceptance card
              Container(
                width: double.infinity,
                constraints: BoxConstraints(maxHeight: size.height * 0.62),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.isDark
                          ? Colors.black.withValues(alpha: 0.5)
                          : Colors.grey.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Before continuing, please accept our policies',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),

                      // Privacy Policy
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Checkbox(
                            value: _acceptedPrivacy,
                            onChanged: _isSubmitting
                                ? null
                                : (value) => setState(
                                    () => _acceptedPrivacy = value ?? false,
                                  ),
                            activeColor: accentColor,
                            checkColor: Colors.white,
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => context.push(
                                AppPathsForScreen.policyScreenPath,
                              ),
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 15,
                                  ),
                                  children: [
                                    const TextSpan(text: 'I accept the '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: TextStyle(
                                        color: accentColor,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Terms & Conditions
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Checkbox(
                            value: _acceptedTerms,
                            onChanged: _isSubmitting
                                ? null
                                : (value) => setState(
                                    () => _acceptedTerms = value ?? false,
                                  ),
                            activeColor: accentColor,
                            checkColor: Colors.white,
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => context.push(
                                AppPathsForScreen.termsAndConditionsPath,
                              ),
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 15,
                                  ),
                                  children: [
                                    const TextSpan(text: 'I accept the '),
                                    TextSpan(
                                      text: 'Terms and Conditions',
                                      style: TextStyle(
                                        color: accentColor,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Continue Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: canContinue ? _handleContinue : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canContinue
                                ? p.primaryButtonBg
                                : disabledColor,
                            foregroundColor: p.primaryButtonInk,
                            disabledBackgroundColor: disabledColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: _isSubmitting
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: p.primaryButtonInk,
                                  ),
                                )
                              : Text(
                                  'Continue',
                                  style: TextStyle(
                                    color: canContinue
                                        ? p.primaryButtonInk
                                        : p.textMuted,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
