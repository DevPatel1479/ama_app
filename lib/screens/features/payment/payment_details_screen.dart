import 'dart:async';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/provider/qr/qr_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, HapticFeedback, SystemUiOverlayStyle;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

class _PaymentField {
  final String label;
  final String value;

  const _PaymentField({required this.label, required this.value});
}

/// Unified Payment & Billing screen supporting both Espresso Refined (light)
/// and Night Desk (dark) palettes via [AppPalette].
class PaymentDetailsScreen extends StatefulWidget {
  final bool isDark;

  const PaymentDetailsScreen({super.key, required this.isDark});

  @override
  State<PaymentDetailsScreen> createState() => _PaymentDetailsScreenState();
}

class _PaymentDetailsScreenState extends State<PaymentDetailsScreen> {
  static const List<_PaymentField> _accountFields = [
    _PaymentField(label: "Bank Name", value: "KOTAK BANK"),
    _PaymentField(label: "Account Name", value: "AMA LEGAL SOLUTIONS"),
    _PaymentField(label: "Account Number", value: "6057611800"),
    _PaymentField(label: "IFSC Code", value: "KKBK0004283"),
    _PaymentField(label: "UPI ID", value: "amalegal@kotakpay"),
    _PaymentField(label: "Account Type", value: "CURRENT"),
  ];

  String? _copiedLabel;
  Timer? _copiedResetTimer;
  int _imageRetryKey = 0;
  late final TapGestureRecognizer _emailRecognizer;

  @override
  void initState() {
    super.initState();
    _emailRecognizer = TapGestureRecognizer()
      ..onTap = () {
        FirmContact.email(
          context,
          to: "finance@amalegalsolutions.com",
          subject: "Payment Query - AMA Legal Solutions",
        );
      };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<QrProvider>().fetchQr();
    });
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _emailRecognizer.dispose();
    super.dispose();
  }

  Future<void> _copyField(_PaymentField field) async {
    await Clipboard.setData(ClipboardData(text: field.value));
    HapticFeedback.lightImpact();

    if (!mounted) return;
    _copiedResetTimer?.cancel();
    setState(() => _copiedLabel = field.label);
    _copiedResetTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) {
        setState(() => _copiedLabel = null);
      }
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("${field.label} copied to clipboard"),
          duration: const Duration(milliseconds: 1500),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(widget.isDark);
    final screenWidth = MediaQuery.of(context).size.width;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final double qrBoxWidth = (screenWidth * 0.62).clamp(210.0, 270.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: widget.isDark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: widget.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: p.canvas,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.canvas,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: 0,
          toolbarHeight: kToolbarHeight,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: p.headerBorder),
          ),
          title: Row(
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Image.asset(
                  AppAssets.backArrowIcon,
                  width: 22,
                  height: 22,
                  fit: BoxFit.contain,
                  color: p.textPrimary,
                ),
                onPressed: () => AppNavigation.goBack(context),
              ),
              Text(
                "Payment & Billing",
                style: GoogleFonts.outfit(
                  color: p.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 20, 20, 28 + bottomInset),
          child: Column(
            children: [
              // Payment Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 14),
                decoration: p.card(radius: 18),
                child: Column(
                  children: [
                    // Fully-fitted QR box (hugs QR edges with zero letterbox gaps)
                    _buildQrSection(p, qrBoxWidth),

                    const SizedBox(height: 24),

                    // Account Details heading + copy hint
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            "Account Details",
                            style: GoogleFonts.outfit(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          "Tap to copy",
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Copyable Account Detail rows
                    for (int i = 0; i < _accountFields.length; i++) ...[
                      _buildCopyableRow(p, _accountFields[i]),
                      if (i < _accountFields.length - 1)
                        Divider(height: 1, color: p.border),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Support footer email
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: p.textSecondary,
                    height: 1.4,
                  ),
                  children: [
                    const TextSpan(
                      text: "For payment-related queries, contact us at ",
                    ),
                    TextSpan(
                      text: "finance@amalegalsolutions.com",
                      style: GoogleFonts.outfit(
                        color: p.accent,
                        decoration: TextDecoration.underline,
                        decorationColor: p.accent,
                        fontWeight: FontWeight.w600,
                      ),
                      recognizer: _emailRecognizer,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrSection(AppPalette p, double qrBoxWidth) {
    return Consumer<QrProvider>(
      builder: (context, qrProvider, _) {
        if (qrProvider.isLoading) {
          return _buildQrShimmer(p, qrBoxWidth);
        }

        final String? qrUrl = qrProvider.qrUrl?.trim();
        if (qrProvider.error != null || qrUrl == null || qrUrl.isEmpty) {
          return _buildQrErrorBox(
            p,
            width: qrBoxWidth,
            message: qrProvider.error ?? "Failed to load QR",
            onRetry: () => context.read<QrProvider>().fetchQr(force: true),
          );
        }

        // Box wraps the exact QR image aspect ratio edge-to-edge (no top/bottom
        // letterbox gaps and no permanently running skeleton behind the QR).
        return Container(
          width: qrBoxWidth,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border, width: 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image.network(
              qrUrl,
              key: ValueKey('$qrUrl#$_imageRetryKey'),
              width: qrBoxWidth,
              fit: BoxFit.fitWidth,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return _buildQrShimmer(p, qrBoxWidth);
              },
              errorBuilder: (context, error, stackTrace) {
                return _buildQrErrorBox(
                  p,
                  width: qrBoxWidth,
                  message: "Image load failed",
                  onRetry: () {
                    setState(() => _imageRetryKey++);
                    context.read<QrProvider>().fetchQr(force: true);
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildQrShimmer(AppPalette p, double size) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: p.shimmerBase,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  Widget _buildQrErrorBox(
    AppPalette p, {
    required double width,
    required String message,
    required VoidCallback onRetry,
  }) {
    return Container(
      width: width,
      height: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.qr_code_2_rounded, color: p.textMuted, size: 40),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(color: p.textSecondary, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: p.accent,
              minimumSize: const Size(48, 38),
            ),
            child: Text(
              "Retry",
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyableRow(AppPalette p, _PaymentField field) {
    final bool isCopied = _copiedLabel == field.label;
    final Color copiedBg = widget.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.16)
        : const Color.fromRGBO(16, 138, 68, 0.12);
    final Color copiedInk = widget.isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF0E7A3C);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _copyField(field),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field.label,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: p.textMuted,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      field.value,
                      style: GoogleFonts.outfit(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(
                  horizontal: isCopied ? 10 : 9,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isCopied ? copiedBg : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCopied
                        ? copiedInk.withValues(alpha: 0.35)
                        : p.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCopied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 16,
                      color: isCopied ? copiedInk : p.accent,
                    ),
                    if (isCopied) ...[
                      const SizedBox(width: 4),
                      Text(
                        "Copied",
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: copiedInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
