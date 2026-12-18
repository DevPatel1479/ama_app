import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/services/services_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Backwards-compatible wrapper around the unified [ServicesScreen].
class DarkServicesScreen extends StatelessWidget {
  const DarkServicesScreen({super.key});

  @override
  Widget build(BuildContext context) => const ServicesScreen();
}

/// Shared bottom sheet kept exported for any legacy call sites.
void showRaiseQueryBottomSheet(BuildContext context, String service) {
  final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _RaiseQueryBottomSheet(service: service, isDark: isDark),
  );
}

class _RaiseQueryBottomSheet extends StatefulWidget {
  const _RaiseQueryBottomSheet({required this.service, required this.isDark});

  final String service;
  final bool isDark;

  @override
  State<_RaiseQueryBottomSheet> createState() => _RaiseQueryBottomSheetState();
}

class _RaiseQueryBottomSheetState extends State<_RaiseQueryBottomSheet> {
  final TextEditingController _queryController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _safePop() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _submit(QueryProvider provider) async {
    if (_isSubmitting || provider.isFileDisputeLoading) return;
    final queryText = _queryController.text.trim();
    if (queryText.isEmpty) {
      showCustomMessage(context, "Please enter query", true);
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    _isSubmitting = true;
    try {
      final role = await getUserRole();
      final phone = await getUserPhone();
      final name = await getUserName();

      if (!mounted) return;

      final success = await provider.raiseQuery(
        context: context,
        role: role ?? "",
        phone: phone ?? "",
        name: name ?? "",
        queryText: queryText,
        fileDispute: true,
        selectedService: widget.service,
        customSuccessMessage:
            "Consultation request received! A legal expert will call you shortly.",
      );
      if (success && mounted) {
        _safePop();
      }
    } finally {
      _isSubmitting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final p = HomePalette(widget.isDark);

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Get help with ${widget.service}",
            style: GoogleFonts.outfit(
              color: p.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _queryController,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.done,
            maxLines: 4,
            style: GoogleFonts.outfit(color: p.textPrimary),
            decoration: InputDecoration(
              hintText: "Type your query here...",
              hintStyle: GoogleFonts.outfit(color: p.textMuted),
              filled: true,
              fillColor: p.surfaceAlt,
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
                borderSide: BorderSide(color: p.goldHighlight),
              ),
            ),
            onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Consumer<QueryProvider>(
                  builder: (ctx, provider, _) {
                    final busy = _isSubmitting || provider.isFileDisputeLoading;
                    return ElevatedButton(
                      onPressed: busy ? null : () => _submit(provider),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.primaryButtonBg,
                        foregroundColor: p.primaryButtonInk,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(
                          vertical: screenWidth * 0.035,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: busy
                          ? SizedBox(
                              height: screenWidth * 0.05,
                              width: screenWidth * 0.05,
                              child: CircularProgressIndicator(
                                color: p.primaryButtonInk,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              "Submit",
                              style: GoogleFonts.outfit(
                                color: p.primaryButtonInk,
                                fontSize: screenWidth * 0.045,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Consumer<QueryProvider>(
                  builder: (ctx, provider, _) {
                    return ElevatedButton(
                      onPressed: provider.isFileDisputeLoading
                          ? null
                          : _safePop,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.surfaceAlt,
                        foregroundColor: p.textPrimary,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(
                          vertical: screenWidth * 0.035,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: p.border),
                        ),
                      ),
                      child: Text(
                        "Cancel",
                        style: GoogleFonts.outfit(
                          color: p.textPrimary,
                          fontSize: screenWidth * 0.045,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
