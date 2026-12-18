import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_ask_laywer_screen.dart';
import 'package:ama_legal_solutions/screens/features/light_theme/light_ask_laywer_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AskLaywerHelper extends StatefulWidget {
  final bool autoOpenQueryPopup;

  const AskLaywerHelper({super.key, this.autoOpenQueryPopup = false});

  @override
  State<AskLaywerHelper> createState() => _AskLaywerHelperState();
}

class _AskLaywerHelperState extends State<AskLaywerHelper> {
  bool _autoOpenConsumed = false;

  @override
  void didUpdateWidget(covariant AskLaywerHelper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.autoOpenQueryPopup && widget.autoOpenQueryPopup) {
      _autoOpenConsumed = false;
    }
  }

  void _markAutoOpenConsumed() {
    _autoOpenConsumed = true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final shouldAutoOpen = widget.autoOpenQueryPopup && !_autoOpenConsumed;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: isDark
          ? DarkAskLaywerScreen(
              key: const ValueKey('dark'),
              autoOpenQueryPopup: shouldAutoOpen,
              onAutoOpenConsumed: _markAutoOpenConsumed,
            )
          : LightAskLaywerScreen(
              key: const ValueKey('light'),
              autoOpenQueryPopup: shouldAutoOpen,
              onAutoOpenConsumed: _markAutoOpenConsumed,
            ),
    );
  }
}
