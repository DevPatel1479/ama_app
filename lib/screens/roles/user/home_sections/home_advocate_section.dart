import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// Focused Consumer Trust–style Home workspace for the Advocate role, styled
/// with the existing AMA Connect palette (Espresso Refined / Night Desk).
class HomeAdvocateSection extends StatelessWidget {
  final HomePalette palette;
  final String? userName;

  const HomeAdvocateSection({super.key, required this.palette, this.userName});

  void _openLeads(BuildContext context) {
    context.pushNamed(
      AppScreenNames.amaLeadsScreen,
      queryParameters: {"name": userName ?? ""},
    );
  }

  @override
  Widget build(BuildContext context) {
    return _StaffWorkspace(
      palette: palette,
      bannerTitle: "Your assigned leads",
      bannerSubtitle: "Call your AMA & BillCut leads directly",
      bannerButtonLabel: "Leads",
      onBannerTap: () => _openLeads(context),
      rows: [
        _StaffRow(
          icon: Icons.work_outline_rounded,
          title: "Client queries",
          subtitle: "Pending casedesk tickets",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.caseDeskPath),
        ),
        _StaffRow(
          icon: Icons.chat_bubble_outline_rounded,
          title: "AMA questions",
          subtitle: "Answer public queries",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.amaPath),
        ),
        _StaffRow(
          icon: Icons.notifications_none_rounded,
          title: "Notifications",
          subtitle: "Alerts and assignments",
          onTap: () => context.pushNamed(AppScreenNames.notificationScreen),
        ),
      ],
    );
  }
}

/// Focused Consumer Trust–style Home workspace for the Admin role, styled
/// with the existing AMA Connect palette (Espresso Refined / Night Desk).
class HomeAdminSection extends StatelessWidget {
  final HomePalette palette;

  const HomeAdminSection({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    return _StaffWorkspace(
      palette: palette,
      bannerTitle: "All AMA & BillCut leads",
      bannerSubtitle: "Monitor enquiries and assignees across the firm",
      bannerButtonLabel: "Leads",
      onBannerTap: () => context.pushNamed(AppScreenNames.adminAmaLeadsScreen),
      rows: [
        _StaffRow(
          icon: Icons.work_outline_rounded,
          title: "Open casedesk",
          subtitle: "Active client queries",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.caseDeskPath),
        ),
        _StaffRow(
          icon: Icons.chat_bubble_outline_rounded,
          title: "AMA forum",
          subtitle: "Moderate and answer",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.amaPath),
        ),
        _StaffRow(
          icon: Icons.history_rounded,
          title: "Notification history",
          subtitle: "Sent broadcasts",
          onTap: () =>
              context.pushNamed(AppScreenNames.notificationHistoryScreen),
        ),
      ],
    );
  }
}

class _StaffWorkspace extends StatelessWidget {
  final HomePalette palette;
  final String bannerTitle;
  final String bannerSubtitle;
  final String bannerButtonLabel;
  final VoidCallback onBannerTap;
  final List<_StaffRow> rows;

  const _StaffWorkspace({
    required this.palette,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerButtonLabel,
    required this.onBannerTap,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Top Leads Banner Card ----
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: p.isDark ? p.heroBg : p.surfaceAlt,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bannerTitle,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bannerSubtitle,
                      style: p.caption.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: onBannerTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.primaryButtonBg,
                  foregroundColor: p.primaryButtonInk,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  bannerButtonLabel,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ---- Grouped Action Rows ----
        Container(
          decoration: p.card(radius: 16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(color: p.border, height: 1, thickness: 1),
                _StaffListTile(palette: p, data: rows[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StaffRow {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _StaffRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

class _StaffListTile extends StatelessWidget {
  final HomePalette palette;
  final _StaffRow data;

  const _StaffListTile({required this.palette, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.isDark ? p.pillBg : p.surfaceAlt,
                ),
                child: Icon(
                  data.icon,
                  size: 20,
                  color: p.isDark ? p.accent : p.textPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: p.caption.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
