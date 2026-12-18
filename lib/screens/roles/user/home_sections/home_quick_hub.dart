import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// Client Home quick hub: "Your case toolkit" (Payments & Bank Details).
class HomeQuickHub extends StatelessWidget {
  final HomePalette palette;
  final String? userName;

  const HomeQuickHub({super.key, required this.palette, this.userName});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _HubTileData(
        icon: Icons.currency_rupee_rounded,
        title: "Payments",
        subtitle: "QR code & firm A/C",
        onTap: () => context.pushNamed(AppScreenNames.paymentViewScreen),
      ),
      _HubTileData(
        icon: Icons.account_balance_outlined,
        title: "My Details",
        subtitle: "Your enrolled loans",
        onTap: () => context.pushNamed(AppScreenNames.bankDetailsScreen),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HomeSectionHeader(
          palette: palette,
          title: "Your case toolkit",
          subtitle: "Quick access to your case essentials",
          actionLabel: "Casedesk",
          onAction: () =>
              context.pushNamed(AppScreenNames.overviewCaseDeskScreen),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _HubTile(palette: palette, data: tiles[0]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HubTile(palette: palette, data: tiles[1]),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HubTileData {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubTileData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

class _HubTile extends StatelessWidget {
  final HomePalette palette;
  final _HubTileData data;

  const _HubTile({required this.palette, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: data.onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: p.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(data.icon, size: 19, color: p.accent),
              ),
              const SizedBox(height: 10),
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                data.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: p.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
