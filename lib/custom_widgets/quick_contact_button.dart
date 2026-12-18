import 'dart:io' show Platform;

import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Mirrors the vertical footprint of [CustomBottomNav] so overlays and scroll
/// padding stay in sync across iOS and Android (gesture & 3-button nav).
double _bottomNavFootprint(BuildContext context) {
  final mq = MediaQuery.of(context);
  final navHeight = (mq.size.width * 0.15).clamp(56.0, 74.0);
  final inset = mq.padding.bottom;
  final double navBottomSpacing = Platform.isIOS
      ? (inset > 0 ? inset * 0.4 + 6.0 : 10.0)
      : (inset > 0 ? inset + 10.0 : 20.0);
  return navHeight + navBottomSpacing;
}

/// Bottom padding for scrollable screens that show [CustomBottomNav] without
/// the floating contact pill.
double bottomNavClearance(BuildContext context) =>
    _bottomNavFootprint(context) + 20.0;

/// Bottom padding for scrollable screens that show both [CustomBottomNav]
/// and [quickContactOverlay], so the last section is never obscured.
double homeBottomPadding(BuildContext context) =>
    _bottomNavFootprint(context) + 78.0;

/// Stack child that floats [QuickContactButton] just above [CustomBottomNav].
/// Only shown to prospects/clients (user, guest, client), not internal roles.
/// Slides in/out smoothly when [visible] changes and shrinks to an icon-only
/// circle while [compact] is true (e.g. during downward scrolling).
Widget quickContactOverlay(
  BuildContext context, {
  bool isLight = false,
  String? whatsappMessage,
  bool visible = true,
  bool compact = false,
}) {
  final role = context.watch<RealTimeRoleProvider>().role?.toLowerCase();
  final isProspect =
      role == null ||
      role.isEmpty ||
      role == "user" ||
      role == "users" ||
      role == "guest" ||
      role == "client";
  final show = visible && isProspect;

  return Positioned(
    right: 18,
    bottom: _bottomNavFootprint(context) + 12,
    child: IgnorePointer(
      ignoring: !show,
      child: AnimatedSlide(
        offset: show ? Offset.zero : const Offset(0, 0.5),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: QuickContactButton(
            isLight: isLight,
            whatsappMessage: whatsappMessage,
            compact: compact,
          ),
        ),
      ),
    ),
  );
}

/// Floating "Talk to a Lawyer" button. Tapping it opens a small sheet with
/// one-tap Call and WhatsApp actions, so a prospect can reach the firm
/// instantly without filling a form or logging in.
class QuickContactButton extends StatelessWidget {
  final bool isLight;
  final String? whatsappMessage;
  final bool compact;

  const QuickContactButton({
    super.key,
    this.isLight = false,
    this.whatsappMessage,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(!isLight);
    final bg = isLight ? HomePalette.espresso : const Color(0xFF1A1D22);
    final borderCol = isLight
        ? const Color.fromRGBO(242, 206, 99, 0.35)
        : p.border;
    final accentCol = isLight ? HomePalette.softGold : p.accent;
    return Semantics(
      button: true,
      label: "Talk to a lawyer",
      child: Material(
        color: bg,
        elevation: 6,
        shadowColor: Colors.black38,
        shape: StadiumBorder(side: BorderSide(color: borderCol, width: 1)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => showQuickContactSheet(
            context,
            isLight: isLight,
            whatsappMessage: whatsappMessage,
          ),
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 13 : 16,
              vertical: 12,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.support_agent, color: accentCol, size: 22),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: compact
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            "Talk to a Lawyer",
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with Call / WhatsApp actions.
Future<void> showQuickContactSheet(
  BuildContext context, {
  bool isLight = false,
  String? whatsappMessage,
}) {
  final p = HomePalette(!isLight);
  final gold = p.goldHighlight;
  final bg = p.canvas;
  final titleColor = p.textPrimary;
  final bodyColor = p.textSecondary;

  return showModalBottomSheet(
    context: context,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: bodyColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Talk to a legal expert",
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Free first consultation · 100% confidential",
                style: GoogleFonts.outfit(fontSize: 14, color: bodyColor),
              ),
              const SizedBox(height: 20),
              _ContactTile(
                icon: Icons.call,
                iconBg: gold,
                title: "Call now",
                subtitle: FirmContact.phoneE164,
                titleColor: titleColor,
                subtitleColor: bodyColor,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (context.mounted) {
                    FirmContact.call(context);
                  }
                },
              ),
              const SizedBox(height: 12),
              _ContactTile(
                icon: Icons.chat,
                iconBg: const Color(0xFF25D366),
                title: "Chat on WhatsApp",
                subtitle: "Usually replies quickly",
                titleColor: titleColor,
                subtitleColor: bodyColor,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (context.mounted) {
                    FirmContact.whatsapp(context, message: whatsappMessage);
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Color titleColor;
  final Color subtitleColor;
  final VoidCallback onTap;

  const _ContactTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.titleColor,
    required this.subtitleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: subtitleColor.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: iconBg,
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: subtitleColor),
            ],
          ),
        ),
      ),
    );
  }
}
