import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared app-wide palette alias backed by [HomePalette] so every screen uses
/// the exact same Espresso Refined (light) and Night Desk (dark) tokens.
typedef AppPalette = HomePalette;

/// Builds the global Material [ThemeData] matching the Home screen theme
/// (Espresso Refined light / Night Desk dark) with Outfit typography everywhere.
ThemeData buildAppTheme({required bool isDark}) {
  final p = HomePalette(isDark);
  final base = isDark ? ThemeData.dark() : ThemeData.light();
  final textTheme = GoogleFonts.outfitTextTheme(
    base.textTheme,
  ).apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);

  final colorScheme = isDark
      ? ColorScheme.dark(
          primary: p.accent,
          onPrimary: p.primaryButtonInk,
          secondary: p.goldHighlight,
          onSecondary: p.primaryButtonInk,
          surface: p.surface,
          onSurface: p.textPrimary,
          outline: p.border,
          error: const Color(0xFFEF6B6B),
        )
      : ColorScheme.light(
          primary: p.primaryButtonBg,
          onPrimary: p.primaryButtonInk,
          secondary: p.accent,
          onSecondary: Colors.white,
          surface: p.surface,
          onSurface: p.textPrimary,
          outline: p.border,
          error: const Color(0xFFB3261E),
        );

  return ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    cardColor: p.surface,
    dividerColor: p.border,
    fontFamily: GoogleFonts.outfit().fontFamily,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: p.textPrimary),
      titleTextStyle: GoogleFonts.outfit(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isDark ? p.surfaceAlt : HomePalette.espresso,
      contentTextStyle: GoogleFonts.outfit(
        color: isDark ? p.textPrimary : const Color(0xFFFFFBF1),
        fontSize: 14,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.primaryButtonBg,
        foregroundColor: p.primaryButtonInk,
        elevation: 0,
        textStyle: GoogleFonts.outfit(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: GoogleFonts.outfit(color: p.textMuted, fontSize: 14),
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
        borderSide: BorderSide(color: p.accent, width: 1.4),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.pillBg,
      selectionHandleColor: p.accent,
    ),
  );
}
