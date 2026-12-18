import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Displays an elevated, AppPalette-styled "Talk to a Lawyer" / Raise Query
/// modal popup over the Ask your Lawyer screen.
///
/// Returns `true` when a query was submitted successfully, or `false`/`null`
/// when dismissed via the close (`×`) button or backdrop.
Future<bool?> showRaiseQueryPopup(
  BuildContext context, {
  required bool isDark,
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Raise Query popup',
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.68 : 0.48),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) {
      return _RaiseQueryDialog(isDark: isDark);
    },
    transitionBuilder: (dialogContext, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _RaiseQueryDialog extends StatefulWidget {
  final bool isDark;

  const _RaiseQueryDialog({required this.isDark});

  @override
  State<_RaiseQueryDialog> createState() => _RaiseQueryDialogState();
}

class _RaiseQueryDialogState extends State<_RaiseQueryDialog> {
  static const int _maxLength = 500;
  static const List<({String label, String starter})> _quickTopics = [
    (
      label: "Case Update",
      starter: "I would like an update on my case status: ",
    ),
    (
      label: "Bank / Settlement",
      starter: "I have a question regarding my bank settlement: ",
    ),
    (label: "Payment / Fee", starter: "I have a billing or payment query: "),
    (label: "Documents", starter: "I need assistance with my case documents: "),
  ];

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _validationError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (_validationError != null && _controller.text.trim().isNotEmpty) {
      setState(() => _validationError = null);
    }
  }

  void _applyTopicStarter(String starter) {
    HapticFeedback.selectionClick();
    final current = _controller.text;
    if (current.trim().isEmpty) {
      _controller.text = starter;
      _controller.selection = TextSelection.collapsed(offset: starter.length);
    } else if (!current.startsWith(starter)) {
      final next = "$starter$current";
      final clipped = next.length > _maxLength
          ? next.substring(0, _maxLength)
          : next;
      _controller.text = clipped;
      _controller.selection = TextSelection.collapsed(offset: clipped.length);
    }
    _focusNode.requestFocus();
  }

  Future<void> _handleSubmit() async {
    final queryText = _controller.text.trim();
    if (queryText.isEmpty) {
      HapticFeedback.lightImpact();
      setState(
        () => _validationError = "Please enter your query before submitting.",
      );
      _focusNode.requestFocus();
      return;
    }

    setState(() {
      _validationError = null;
      _submitting = true;
    });

    try {
      final provider = context.read<QueryProvider>();
      final role =
          (await LocalStorageHelper.getString("userRole"))?.trim() ?? "client";
      final phone =
          (await LocalStorageHelper.getString("userPhone"))?.trim() ?? "";
      final name =
          (await LocalStorageHelper.getString("userName"))?.trim() ?? "";

      if (!mounted) return;
      if (phone.isEmpty) {
        setState(() => _submitting = false);
        showCustomMessage(
          context,
          "Could not find your registered phone number. Please log in again.",
          true,
        );
        return;
      }
      final success = await provider.raiseQuery(
        context: context,
        role: role.isEmpty ? "client" : role,
        phone: phone,
        name: name.isEmpty ? "Client" : name,
        queryText: queryText,
        fileDispute: false,
        customSuccessMessage:
            "Query submitted. Our legal team will respond shortly.",
      );

      if (!mounted) return;
      if (success) {
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(true);
      } else {
        setState(() => _submitting = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        showCustomMessage(
          context,
          "Failed to submit query. Please try again.",
          true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(widget.isDark);
    final queryProvider = context.watch<QueryProvider>();
    final bool isBusy = _submitting || queryProvider.isLoading;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    final Color heroBorder = widget.isDark
        ? const Color.fromRGBO(242, 206, 99, 0.30)
        : const Color.fromRGBO(242, 206, 99, 0.36);

    return PopScope(
      canPop: !isBusy,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: p.canvas,
                elevation: 18,
                shadowColor: Colors.black.withValues(alpha: 0.36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: p.border, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // =========================================================
                    // 1. SIGNATURE ESPRESSO HEADER + SMALL CLOSE (×) ICON
                    // =========================================================
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                      decoration: BoxDecoration(
                        color: p.heroBg,
                        border: Border(
                          bottom: BorderSide(color: heroBorder, width: 1),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: p.heroAccent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 19,
                              color: p.heroAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Talk to a Lawyer",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 17.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.heroInk,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: p.heroAccent,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        "Avg. legal reply in 45 mins",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: p.heroAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Small cross icon so client can dismiss popup & stay
                          // on the Ask your Lawyer screen
                          Tooltip(
                            message: "Close",
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.10),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: isBusy
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        Navigator.of(context).pop(false);
                                      },
                                child: SizedBox(
                                  width: 32,
                                  height: 32,
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                    color: p.heroInk,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // =========================================================
                    // 2. BODY: SUBTITLE + QUICK TOPICS + QUERY INPUT + SUBMIT
                    // =========================================================
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Tell us your problem. A legal expert will review it and get back to you.",
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              height: 1.42,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Quick topic starter chips
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _quickTopics
                                  .map(
                                    (t) => Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Material(
                                        color: p.surfaceAlt,
                                        shape: StadiumBorder(
                                          side: BorderSide(color: p.border),
                                        ),
                                        child: InkWell(
                                          customBorder: const StadiumBorder(),
                                          onTap: isBusy
                                              ? null
                                              : () => _applyTopicStarter(
                                                  t.starter,
                                                ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            child: Text(
                                              t.label,
                                              style: GoogleFonts.outfit(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w500,
                                                color: p.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Label + Character Counter
                          Row(
                            children: [
                              Text(
                                "Query",
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _controller,
                                builder: (_, value, __) {
                                  final charCount = value.text.length;
                                  return Text(
                                    "$charCount / $_maxLength",
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      color: charCount >= _maxLength
                                          ? p.accent
                                          : p.textMuted,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Elevated Multiline TextField
                          TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            enabled: !isBusy,
                            minLines: 4,
                            maxLines: 6,
                            maxLength: _maxLength,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.newline,
                            style: GoogleFonts.outfit(
                              fontSize: 14.5,
                              height: 1.45,
                              color: p.textPrimary,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: "Raise your query...",
                              hintStyle: GoogleFonts.outfit(
                                fontSize: 14,
                                color: p.textMuted,
                              ),
                              filled: true,
                              fillColor: p.surface,
                              contentPadding: const EdgeInsets.all(14),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: _validationError != null
                                      ? const Color(0xFFD14343)
                                      : p.border,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: _validationError != null
                                      ? const Color(0xFFD14343)
                                      : p.goldHighlight,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),

                          if (_validationError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _validationError!,
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: widget.isDark
                                    ? const Color(0xFFEF6B6B)
                                    : const Color(0xFFB3261E),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Primary Submit CTA
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isBusy ? null : _handleSubmit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.primaryButtonBg,
                                foregroundColor: p.primaryButtonInk,
                                disabledBackgroundColor: p.primaryButtonBg
                                    .withValues(alpha: 0.65),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: isBusy
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: p.primaryButtonInk,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "Submit Query",
                                          style: GoogleFonts.outfit(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 17,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Privacy reassurance micro-line
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 12.5,
                                color: p.textMuted,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  "Confidential · Shared only with your AMA legal team",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    color: p.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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
