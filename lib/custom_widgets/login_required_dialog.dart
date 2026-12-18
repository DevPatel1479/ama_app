import 'package:ama_legal_solutions/custom_widgets/free_consultation_dialog.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// Local-storage key holding the route a guest was trying to reach when they
/// hit this dialog. It's consumed once on the Home screen after login so the
/// user lands back where they left off.
const String kPostAuthRedirectKey = "postAuthRedirect";

/// Call from Home once the role is known. If a guest was sent to sign up /
/// log in from a gated feature, reopen that feature now that they're signed in.
Future<void> openPendingPostAuthRedirect(
  BuildContext context,
  String? role,
) async {
  final r = role?.toLowerCase();
  if (r == null || r.isEmpty || r == "guest") return;
  final path = await LoginRequiredDialog.consumePostAuthRedirect();
  if (path == null || !context.mounted) return;
  final uri = Uri.tryParse(path);
  if (uri != null &&
      uri.path == AppPathsForScreen.raiseQueryPath &&
      uri.queryParameters["isFilingDispute"] == "true") {
    showFreeConsultationDialog(
      context,
      initialService: uri.queryParameters["service"],
    );
    return;
  }
  GoRouter.of(context).push(path);
}

/// Shown when a guest taps a feature that needs an account.
///
/// Instead of a dead-end "Login Required" wall, this is a conversion prompt:
/// a contextual message, "Create free account" as the primary action,
/// "Log in" as secondary, and a no-account fallback (Call / WhatsApp).
///
/// The constructor stays backward compatible with existing call sites
/// (`onLoginPressed` + `isDarkTheme`).
class LoginRequiredDialog extends StatefulWidget {
  final VoidCallback onLoginPressed;
  final bool isDarkTheme;

  /// Optional contextual headline, e.g. "Get your free consultation".
  final String? title;

  /// Optional contextual body copy.
  final String? message;

  /// Optional route (path + query) to reopen after the user signs in.
  final String? redirectPath;

  const LoginRequiredDialog({
    super.key,
    required this.onLoginPressed,
    required this.isDarkTheme,
    this.title,
    this.message,
    this.redirectPath,
  });

  /// Returns the pending post-auth route (if fresh) and clears it.
  static Future<String?> consumePostAuthRedirect({
    Duration maxAge = const Duration(minutes: 30),
  }) async {
    final raw = await LocalStorageHelper.getString(kPostAuthRedirectKey);
    if (raw == null || raw.isEmpty) return null;
    await LocalStorageHelper.clear(kPostAuthRedirectKey);
    final sep = raw.lastIndexOf("|");
    if (sep <= 0) return null;
    final path = raw.substring(0, sep);
    final ts = int.tryParse(raw.substring(sep + 1));
    if (ts == null) return null;
    final age = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(ts),
    );
    return age <= maxAge ? path : null;
  }

  @override
  State<LoginRequiredDialog> createState() => _LoginRequiredDialogState();
}

class _LoginRequiredDialogState extends State<LoginRequiredDialog> {
  bool _isNavigating = false;

  Future<void> _rememberIntent() async {
    final redirectPath = widget.redirectPath;
    if (redirectPath != null && redirectPath.isNotEmpty) {
      // Stored with a timestamp so a stale intent is ignored later.
      await LocalStorageHelper.saveString(
        kPostAuthRedirectKey,
        "$redirectPath|${DateTime.now().millisecondsSinceEpoch}",
      );
    }
  }

  void _safeClose() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(widget.isDarkTheme);
    final width = MediaQuery.of(context).size.width * 0.88;
    final bg = p.canvas;
    final titleColor = p.textPrimary;
    final textColor = p.textSecondary;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: "Close",
                    onPressed: _safeClose,
                    icon: Icon(Icons.close, color: textColor),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.pillBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.gavel, size: 30, color: p.accent),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.title ?? "Create your free account",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.message ??
                      "It takes under a minute and lets our legal experts help you directly.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    height: 1.35,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: textColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        "Your details stay 100% confidential",
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // PRIMARY: Sign up
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (_isNavigating) return;
                      _isNavigating = true;
                      try {
                        final router = GoRouter.of(context);
                        await _rememberIntent();
                        _safeClose();
                        router.pushNamed(AppScreenNames.signUp);
                      } finally {
                        if (mounted) _isNavigating = false;
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.primaryButtonBg,
                      foregroundColor: p.primaryButtonInk,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      "Create free account",
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // SECONDARY: Log in
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () async {
                      if (_isNavigating) return;
                      _isNavigating = true;
                      try {
                        await _rememberIntent();
                        if (!mounted) return;
                        widget.onLoginPressed();
                      } finally {
                        if (mounted) _isNavigating = false;
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: titleColor,
                      side: BorderSide(
                        color: titleColor.withValues(alpha: 0.6),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      "I already have an account",
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // NO-ACCOUNT FALLBACK
                Text(
                  "Prefer to talk right away?",
                  style: GoogleFonts.outfit(fontSize: 13, color: textColor),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () => FirmContact.call(context),
                      icon: Icon(Icons.call, size: 18, color: p.accent),
                      label: Text(
                        "Call us",
                        style: GoogleFonts.outfit(
                          color: titleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => FirmContact.whatsapp(context),
                      icon: const Icon(
                        Icons.chat,
                        size: 18,
                        color: Color(0xFF25D366),
                      ),
                      label: Text(
                        "WhatsApp",
                        style: GoogleFonts.outfit(
                          color: titleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
