import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_action_sections.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_advocate_section.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_blogs_section.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_legal_expert_section.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_quick_hub.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_trust_sections.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Shared Home content used by both the Dark (Night Desk) and Light
/// (Espresso Refined) Home screens.
///
/// - Advocate: Focused Consumer Trust–style workspace (enquiries banner + 4 clean list rows)
/// - Client: Banner -> Consult -> Track My Case -> Your case toolkit -> Closing CTA
/// - Guest / User / Admin / Legal Expert: Full Home sections with role-aware actions & hub
class HomeSections extends StatelessWidget {
  final bool isDark;
  final String? userName;

  const HomeSections({super.key, required this.isDark, this.userName});

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(isDark);
    final role = context.watch<RealTimeRoleProvider>().role?.toLowerCase();
    final isClient = role == "client";
    const gap = SizedBox(height: HomeSpace.section);

    if (role == "advocate") {
      return HomeThemeScope(
        isLight: !isDark,
        child: HomeAdvocateSection(palette: p, userName: userName),
      );
    }

    if (role == "admin") {
      return HomeThemeScope(
        isLight: !isDark,
        child: HomeAdminSection(palette: p),
      );
    }

    if (role == "legal_expert") {
      return HomeThemeScope(
        isLight: !isDark,
        child: HomeLegalExpertSection(palette: p),
      );
    }

    return HomeThemeScope(
      isLight: !isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeBlogHeroSlider(
            palette: p,
            onBannerTap: (post) => isClient
                ? FirmContact.openUrl(context, post.url)
                : openConsultation(context),
          ),
          const SizedBox(height: 16),
          HomeQuickActions(palette: p),
          const SizedBox(height: 14),
          HomePrimaryCta(palette: p, userName: userName),
          if (!isClient) ...[
            gap,
            HomeTrustStrip(palette: p),
            gap,
            HomeTrustedBy(palette: p),
            gap,
            HomeReviews(palette: p),
            gap,
            HomeBlogsSection(palette: p),
          ],
          if (isClient) ...[gap, HomeQuickHub(palette: p, userName: userName)],
          if (!isClient) ...[gap, HomeClosingCta(palette: p)],
        ],
      ),
    );
  }
}
