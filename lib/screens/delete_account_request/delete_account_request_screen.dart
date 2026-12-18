import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class DeleteAccountRequestScreen extends StatefulWidget {
  final bool isDark;

  const DeleteAccountRequestScreen({super.key, required this.isDark});

  @override
  State<DeleteAccountRequestScreen> createState() =>
      _DeleteAccountRequestScreenState();
}

class _DeleteAccountRequestScreenState
    extends State<DeleteAccountRequestScreen> {
  final TextEditingController _reasonController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _onDeleteButtonPressed() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ConfirmDeleteAccountDialog(isDark: widget.isDark),
    );

    if (confirmed != true || !mounted) return;
    await _executeAccountDeletion();
  }

  Future<void> _executeAccountDeletion() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final loginProvider = context.read<LoginProvider>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.maybeOf(context);

    try {
      final result = await loginProvider.deleteAccount(
        context,
        reason: _reasonController.text.trim(),
        confirmation: 'DELETE',
      );

      if (!mounted) return;

      if (result.success) {
        messenger?.showSnackBar(SnackBar(content: Text(result.message)));
        router?.go(AppPathsForScreen.logInPath);
      } else {
        messenger?.showSnackBar(SnackBar(content: Text(result.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;

    final p = HomePalette(isDark);
    final Color bgColor = p.canvas;
    final Color textColor = p.textPrimary;
    final Color cardColor = p.surface;
    final Color buttonColor = p.primaryButtonBg;

    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          surfaceTintColor: Colors.transparent,
          backgroundColor: p.canvas,
          elevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: p.headerBorder),
          ),
          title: Text(
            "Delete Account",
            style: GoogleFonts.outfit(
              color: textColor,
              fontSize: (screenWidth * 0.05).clamp(17.0, 22.0),
              fontWeight: FontWeight.w600,
            ),
          ),
          iconTheme: IconThemeData(color: textColor),
          systemOverlayStyle: isDark
              ? const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.light,
                  statusBarBrightness: Brightness.dark,
                )
              : const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.dark,
                  statusBarBrightness: Brightness.light,
                ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.07,
              vertical: screenHeight * 0.03,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(screenWidth * 0.05),
                  decoration: p.card(radius: 20, color: cardColor),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Please provide a reason for deleting your account:",
                          style: GoogleFonts.outfit(
                            color: textColor,
                            fontSize: (screenWidth * 0.045).clamp(15.0, 18.0),
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "This permanently deactivates your AMA Connect app account and logs you out immediately. Any ongoing legal case files with AMA Legal Solutions remain safely managed per legal retention rules.",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: p.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.025),
                        TextFormField(
                          controller: _reasonController,
                          enabled: !_isSubmitting,
                          maxLines: 4,
                          maxLength: 1000,
                          style: GoogleFonts.outfit(color: textColor),
                          decoration: InputDecoration(
                            hintText: "Write your reason here...",
                            hintStyle: GoogleFonts.outfit(
                              color: textColor.withValues(alpha: 0.6),
                            ),
                            counterStyle: GoogleFonts.outfit(
                              color: p.textMuted,
                              fontSize: 11.5,
                            ),
                            filled: true,
                            fillColor: p.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: p.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: p.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: p.accent),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return "Please provide a reason.";
                            }
                            return null;
                          },
                        ),
                        SizedBox(height: screenHeight * 0.03),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _isSubmitting
                                ? null
                                : _onDeleteButtonPressed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              foregroundColor: p.primaryButtonInk,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              disabledBackgroundColor: buttonColor.withValues(
                                alpha: 0.6,
                              ),
                            ),
                            child: _isSubmitting
                                ? SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: p.primaryButtonInk,
                                    ),
                                  )
                                : Text(
                                    "Delete Account",
                                    style: GoogleFonts.outfit(
                                      color: p.primaryButtonInk,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfirmDeleteAccountDialog extends StatefulWidget {
  final bool isDark;

  const _ConfirmDeleteAccountDialog({required this.isDark});

  @override
  State<_ConfirmDeleteAccountDialog> createState() =>
      _ConfirmDeleteAccountDialogState();
}

class _ConfirmDeleteAccountDialogState
    extends State<_ConfirmDeleteAccountDialog> {
  final TextEditingController _confirmController = TextEditingController();
  bool _canConfirm = false;

  @override
  void initState() {
    super.initState();
    _confirmController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final matches = _confirmController.text.trim() == 'DELETE';
    if (matches != _canConfirm) {
      setState(() => _canConfirm = matches);
    }
  }

  @override
  void dispose() {
    _confirmController.removeListener(_onTextChanged);
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(widget.isDark);
    final Color dangerColor = widget.isDark
        ? const Color(0xFFEF6B6B)
        : const Color(0xFFB3261E);

    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      title: Text(
        "Confirm Account Deletion",
        textAlign: TextAlign.center,
        style: GoogleFonts.outfit(
          fontSize: 18.5,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "This action cannot be undone. Your app login will be permanently deactivated immediately.",
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 13.5,
              color: p.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Type "DELETE" below to confirm:',
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmController,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            style: GoogleFonts.outfit(
              color: p.textPrimary,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
            ),
            decoration: InputDecoration(
              hintText: "DELETE",
              hintStyle: GoogleFonts.outfit(
                color: p.textMuted.withValues(alpha: 0.7),
                letterSpacing: 1.0,
              ),
              filled: true,
              fillColor: p.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: dangerColor),
              ),
            ),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: p.textMuted),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            "Cancel",
            style: GoogleFonts.outfit(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: dangerColor,
            foregroundColor: Colors.white,
            disabledBackgroundColor: dangerColor.withValues(alpha: 0.35),
            disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _canConfirm ? () => Navigator.of(context).pop(true) : null,
          child: Text(
            "Delete Permanently",
            style: GoogleFonts.outfit(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
