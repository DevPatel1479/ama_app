import 'dart:io';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/provider/auth/login_screen_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openReviewPage([BuildContext? context]) async {
  try {
    if (Platform.isAndroid) {
      const marketUrl =
          'market://details?id=com.ama.ama_legal_solutions&reviewId=0';
      const webUrl =
          'https://play.google.com/store/apps/details?id=com.ama.ama_legal_solutions&showAllReviews=true';

      final marketUri = Uri.parse(marketUrl);
      if (await canLaunchUrl(marketUri)) {
        final ok = await launchUrl(marketUri);
        if (ok) return;
      }
      final ok = await launchUrl(
        Uri.parse(webUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Play Store review page.'),
          ),
        );
      }
    } else if (Platform.isIOS) {
      const appStoreUrl =
          'itms-apps://itunes.apple.com/app/id6755156186?action=write-review';
      const webUrl =
          'https://apps.apple.com/app/id6755156186?action=write-review';

      final storeUri = Uri.parse(appStoreUrl);
      if (await canLaunchUrl(storeUri)) {
        final ok = await launchUrl(storeUri);
        if (ok) return;
      }
      final ok = await launchUrl(
        Uri.parse(webUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open App Store review page.'),
          ),
        );
      }
    }
  } catch (e) {
    debugPrint('openReviewPage failed: $e');
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open store review page.')),
      );
    }
  }
}

Future<void> openMap([BuildContext? context]) async {
  const address =
      "AMA LEGAL SOLUTIONS, 2493AP, Block G, Sushant Lok 2, Sector 57, Gurugram, Haryana 122011";
  final url =
      "https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}";
  if (context != null) {
    await FirmContact.openUrl(context, url);
    return;
  }
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('openMap failed: $e');
  }
}

Future<void> callPhone([BuildContext? context]) async {
  if (context != null) {
    await FirmContact.call(context);
    return;
  }
  try {
    await launchUrl(Uri(scheme: 'tel', path: FirmContact.phoneE164));
  } catch (e) {
    debugPrint('callPhone failed: $e');
  }
}

Future<void> sendEmail([BuildContext? context]) async {
  if (context != null) {
    await FirmContact.email(
      context,
      to: FirmContact.supportEmail,
      subject: 'AMA Legal Solutions Inquiry',
    );
    return;
  }
  try {
    final uri = Uri(
      scheme: 'mailto',
      path: FirmContact.supportEmail,
      queryParameters: const {'subject': 'AMA Legal Solutions Inquiry'},
    );
    await launchUrl(uri);
  } catch (e) {
    debugPrint('sendEmail failed: $e');
  }
}

/// Unified Minimal Editorial Account screen supporting both Espresso Refined
/// (light) and Night Desk (dark) themes via [HomePalette].
class UserAccountScreen extends StatefulWidget {
  final String name;
  final String email;
  final String profilePhoto;
  final String phone;
  final String role;

  const UserAccountScreen({
    super.key,
    required this.name,
    required this.email,
    required this.profilePhoto,
    required this.phone,
    required this.role,
  });

  @override
  State<UserAccountScreen> createState() => _UserAccountScreenState();
}

class _UserAccountScreenState extends State<UserAccountScreen> {
  String _effectiveRole(BuildContext context) {
    final liveRole = context.watch<RealTimeRoleProvider>().role?.trim();
    if (liveRole != null && liveRole.isNotEmpty) {
      return liveRole.toLowerCase();
    }
    final passedRole = widget.role.trim();
    if (passedRole.isNotEmpty) {
      return passedRole.toLowerCase();
    }
    return 'guest';
  }

  bool _isGuestRole(String role) =>
      role.isEmpty || role.toLowerCase() == 'guest';

  String _extractInitials(String rawName) {
    final cleaned = rawName.trim();
    if (cleaned.isEmpty) return '';
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _showLoginRequiredDialog(bool isDark) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => LoginRequiredDialog(
        isDarkTheme: isDark,
        onLoginPressed: () {
          if (Navigator.of(dialogContext).canPop()) {
            Navigator.of(dialogContext).pop();
          }
          if (mounted) {
            context.pushNamed(AppScreenNames.logIn);
          }
        },
      ),
    );
  }

  Future<String> _resolveActionRole() async {
    final liveRole = Provider.of<RealTimeRoleProvider>(
      context,
      listen: false,
    ).role?.trim();
    if (liveRole != null && liveRole.isNotEmpty) {
      return liveRole;
    }
    final storedRole = (await getUserRole())?.trim();
    if (storedRole != null && storedRole.isNotEmpty) {
      return storedRole;
    }
    final passedRole = widget.role.trim();
    if (passedRole.isNotEmpty) {
      return passedRole;
    }
    return 'guest';
  }

  /// Ensures 10-digit phone format for `/profile/update-profile` which
  /// prepends `91` on the backend (`login_users/91{phone}`).
  String _normalizePhoneForProfileApi(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return raw.trim();
  }

  Future<void> _showPhotoSourceSheet(bool isDark) async {
    final roleToCheck = await _resolveActionRole();
    if (!mounted) return;
    if (_isGuestRole(roleToCheck)) {
      _showLoginRequiredDialog(isDark);
      return;
    }

    final profileProvider = Provider.of<ProfileProvider>(
      context,
      listen: false,
    );
    if (profileProvider.isUpdating) return;

    final p = HomePalette(isDark);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: p.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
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
                    color: p.textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Change Profile Photo',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose how you would like to update your picture.',
                style: GoogleFonts.outfit(fontSize: 13, color: p.textSecondary),
              ),
              const SizedBox(height: 16),
              _buildPhotoSourceOption(
                p: p,
                icon: Icons.photo_library_outlined,
                title: 'Choose from Gallery',
                subtitle: 'Select an existing photo from your device',
                onTap: () => Navigator.of(sheetCtx).pop(ImageSource.gallery),
              ),
              const SizedBox(height: 10),
              _buildPhotoSourceOption(
                p: p,
                icon: Icons.camera_alt_outlined,
                title: 'Take a Photo',
                subtitle: 'Capture a new photo with your camera',
                onTap: () => Navigator.of(sheetCtx).pop(ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null || !mounted) return;
    await _pickAndUploadPhoto(source, roleToCheck);
  }

  static const int _maxPhotoBytes = 5 * 1024 * 1024; // 5 MB
  static const Set<String> _allowedPhotoExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'heic',
    'heif',
  };

  Future<void> _pickAndUploadPhoto(ImageSource source, String role) async {
    final profileProvider = Provider.of<ProfileProvider>(
      context,
      listen: false,
    );
    if (profileProvider.isUpdating) return;

    XFile? pickedFile;
    try {
      final picker = ImagePicker();
      pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
    } on PlatformException catch (e) {
      debugPrint('ImagePicker PlatformException: ${e.code} ${e.message}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Camera permission is required to take a photo.'
                  : 'Photo library permission is required to select a photo.',
            ),
          ),
        );
      }
      return;
    } catch (e) {
      debugPrint('ImagePicker error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not select photo. Please try again.'),
          ),
        );
      }
      return;
    }

    if (pickedFile == null || !mounted) return;

    final File imageFile = File(pickedFile.path);
    if (!await imageFile.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected image could not be read.')),
      );
      return;
    }

    final fileSize = await imageFile.length();
    if (!mounted) return;
    if (fileSize <= 0 || fileSize > _maxPhotoBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose an image smaller than 5 MB.'),
        ),
      );
      return;
    }

    final ext = pickedFile.path.contains('.')
        ? pickedFile.path.split('.').last.toLowerCase()
        : '';
    if (ext.isNotEmpty && !_allowedPhotoExtensions.contains(ext)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unsupported image format. Please choose JPG or PNG.'),
        ),
      );
      return;
    }

    final storedPhone = (await getUserPhone())?.trim() ?? '';
    final candidatePhone = storedPhone.isNotEmpty
        ? storedPhone
        : widget.phone.trim();
    final phone = _normalizePhoneForProfileApi(candidatePhone);

    if (!mounted) return;
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to update photo for this account.'),
        ),
      );
      return;
    }

    final oldUrl = profileProvider.profilePhotoUrl;
    final oldVersion = profileProvider.photoVersion;

    final updated = await profileProvider.updateProfilePhoto(
      context,
      phone: phone,
      role: role,
      newPhoto: imageFile,
    );

    if (updated) {
      if (oldUrl != null && oldUrl.isNotEmpty) {
        await CachedNetworkImage.evictFromCache(oldUrl);
        if (oldVersion > 0) {
          final sep = oldUrl.contains('?') ? '&' : '?';
          await CachedNetworkImage.evictFromCache('$oldUrl${sep}v=$oldVersion');
        }
      }
      final newUrl = profileProvider.profilePhotoUrl;
      if (newUrl != null && newUrl.isNotEmpty) {
        await CachedNetworkImage.evictFromCache(newUrl);
      }
    }
  }

  Widget _buildPhotoSourceOption({
    required HomePalette p,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: p.textMuted,
                      ),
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

  Future<void> _handleOpenMyProfile(bool isDark) async {
    final effective = await _resolveActionRole();

    if (!mounted) return;
    if (_isGuestRole(effective)) {
      _showLoginRequiredDialog(isDark);
      return;
    }

    context.pushNamed(
      AppScreenNames.portfolio,
      queryParameters: {"userRole": effective},
    );
  }

  Future<void> _handleDeleteAccountTap(bool isDark) async {
    final effective = await _resolveActionRole();

    if (!mounted) return;
    if (_isGuestRole(effective)) {
      _showLoginRequiredDialog(isDark);
      return;
    }

    context.pushNamed(AppScreenNames.deleteAccountRequestScreen);
  }

  Future<void> _handleLogoutTap(HomePalette p, bool isDark) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: p.border),
          ),
          title: Text(
            "Confirm Logout",
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          content: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Text(
              "Are you sure you want to log out?",
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 14.5, color: p.textSecondary),
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: p.textMuted),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                "Cancel",
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.primaryButtonBg,
                foregroundColor: p.primaryButtonInk,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                "Logout",
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    BuildContext? loadingDialogContext;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        loadingDialogContext = dialogCtx;
        return PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: p.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: p.goldHighlight),
                  const SizedBox(height: 16),
                  Text(
                    "Logging out...",
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Please wait",
                    style: GoogleFonts.outfit(fontSize: 14, color: p.textMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final loginProvider = context.read<LoginProvider>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.of(context);

    try {
      await loginProvider.logout(context, router: router, navigate: false);

      if (loadingDialogContext != null && loadingDialogContext!.mounted) {
        Navigator.of(loadingDialogContext!).pop();
      }
      messenger?.showSnackBar(
        const SnackBar(content: Text("Logged out successfully")),
      );
      router.go(AppPathsForScreen.logInPath);
    } catch (e) {
      if (loadingDialogContext != null && loadingDialogContext!.mounted) {
        Navigator.of(loadingDialogContext!).pop();
      }
      messenger?.showSnackBar(
        const SnackBar(content: Text("Logout failed. Please try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final bool isDark = themeProvider.isDarkMode;
    final HomePalette p = HomePalette(isDark);
    final String role = _effectiveRole(context);
    final bool isGuest = _isGuestRole(role);
    final bool showPayment = role == 'user' || isGuest;
    final Color dangerColor = isDark
        ? const Color(0xFFEF6B6B)
        : const Color(0xFFB3261E);

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: p.canvas,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.canvas,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          systemOverlayStyle: overlayStyle,
          shape: Border(bottom: BorderSide(color: p.headerBorder, width: 1)),
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.only(left: 4, right: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: "Back",
                  onPressed: () => AppNavigation.goBack(context),
                  icon: Image.asset(
                    AppAssets.backArrowIcon,
                    width: 22,
                    height: 22,
                    fit: BoxFit.contain,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 2),
                Text(
                  "Account",
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => themeProvider.toggleTheme(),
                  style: TextButton.styleFrom(
                    foregroundColor: p.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: const Size(48, 38),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    isDark ? "Light Mode" : "Dark Mode",
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Centered Editorial Profile Header ──
                _buildProfileHeader(p, isDark, isGuest),

                const SizedBox(height: 26),

                // ── Group 1: ACCOUNT ──
                _buildEyebrow(p, "ACCOUNT"),
                const SizedBox(height: 8),
                _buildCard(
                  p,
                  children: [
                    _buildListRow(
                      p: p,
                      icon: Icons.person_outline_rounded,
                      iconColor: p.accent,
                      title: "My Profile",
                      subtitle: "Personal & account details",
                      onTap: () => _handleOpenMyProfile(isDark),
                    ),
                    if (showPayment) ...[
                      _buildDivider(p),
                      _buildListRow(
                        p: p,
                        icon: Icons.credit_card_outlined,
                        iconColor: p.accent,
                        title: "Payment & Billing",
                        subtitle: "QR code & firm A/C",
                        onTap: () =>
                            context.pushNamed(AppScreenNames.paymentViewScreen),
                      ),
                    ],
                    _buildDivider(p),
                    _buildListRow(
                      p: p,
                      icon: Icons.star_rounded,
                      iconColor: p.goldHighlight,
                      title: "Rate AMA Legal Solutions",
                      subtitle: "Leave a store review",
                      onTap: () => openReviewPage(context),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // ── Group 2: CONTACT US (3-action bar only) ──
                _buildEyebrow(p, "CONTACT US"),
                const SizedBox(height: 8),
                _buildCard(
                  p,
                  padding: const EdgeInsets.all(12),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildContactTile(
                            p: p,
                            icon: Icons.phone_outlined,
                            label: "Call",
                            onTap: () => callPhone(context),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildContactTile(
                            p: p,
                            icon: Icons.mail_outline_rounded,
                            label: "Email",
                            onTap: () => sendEmail(context),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildContactTile(
                            p: p,
                            icon: Icons.location_on_outlined,
                            label: "Map",
                            onTap: () => openMap(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // ── Group 3: POLICIES ──
                _buildEyebrow(p, "POLICIES"),
                const SizedBox(height: 8),
                _buildCard(
                  p,
                  children: [
                    _buildListRow(
                      p: p,
                      icon: Icons.privacy_tip_outlined,
                      iconColor: p.textMuted,
                      title: "Privacy Policy",
                      onTap: () =>
                          context.pushNamed(AppScreenNames.policyScreen),
                    ),
                    _buildDivider(p),
                    _buildListRow(
                      p: p,
                      icon: Icons.article_outlined,
                      iconColor: p.textMuted,
                      title: "Terms and Conditions",
                      onTap: () => context.pushNamed(
                        AppScreenNames.termsAndConditionsScreen,
                      ),
                    ),
                    _buildDivider(p),
                    _buildListRow(
                      p: p,
                      icon: Icons.description_outlined,
                      iconColor: p.textMuted,
                      title: "Delete Account Policy",
                      onTap: () =>
                          context.pushNamed(AppScreenNames.deleteAccountScreen),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // ── Group 4: Session / Danger Actions ──
                _buildCard(
                  p,
                  children: [
                    if (isGuest)
                      _buildCenteredActionRow(
                        p: p,
                        label: "Sign In",
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                        onTap: () {
                          Provider.of<LoginProvider>(
                            context,
                            listen: false,
                          ).resetLoginState();
                          context.pushNamed(AppScreenNames.logIn);
                        },
                      )
                    else ...[
                      _buildCenteredActionRow(
                        p: p,
                        label: "Log Out",
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                        onTap: () => _handleLogoutTap(p, isDark),
                      ),
                      _buildDivider(p),
                      _buildCenteredActionRow(
                        p: p,
                        label: "Delete Account",
                        color: dangerColor,
                        fontWeight: FontWeight.w500,
                        onTap: () => _handleDeleteAccountTap(isDark),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(HomePalette p, bool isDark, bool isGuest) {
    return ValueListenableBuilder<String?>(
      valueListenable: globalUserName,
      builder: (context, liveName, _) {
        final rawName = (liveName != null && liveName.trim().isNotEmpty)
            ? liveName.trim()
            : widget.name.trim();
        final displayName = rawName.isNotEmpty
            ? rawName
            : (isGuest ? "Guest User" : "AMA Member");
        final initials = isGuest ? '' : _extractInitials(rawName);

        return Column(
          children: [
            // Double-ring Avatar with Camera Badge (signed-in roles only)
            Consumer<ProfileProvider>(
              builder: (context, provider, _) {
                final rawUrl = (provider.profilePhotoUrl ?? '').trim();
                final hasPhoto =
                    !isGuest && provider.hasProfilePhoto && rawUrl.isNotEmpty;
                final photoUrl = hasPhoto
                    ? (provider.photoVersion > 0
                          ? "$rawUrl${rawUrl.contains('?') ? '&' : '?'}v=${provider.photoVersion}"
                          : rawUrl)
                    : null;

                Widget fallbackAvatar() {
                  if (initials.isNotEmpty) {
                    return Center(
                      child: Text(
                        initials,
                        style: GoogleFonts.outfit(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                          letterSpacing: 0.5,
                        ),
                      ),
                    );
                  }
                  return Center(
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 38,
                      color: p.accent,
                    ),
                  );
                }

                return GestureDetector(
                  onTap: isGuest || provider.isUpdating
                      ? null
                      : () => _showPhotoSourceSheet(isDark),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.goldHighlight,
                            width: 1.5,
                          ),
                        ),
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.surfaceAlt,
                          ),
                          child: ClipOval(
                            child: photoUrl != null
                                ? CachedNetworkImage(
                                    imageUrl: photoUrl,
                                    fit: BoxFit.cover,
                                    width: 82,
                                    height: 82,
                                    placeholder: (_, __) => fallbackAvatar(),
                                    errorWidget: (_, __, ___) =>
                                        fallbackAvatar(),
                                  )
                                : fallbackAvatar(),
                          ),
                        ),
                      ),
                      if (!isGuest && provider.isUpdating)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(alpha: 0.35),
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: p.goldHighlight,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (!isGuest && !provider.isUpdating)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: p.primaryButtonBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.canvas, width: 2.5),
                            ),
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 14,
                              color: p.primaryButtonInk,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 14),

            // User Name
            Text(
              displayName,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
                height: 1.2,
              ),
            ),

            const SizedBox(height: 4),

            // User Email
            ValueListenableBuilder<String?>(
              valueListenable: globalEmail,
              builder: (context, liveEmail, _) {
                final rawEmail =
                    (liveEmail != null && liveEmail.trim().isNotEmpty)
                    ? liveEmail.trim()
                    : widget.email.trim();
                final displayEmail = rawEmail.isNotEmpty
                    ? rawEmail
                    : (isGuest ? "Sign in to access your legal profile" : "");
                if (displayEmail.isEmpty) return const SizedBox.shrink();
                return Text(
                  displayEmail,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: p.textMuted,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildEyebrow(HomePalette p, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        style: GoogleFonts.outfit(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.3,
          color: p.textMuted,
        ),
      ),
    );
  }

  Widget _buildCard(
    HomePalette p, {
    required List<Widget> children,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      decoration: p.card(radius: 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: p.surface,
          child: padding != null
              ? Padding(
                  padding: padding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                )
              : Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }

  Widget _buildDivider(HomePalette p) {
    return Divider(height: 1, thickness: 1, color: p.border);
  }

  Widget _buildListRow({
    required HomePalette p,
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: subtitle != null ? 13 : 14,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                        color: p.textMuted,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildContactTile({
    required HomePalette p,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: p.accent),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCenteredActionRow({
    required HomePalette p,
    required String label,
    required Color color,
    required FontWeight fontWeight,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: fontWeight,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
