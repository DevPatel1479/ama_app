import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/send_notification_sheet.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/images/realtime_image_provider.dart';
import 'package:ama_legal_solutions/provider/leading_organisation/leading_organisation_slider_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_blogs_section.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Shared compact header for both Dark (Night Desk) and Light (Espresso
/// Refined) Home screens.
class HomeHeaderBar extends StatelessWidget {
  final bool isDark;
  final String? userName;
  final String? userEmail;
  final String? userPhone;
  final String? userRole;

  const HomeHeaderBar({
    super.key,
    required this.isDark,
    this.userName,
    this.userEmail,
    this.userPhone,
    this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(isDark);
    final roleProvider = context.watch<RealTimeRoleProvider>();
    final roleLower = (roleProvider.role ?? userRole)?.toLowerCase();
    final isGuest =
        roleLower == null || roleLower.isEmpty || roleLower == "guest";
    final iconColor = p.textPrimary;

    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: HomeSpace.side),
        child: Row(
          children: [
            // Left: AMA Legal Solutions brand mark & wordmark
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _AmaBrandLockup(palette: p),
              ),
            ),

            // Right: Theme toggle + Notification bell + Account avatar
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Consumer<ThemeProvider>(
                  builder: (context, themeProvider, _) {
                    final dark = themeProvider.isDarkMode;
                    return _iconButton(
                      tooltip: dark
                          ? "Switch to light mode"
                          : "Switch to dark mode",
                      onTap: () => themeProvider.setTheme(!dark),
                      child: Icon(
                        dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 21,
                        color: dark
                            ? p.accent
                            : iconColor.withValues(alpha: 0.88),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 2),

                // Notification bell + real-time unread dot
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _iconButton(
                      tooltip: "Notifications",
                      onTap: () => _handleNotificationsTap(context, roleLower),
                      child: Icon(
                        Icons.notifications_outlined,
                        size: 22,
                        color: iconColor,
                      ),
                    ),
                    Consumer<RealtimeNotificationProvider>(
                      builder: (context, provider, _) {
                        if (roleLower == "admin" || !provider.hasUnread) {
                          return const SizedBox.shrink();
                        }
                        return Positioned(
                          right: 7,
                          top: 7,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD93025),
                              shape: BoxShape.circle,
                              border: Border.all(color: p.canvas, width: 1.5),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(width: 6),

                // Far right: Profile avatar (tap opens Account; long-press in debug switches preview role)
                Consumer<ProfileProvider>(
                  builder: (context, provider, _) {
                    final rawPhotoUrl = (!isGuest && provider.hasProfilePhoto)
                        ? provider.profilePhotoUrl
                        : null;
                    final photoUrl =
                        (rawPhotoUrl != null && rawPhotoUrl.isNotEmpty)
                        ? (provider.photoVersion > 0
                              ? "$rawPhotoUrl${rawPhotoUrl.contains('?') ? '&' : '?'}v=${provider.photoVersion}"
                              : rawPhotoUrl)
                        : null;
                    return Semantics(
                      button: true,
                      label: "Account",
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onLongPress: kDebugMode
                            ? () => _showDebugRoleSwitcher(context, p)
                            : null,
                        onTap: () {
                          context.pushNamed(
                            AppScreenNames.userAccount,
                            queryParameters: {
                              "name": userName ?? "",
                              "email": userEmail ?? "",
                              "profile_photo": photoUrl ?? AppAssets.userIcon,
                              "phone": userPhone ?? "",
                              "role": roleProvider.role ?? userRole ?? "",
                            },
                          );
                        },
                        child: _avatar(p, photoUrl),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDebugRoleSwitcher(BuildContext context, HomePalette p) {
    if (!kDebugMode) return;
    final roleProvider = context.read<RealTimeRoleProvider>();
    final current = roleProvider.role?.toLowerCase();
    final actual = roleProvider.actualRole ?? "guest";

    const roles = [
      (
        id: "guest",
        label: "Guest",
        desc:
            "Logged-out view · prompts sign-in on restricted actions · 3 tabs",
        icon: Icons.person_off_outlined,
      ),
      (
        id: "user",
        label: "User",
        desc:
            "Signed-in user · can book calls, post AMA & view alerts · 3 tabs",
        icon: Icons.person_outline,
      ),
      (
        id: "client",
        label: "Client",
        desc: "Track My Case · Case toolkit · 4 tabs",
        icon: Icons.timeline_rounded,
      ),
      (
        id: "advocate",
        label: "Advocate",
        desc: "Your assigned leads · Advocate list · 3 tabs",
        icon: Icons.gavel_outlined,
      ),
      (
        id: "admin",
        label: "Admin",
        desc: "All leads · Casedesk · AMA · Push history · 3 tabs",
        icon: Icons.admin_panel_settings_outlined,
      ),
      (
        id: "legal_expert",
        label: "Legal Expert",
        desc: "Open AMA questions · 2 tabs",
        icon: Icons.forum_outlined,
      ),
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: p.canvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.textMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "DEBUG ONLY · UI PREVIEW",
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text("Preview Role UI", style: p.sectionTitle),
                const SizedBox(height: 2),
                Text(
                  "Switches UI in memory only. Never touches Firestore or release builds.",
                  style: p.caption,
                ),
                const SizedBox(height: 14),
                for (final r in roles) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          roleProvider.setDebugPreviewRole(r.id);
                          Navigator.pop(sheetCtx);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: current == r.id ? p.pillBg : p.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: current == r.id ? p.accent : p.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                r.icon,
                                size: 20,
                                color: current == r.id
                                    ? p.accent
                                    : p.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.label,
                                      style: GoogleFonts.outfit(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(r.desc, style: p.caption),
                                  ],
                                ),
                              ),
                              if (current == r.id)
                                Icon(
                                  Icons.check_circle,
                                  size: 19,
                                  color: p.accent,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                if (roleProvider.isDebugRoleOverridden) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () {
                        roleProvider.setDebugPreviewRole(null);
                        Navigator.pop(sheetCtx);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.textPrimary,
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        "Reset to signed-in role ($actual)",
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(HomePalette p, String? photoUrl) {
    const double outerSize = 36;
    return Container(
      width: outerSize,
      height: outerSize,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.canvas,
        border: Border.all(color: p.border, width: 1.2),
      ),
      child: ClipOval(
        child: Container(
          color: p.surfaceAlt,
          child: photoUrl != null && photoUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: photoUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) =>
                      Image.asset(AppAssets.userIcon, fit: BoxFit.cover),
                  errorWidget: (_, __, ___) =>
                      Image.asset(AppAssets.userIcon, fit: BoxFit.cover),
                )
              : Image.asset(AppAssets.userIcon, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _iconButton({
    required String tooltip,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 38, height: 38, child: Center(child: child)),
      ),
    );
  }

  void _handleNotificationsTap(BuildContext context, String? roleLower) {
    if (roleLower == null || roleLower.isEmpty || roleLower == "guest") {
      showDialog(
        context: context,
        builder: (dialogCtx) => LoginRequiredDialog(
          isDarkTheme: isDark,
          title: "Stay updated on your queries",
          message:
              "Create a free account to receive updates and answers from our legal team.",
          redirectPath: AppPathsForScreen.notificationPath,
          onLoginPressed: () {
            if (Navigator.of(dialogCtx).canPop()) {
              Navigator.of(dialogCtx).pop();
            }
            if (context.mounted) {
              context.pushNamed(AppScreenNames.logIn);
            }
          },
        ),
      );
      return;
    }

    if (roleLower != "admin") {
      context.read<RealtimeNotificationProvider>().clearUnread();
    }

    if (roleLower == "admin") {
      final userId = "${userRole ?? 'admin'}_${userPhone ?? ''}";
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => SendNotificationSheet(userId: userId),
      );
    } else {
      context.pushNamed(AppScreenNames.notificationScreen);
    }
  }
}

/// AMA Legal Solutions official cube mark + stacked wordmark for the Home bar.
class _AmaBrandLockup extends StatelessWidget {
  final HomePalette palette;

  const _AmaBrandLockup({required this.palette});

  @override
  Widget build(BuildContext context) {
    final logoAsset = palette.isDark
        ? AppAssets.amaLogoDark
        : AppAssets.amaLogoLight;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          logoAsset,
          width: 34.5,
          height: 30,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
          semanticLabel: "AMA Legal Solutions",
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "AMA LEGAL",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: palette.textPrimary,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                "SOLUTIONS",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.65,
                  color: palette.accent,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Refreshes all Home screen data sources on pull-to-refresh (read-only).
Future<void> refreshHomeData(
  BuildContext context,
  Future<void> Function() refetchUser,
) async {
  final role = context.read<RealTimeRoleProvider>().role?.toLowerCase();
  if (role == "legal_expert") {
    await context.read<QuestionProvider>().fetchQuestionsSilently(
      context,
      reset: true,
    );
  } else {
    final images = context.read<RealtimeImageProvider>();
    final orgs = context.read<LeadingOrganisationSliderProvider>();
    images.listenImages("home");
    orgs.init();
    if (role == "client") {
      final phone = await LocalStorageHelper.getString("userPhone");
      await Future.wait([
        HomeBlogsRepository.refresh(),
        if (context.mounted)
          context.read<UserInfoProvider>().fetchUserInfo(
            context,
            true,
            silent: true,
          ),
        if (phone != null && phone.trim().isNotEmpty && context.mounted)
          context.read<RemarksProvider>().fetchRemarks("", phone.trim()),
      ]);
    } else if (role == null ||
        role.isEmpty ||
        role == "guest" ||
        role == "user" ||
        role == "users") {
      await HomeBlogsRepository.refresh();
    }
  }

  await refetchUser();
}
