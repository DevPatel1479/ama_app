import 'dart:math' as math;

import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared 6-box OTP input used by the Dark and Light login screens.
///
/// Features:
/// * Responsive box sizing from available width (safe inside elevated cards)
/// * Single clean border with live focus glow & filled-state feedback
///   (explicitly disables Material 3 `inputDecorationTheme` inner borders/fill)
/// * Digits only, paste / SMS autofill, backspace jumps to previous box
class OtpInputRow extends StatefulWidget {
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final bool isDark;
  final Future<void> Function() onCompleted;
  final bool softSurface;

  const OtpInputRow({
    super.key,
    required this.controllers,
    required this.focusNodes,
    required this.isDark,
    required this.onCompleted,
    this.softSurface = true,
  });

  @override
  State<OtpInputRow> createState() => _OtpInputRowState();
}

class _OtpInputRowState extends State<OtpInputRow> {
  int get _length =>
      math.min(widget.controllers.length, widget.focusNodes.length);

  bool _isCompleting = false;
  bool _suppressListeners = false;

  @override
  void initState() {
    super.initState();
    _attachListeners(widget.focusNodes, widget.controllers);
  }

  @override
  void didUpdateWidget(covariant OtpInputRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNodes != widget.focusNodes ||
        oldWidget.controllers != widget.controllers) {
      _detachListeners(oldWidget.focusNodes, oldWidget.controllers);
      _attachListeners(widget.focusNodes, widget.controllers);
    }
  }

  @override
  void dispose() {
    _detachListeners(widget.focusNodes, widget.controllers);
    super.dispose();
  }

  void _attachListeners(
    List<FocusNode> nodes,
    List<TextEditingController> controllers,
  ) {
    for (final node in nodes) {
      node.addListener(_handleStateChange);
    }
    for (final c in controllers) {
      c.addListener(_handleStateChange);
    }
  }

  void _detachListeners(
    List<FocusNode> nodes,
    List<TextEditingController> controllers,
  ) {
    for (final node in nodes) {
      node.removeListener(_handleStateChange);
    }
    for (final c in controllers) {
      c.removeListener(_handleStateChange);
    }
  }

  void _handleStateChange() {
    if (_suppressListeners) return;
    if (mounted) setState(() {});
  }

  void _setDigit(int index, String digit) {
    widget.controllers[index].value = TextEditingValue(
      text: digit,
      selection: TextSelection.collapsed(offset: digit.length),
    );
  }

  void _fillFrom(BuildContext context, int start, String digits) {
    if (_length == 0) return;
    _suppressListeners = true;
    var i = start;
    try {
      for (final ch in digits.split('')) {
        if (i >= _length) break;
        _setDigit(i, ch);
        i++;
      }
    } finally {
      _suppressListeners = false;
    }
    if (mounted) setState(() {});
    final next = i.clamp(0, _length - 1);
    widget.focusNodes[next].requestFocus();
  }

  Future<void> _onChanged(BuildContext context, int index, String raw) async {
    if (_length == 0) return;
    final digits = raw.replaceAll(RegExp(r'\D'), '');

    if (digits.isEmpty) {
      _setDigit(index, '');
    } else if (digits.length == 1) {
      if (index < _length - 1) {
        widget.focusNodes[index + 1].requestFocus();
      }
    } else if (digits.length == 2) {
      // User typed over an already-filled box: keep the newest digit.
      _setDigit(index, digits.substring(1));
      if (index < _length - 1) {
        widget.focusNodes[index + 1].requestFocus();
      }
    } else {
      // Paste / SMS autofill of the whole (or partial) code.
      final start = digits.length >= _length ? 0 : index;
      _fillFrom(context, start, digits);
    }

    final allFilled = List.generate(
      _length,
      (i) => widget.controllers[i].text.trim().isNotEmpty,
    ).every((filled) => filled);

    if (allFilled && !_isCompleting) {
      _isCompleting = true;
      FocusManager.instance.primaryFocus?.unfocus();
      try {
        await widget.onCompleted();
      } finally {
        _isCompleting = false;
      }
    }
  }

  KeyEventResult _onKey(BuildContext context, int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        widget.controllers[index].text.isEmpty &&
        index > 0) {
      widget.controllers[index - 1].clear();
      widget.focusNodes[index - 1].requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(widget.isDark);
    final softBg = widget.isDark
        ? const Color(0xFF171A1F)
        : const Color(0xFFFAF5EB);
    final idleFill = widget.softSurface ? softBg : p.surface;

    return AutofillGroup(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 7.0;
          final boxWidth =
              ((constraints.maxWidth - gap * (_length - 1)) / _length).clamp(
                36.0,
                50.0,
              );
          final boxHeight = (boxWidth * 1.12).clamp(44.0, 54.0);
          final fontSize = (boxWidth * 0.44).clamp(17.0, 21.0);

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(_length, (index) {
              final hasFocus = widget.focusNodes[index].hasFocus;
              final hasValue = widget.controllers[index].text.trim().isNotEmpty;

              final borderColor = hasFocus
                  ? p.accent
                  : hasValue
                  ? p.accent.withValues(alpha: 0.45)
                  : p.border;
              final borderWidth = hasFocus ? 1.5 : 1.0;
              final boxFill = hasFocus ? p.surface : idleFill;

              return GestureDetector(
                onTap: () => widget.focusNodes[index].requestFocus(),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOut,
                  width: boxWidth,
                  height: boxHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: boxFill,
                    border: Border.all(color: borderColor, width: borderWidth),
                    boxShadow: hasFocus
                        ? [
                            BoxShadow(
                              color: p.accent.withValues(
                                alpha: widget.isDark ? 0.20 : 0.14,
                              ),
                              blurRadius: 0,
                              spreadRadius: 2.5,
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: (_, event) => _onKey(context, index, event),
                    child: TextField(
                      controller: widget.controllers[index],
                      focusNode: widget.focusNodes[index],
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      keyboardType: TextInputType.number,
                      textInputAction: index == _length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      autofillHints: index == 0
                          ? const [AutofillHints.oneTimeCode]
                          : null,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        // allow a full paste into a single box
                        LengthLimitingTextInputFormatter(_length),
                      ],
                      cursorColor: p.accent,
                      cursorHeight: fontSize * 1.05,
                      style: GoogleFonts.outfit(
                        color: p.textPrimary,
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                      // Explicitly clear every ThemeData.inputDecorationTheme
                      // border & fill so no nested inner box is drawn.
                      decoration: const InputDecoration(
                        counterText: '',
                        filled: false,
                        fillColor: Colors.transparent,
                        isDense: true,
                        isCollapsed: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                      onChanged: (v) => _onChanged(context, index, v),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
