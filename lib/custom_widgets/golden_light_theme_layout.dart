import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Shared background wrapper used across Light screens.
/// Styled with the Home theme canvas: Espresso Refined (#FBF7EE) in light mode
/// and Night Desk (#121417) in dark mode.
class GradientTopLayout extends StatelessWidget {
  final Widget? headerContent;
  final Widget child;
  final String? screenName;
  final Widget? fixedPositionWidget;
  final bool? keepExpanded;

  const GradientTopLayout({
    super.key,
    this.headerContent,
    required this.child,
    this.screenName,
    this.fixedPositionWidget,
    this.keepExpanded,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDarkMode);

    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            color: p.canvas,
          ),
        ),
        if (screenName == "home")
          Column(
            children: [
              if (headerContent != null)
                SafeArea(child: Center(child: headerContent)),
              if (fixedPositionWidget != null) fixedPositionWidget!,
              if (keepExpanded == false)
                Expanded(child: child)
              else
                Expanded(child: SingleChildScrollView(child: child)),
            ],
          )
        else
          SingleChildScrollView(
            child: Column(
              children: [
                if (headerContent != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24.0),
                    child: SafeArea(child: Center(child: headerContent)),
                  ),
                child,
              ],
            ),
          ),
      ],
    );
  }
}
