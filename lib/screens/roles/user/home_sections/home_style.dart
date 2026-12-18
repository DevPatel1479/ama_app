import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for the Espresso Refined (light) and Night Desk (dark)
/// themes. Single source of truth for all Home sections.
class HomePalette {
  final bool isDark;
  const HomePalette(this.isDark);

  // Core brand constants (kept compatible with existing references)
  static const Color softGold = Color(0xFFF2CE63);
  static const Color gold = Color(0xFFE2BC42);
  static const Color goldInk = Color(0xFF9A7408);
  static const Color espresso = Color(0xFF2D2319);
  static const Color cream = Color(0xFFFBF7EE);
  static const Color nightCanvas = Color(0xFF121417);
  static const Color nightAmber = softGold;

  /// Scaffold / page background.
  Color get canvas => isDark ? nightCanvas : cream;

  /// Primary card surface.
  Color get surface => isDark ? const Color(0xFF1B1E23) : Colors.white;

  /// Subtle secondary surface (avatar fill, chips, raised dark elements).
  Color get surfaceAlt =>
      isDark ? const Color(0xFF23272E) : const Color(0xFFF3EBDD);

  /// Crisp hairline border.
  Color get border =>
      isDark ? const Color(0xFF2A2E35) : const Color(0xFFE9DFCC);

  /// Header bottom divider border.
  Color get headerBorder =>
      isDark ? const Color(0xFF292D34) : const Color(0xFFEAE0CD);

  /// Primary ink (warm ivory in dark mode, espresso in light mode).
  Color get textPrimary => isDark ? const Color(0xFFECE7DF) : espresso;

  /// Secondary readable body text.
  Color get textSecondary =>
      isDark ? const Color(0xFFB9B4AC) : const Color(0xFF5F5347);

  /// Muted captions & metadata.
  Color get textMuted =>
      isDark ? const Color(0xFF9A968F) : const Color(0xFF766A5C);

  /// Accessible accent for text links, icons, and badges.
  Color get accent => isDark ? softGold : goldInk;

  /// Alias kept for existing references.
  Color get goldText => accent;

  /// Soft gold for stars, underlines, and active highlights.
  Color get goldHighlight => isDark ? softGold : gold;

  /// Soft tinted pill background for icon badges & chips.
  Color get pillBg => isDark
      ? const Color.fromRGBO(242, 206, 99, 0.14)
      : const Color.fromRGBO(242, 206, 99, 0.24);

  /// Primary filled button surface & foreground.
  Color get primaryButtonBg => isDark ? softGold : espresso;
  Color get primaryButtonInk => isDark ? nightCanvas : const Color(0xFFFFFBF1);

  // ---- Primary Hero CTA Card tokens ----
  Color get heroBg => isDark ? const Color(0xFF20242B) : espresso;
  Color get heroInk =>
      isDark ? const Color(0xFFF2EDE4) : const Color(0xFFFFFBF1);
  Color get heroMuted => isDark
      ? const Color.fromRGBO(242, 237, 228, 0.74)
      : const Color.fromRGBO(255, 251, 241, 0.78);
  Color get heroAccent => softGold;
  Color get heroBtnBg => softGold;
  Color get heroBtnInk => isDark ? nightCanvas : const Color(0xFF1E160F);

  // ---- Closing WhatsApp CTA Card tokens ----
  Color get closingBg =>
      isDark ? const Color(0xFF1E2127) : const Color(0xFFF4EBDA);
  Color get closingBtnBg => isDark ? softGold : espresso;
  Color get closingBtnInk => isDark ? nightCanvas : const Color(0xFFFFFBF1);

  // ---- Shimmer tokens ----
  Color get shimmerBase =>
      isDark ? const Color(0xFF1B1E23) : const Color(0xFFEDE5D5);
  Color get shimmerHighlight =>
      isDark ? const Color(0xFF262A32) : const Color(0xFFF7F2E7);

  BoxDecoration card({double radius = 16, Color? color}) => BoxDecoration(
    color: color ?? surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border),
    boxShadow: isDark
        ? null
        : const [
            BoxShadow(
              color: Color.fromRGBO(45, 35, 25, 0.06),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
  );

  // ---- Typography (Outfit across the entire app) ----
  TextStyle get sectionTitle => GoogleFonts.outfit(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    height: 1.2,
  );

  TextStyle get cardTitle => GoogleFonts.outfit(
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    height: 1.25,
  );

  TextStyle get body => GoogleFonts.outfit(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: textSecondary,
    height: 1.42,
  );

  TextStyle get caption => GoogleFonts.outfit(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: textMuted,
    height: 1.3,
  );
}

/// Spacing scale used across Home sections.
class HomeSpace {
  static const double side = 16;
  static const double section = 26;
  static const double inner = 12;
}

/// Two-line header greeting with the Espresso Refined burnished-gold underline.
class HomeGreeting extends StatelessWidget {
  final bool isDark;
  final String? subtitle;
  const HomeGreeting({super.key, required this.isDark, this.subtitle});

  static String _salutation() {
    final h = DateTime.now().hour;
    if (h < 12) return "Good morning";
    if (h < 17) return "Good afternoon";
    return "Good evening";
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(isDark);
    return ValueListenableBuilder<String?>(
      valueListenable: globalUserName,
      builder: (context, name, _) {
        final first = (name == null || name.trim().isEmpty)
            ? null
            : name.trim().split(RegExp(r"\s+")).first;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              first == null ? _salutation() : "${_salutation()}, $first",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle ?? "How can we help today?",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: p.textMuted,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 22,
              height: 2,
              decoration: BoxDecoration(
                color: p.goldHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "Title ............ View all ›" header used by every Home section.
class HomeSectionHeader extends StatelessWidget {
  final HomePalette palette;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const HomeSectionHeader({
    super.key,
    required this.palette,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: HomeSpace.inner),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: palette.sectionTitle),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: palette.caption),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: palette.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                "$actionLabel ›",
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
