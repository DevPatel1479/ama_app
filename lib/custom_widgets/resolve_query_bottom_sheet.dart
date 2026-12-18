import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/provider/raise_query/resolve_query_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

Future<void> openResolveQueryBottomSheet(
  BuildContext context,
  QueryModel query,
) {
  final isDark = context.read<ThemeProvider>().isDarkMode;
  final p = HomePalette(isDark);

  return showModalBottomSheet<void>(
    backgroundColor: p.canvas,
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ResolveQueryBottomSheet(query: query, palette: p),
  );
}

class _ResolveQueryBottomSheet extends StatefulWidget {
  const _ResolveQueryBottomSheet({required this.query, required this.palette});

  final QueryModel query;
  final HomePalette palette;

  @override
  State<_ResolveQueryBottomSheet> createState() =>
      _ResolveQueryBottomSheetState();
}

class _ResolveQueryBottomSheetState extends State<_ResolveQueryBottomSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _isRemarkOn = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _safePop() {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _submit(
    ResolveQueryProvider provider, {
    required bool withRemark,
  }) async {
    if (_isSubmitting || provider.isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (withRemark && _controller.text.trim().isEmpty) {
      showCustomMessage(
        context,
        "Please provide remarks or turn off the switch to mark as resolved",
        true,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final operatorRole = (await LocalStorageHelper.getString(
        "userRole",
      ))?.trim();
      final operatorName = (await LocalStorageHelper.getString(
        "userName",
      ))?.trim();
      final operatorPhone = (await LocalStorageHelper.getString(
        "userPhone",
      ))?.trim();

      if (!mounted) return;
      if (operatorRole == null || operatorRole.isEmpty) {
        showCustomMessage(
          context,
          "Session details missing. Please log in again.",
          true,
        );
        return;
      }

      final success = await provider.resolveQuery(
        context: context,
        operatorRole: operatorRole,
        operatorName: (operatorName != null && operatorName.isNotEmpty)
            ? operatorName
            : operatorRole,
        operatorPhone: (operatorPhone != null && operatorPhone.isNotEmpty)
            ? operatorPhone
            : null,
        queryId: widget.query.id,
        parentDocId: widget.query.parentDocId,
        remarks: withRemark ? _controller.text.trim() : null,
      );

      if (success && mounted) {
        _safePop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final screenWidth = MediaQuery.of(context).size.width * 0.81;
    final screenHeight = MediaQuery.of(context).size.height * 0.81;

    return Consumer<ResolveQueryProvider>(
      builder: (context, provider, _) {
        final busy = _isSubmitting || provider.isLoading;

        return PopScope(
          canPop: !busy,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 14,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.textMuted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      IconButton(
                        onPressed: busy ? null : _safePop,
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: p.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            "Resolve Queries",
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Give Remark",
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          color: p.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Switch(
                        value: _isRemarkOn,
                        onChanged: busy
                            ? null
                            : (val) => setState(() => _isRemarkOn = val),
                        activeThumbColor: p.accent,
                        inactiveThumbColor: p.textMuted,
                      ),
                    ],
                  ),
                  SizedBox(height: screenHeight * 0.018),
                  if (_isRemarkOn)
                    Column(
                      children: [
                        TextField(
                          controller: _controller,
                          enabled: !busy,
                          textInputAction: TextInputAction.done,
                          maxLines: 5,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w400,
                            fontSize: 14.5,
                            color: p.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Add remark on Query...',
                            hintStyle: GoogleFonts.outfit(color: p.textMuted),
                            filled: true,
                            fillColor: p.surface,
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
                              borderSide: BorderSide(
                                color: p.accent,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: screenHeight * 0.022),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.primaryButtonBg,
                              foregroundColor: p.primaryButtonInk,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: busy
                                ? null
                                : () => _submit(provider, withRemark: true),
                            child: busy
                                ? SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: p.primaryButtonInk,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    "Submit",
                                    style: GoogleFonts.outfit(
                                      fontSize: (screenWidth * 0.045).clamp(
                                        14,
                                        16,
                                      ),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.primaryButtonBg,
                          foregroundColor: p.primaryButtonInk,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: busy
                            ? null
                            : () => _submit(provider, withRemark: false),
                        child: busy
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: p.primaryButtonInk,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                "Mark Resolved",
                                style: GoogleFonts.outfit(
                                  fontSize: (screenWidth * 0.045).clamp(14, 16),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
