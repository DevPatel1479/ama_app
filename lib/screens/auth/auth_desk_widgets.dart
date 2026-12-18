import 'dart:ui' show PathMetric;

import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared visual tokens for the Elevated Card Desk auth UI, built on top of
/// [AppPalette] (Espresso Refined light / Night Desk dark).
class AuthDeskStyle {
  final bool isDark;
  final AppPalette p;

  AuthDeskStyle(this.isDark) : p = AppPalette(isDark);

  /// Soft warm-tinted input fill inside elevated white/dark cards.
  Color get fieldFill =>
      isDark ? const Color(0xFF171A1F) : const Color(0xFFFAF5EB);

  /// Subtle hairline divider inside cards.
  Color get hairline =>
      isDark ? const Color(0xFF252A32) : const Color(0xFFEDE3D2);

  /// Validation error color matching ThemeData.colorScheme.error.
  Color get errorColor =>
      isDark ? const Color(0xFFEF6B6B) : const Color(0xFFB3261E);

  /// Soft focus ring halo around active inputs.
  Color get focusRing => p.accent.withValues(alpha: isDark ? 0.20 : 0.14);

  /// Elevated card decoration matching Home & Payment cards.
  BoxDecoration get cardDecoration => BoxDecoration(
    color: p.surface,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: p.border),
    boxShadow: isDark
        ? const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.30),
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ]
        : const [
            BoxShadow(
              color: Color.fromRGBO(45, 35, 25, 0.065),
              blurRadius: 20,
              offset: Offset(0, 6),
            ),
          ],
  );
}

/// Elevated white (light) / dark slate (dark) card container for auth forms.
class AuthDeskCard extends StatelessWidget {
  final bool isDark;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AuthDeskCard({
    super.key,
    required this.isDark,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 20, 18, 20),
  });

  @override
  Widget build(BuildContext context) {
    final s = AuthDeskStyle(isDark);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: s.cardDecoration,
      child: child,
    );
  }
}

/// Subtle tinted pill badge ("Client & Case Portal" / "New Client").
class AuthDeskPillBadge extends StatelessWidget {
  final bool isDark;
  final String label;
  final IconData? icon;

  const AuthDeskPillBadge({
    super.key,
    required this.isDark,
    required this.label,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: p.pillBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: p.accent),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: p.accent,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small uppercase section eyebrow used inside grouped cards.
class AuthDeskSectionEyebrow extends StatelessWidget {
  final bool isDark;
  final String title;

  const AuthDeskSectionEyebrow({
    super.key,
    required this.isDark,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return Text(
      title.toUpperCase(),
      style: GoogleFonts.outfit(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.75,
        color: p.accent,
        height: 1.2,
      ),
    );
  }
}

/// Crisp `+91` inline chip placed inside single-border phone inputs.
class AuthCountryCodeChip extends StatelessWidget {
  final bool isDark;
  final String code;

  const AuthCountryCodeChip({
    super.key,
    required this.isDark,
    this.code = '+91',
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        code,
        style: GoogleFonts.outfit(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Single-border, soft-filled input field for Elevated Card Desk screens.
///
/// Explicitly disables all Material 3 `inputDecorationTheme` borders and fills
/// so no nested inner box is ever rendered inside the field container.
class AuthDeskTextField extends StatefulWidget {
  final bool isDark;
  final String label;
  final String hintText;
  final String? optionalTag;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool enabled;
  final TextInputType keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final int minLines;
  final int? maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final Widget? leading;
  final Widget? trailing;
  final double singleLineHeight;

  const AuthDeskTextField({
    super.key,
    required this.isDark,
    required this.label,
    required this.hintText,
    this.optionalTag,
    this.controller,
    this.focusNode,
    this.enabled = true,
    this.keyboardType = TextInputType.text,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.maxLength,
    this.minLines = 1,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.leading,
    this.trailing,
    this.singleLineHeight = 46,
  });

  @override
  State<AuthDeskTextField> createState() => _AuthDeskTextFieldState();
}

class _AuthDeskTextFieldState extends State<AuthDeskTextField> {
  FocusNode? _internalFocusNode;

  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    }
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant AuthDeskTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode)?.removeListener(
        _onFocusChange,
      );
      if (widget.focusNode == null && _internalFocusNode == null) {
        _internalFocusNode = FocusNode();
      } else if (widget.focusNode != null && _internalFocusNode != null) {
        _internalFocusNode!.dispose();
        _internalFocusNode = null;
      }
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = AuthDeskStyle(widget.isDark);
    final p = s.p;
    final hasFocus = _focusNode.hasFocus && widget.enabled;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final isMultiline = widget.minLines > 1 || widget.maxLines == null;

    final borderColor = hasError
        ? s.errorColor
        : hasFocus
        ? p.accent
        : p.border;
    final borderWidth = (hasFocus || hasError) ? 1.4 : 1.0;
    final containerBg = hasFocus ? p.surface : s.fieldFill;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                widget.label,
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                  height: 1.2,
                ),
              ),
            ),
            if (widget.optionalTag != null)
              Text(
                widget.optionalTag!,
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w400,
                  color: p.textMuted,
                  height: 1.2,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: widget.enabled ? () => _focusNode.requestFocus() : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            constraints: BoxConstraints(
              minHeight: isMultiline ? 88 : widget.singleLineHeight,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: isMultiline ? 11 : 0,
            ),
            decoration: BoxDecoration(
              color: containerBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: hasFocus
                  ? [
                      BoxShadow(
                        color: hasError
                            ? s.errorColor.withValues(alpha: 0.14)
                            : s.focusRing,
                        blurRadius: 0,
                        spreadRadius: 2.5,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              crossAxisAlignment: isMultiline
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    keyboardType: widget.keyboardType,
                    textCapitalization: widget.textCapitalization,
                    textInputAction: widget.textInputAction,
                    autofillHints: widget.autofillHints,
                    inputFormatters: widget.inputFormatters,
                    maxLength: widget.maxLength,
                    minLines: widget.minLines,
                    maxLines: widget.maxLines,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    cursorColor: p.accent,
                    style: GoogleFonts.outfit(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      height: isMultiline ? 1.42 : 1.2,
                      color: p.textPrimary.withValues(
                        alpha: widget.enabled ? 1.0 : 0.65,
                      ),
                    ),
                    // Explicitly clear every ThemeData.inputDecorationTheme
                    // border & fill so no inner block appears inside the container.
                    decoration: InputDecoration(
                      counterText: '',
                      filled: false,
                      fillColor: Colors.transparent,
                      isDense: true,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.symmetric(
                        vertical: isMultiline ? 0 : 12,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      hintText: widget.hintText,
                      hintStyle: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        height: isMultiline ? 1.42 : 1.2,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                ),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 6),
                  widget.trailing!,
                ],
              ],
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 2),
            child: Text(
              widget.errorText!,
              style: GoogleFonts.outfit(
                color: s.errorColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
          ),
      ],
    );
  }
}

/// Single-border, soft-filled dropdown field matching [AuthDeskTextField].
class AuthDeskDropdownField extends StatefulWidget {
  final bool isDark;
  final String label;
  final String hintText;
  final List<String> items;
  final ValueNotifier<String?> valueListenable;
  final ValueChanged<String?> onChanged;
  final String? errorText;

  const AuthDeskDropdownField({
    super.key,
    required this.isDark,
    required this.label,
    required this.hintText,
    required this.items,
    required this.valueListenable,
    required this.onChanged,
    this.errorText,
  });

  @override
  State<AuthDeskDropdownField> createState() => _AuthDeskDropdownFieldState();
}

class _AuthDeskDropdownFieldState extends State<AuthDeskDropdownField> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final s = AuthDeskStyle(widget.isDark);
    final p = s.p;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final screenHeight = MediaQuery.of(context).size.height;

    final borderColor = hasError
        ? s.errorColor
        : _isOpen
        ? p.accent
        : p.border;
    final borderWidth = (_isOpen || hasError) ? 1.4 : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          height: 46,
          decoration: BoxDecoration(
            color: _isOpen ? p.surface : s.fieldFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: _isOpen
                ? [
                    BoxShadow(
                      color: s.focusRing,
                      blurRadius: 0,
                      spreadRadius: 2.5,
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: DropdownButton2<String>(
              items: widget.items
                  .map(
                    (item) => DropdownItem<String>(
                      value: item,
                      child: Text(
                        item,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              valueListenable: widget.valueListenable,
              hint: Text(
                widget.hintText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: p.textMuted,
                ),
              ),
              onChanged: widget.onChanged,
              onMenuStateChange: (open) {
                if (mounted) setState(() => _isOpen = open);
              },
              isExpanded: true,
              underline: const SizedBox.shrink(),
              buttonStyleData: const ButtonStyleData(
                height: 46,
                padding: EdgeInsets.symmetric(horizontal: 12),
              ),
              dropdownStyleData: DropdownStyleData(
                maxHeight: screenHeight * 0.36,
                offset: const Offset(0, -4),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
              ),
              iconStyleData: IconStyleData(
                icon: AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 150),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: p.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 2),
            child: Text(
              widget.errorText!,
              style: GoogleFonts.outfit(
                color: s.errorColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
          ),
      ],
    );
  }
}

/// Primary CTA button styled for Elevated Card Desk auth screens.
class AuthDeskPrimaryButton extends StatelessWidget {
  final bool isDark;
  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;
  final bool showArrow;

  const AuthDeskPrimaryButton({
    super.key,
    required this.isDark,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.showArrow = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: Material(
        color: p.primaryButtonBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: isLoading ? null : onPressed,
          child: Center(
            child: isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.1,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        p.primaryButtonInk,
                      ),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: p.primaryButtonInk,
                          height: 1.1,
                        ),
                      ),
                      if (showArrow) ...[
                        const SizedBox(width: 7),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 17,
                          color: p.primaryButtonInk,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Subtle dashed-border secondary button for Guest access.
class AuthDeskGuestButton extends StatelessWidget {
  final bool isDark;
  final String label;
  final VoidCallback onPressed;

  const AuthDeskGuestButton({
    super.key,
    required this.isDark,
    required this.onPressed,
    this.label = 'Explore as Guest',
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(isDark);
    return CustomPaint(
      painter: _DashedRRectPainter(
        color: p.border,
        radius: 12,
        strokeWidth: 1.15,
        dashWidth: 5,
        dashGap: 4,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 44,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                    height: 1.1,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: 15, color: p.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashGap;

  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashGap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
