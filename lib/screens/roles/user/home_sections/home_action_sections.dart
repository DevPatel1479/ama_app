import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:ama_legal_solutions/custom_widgets/free_consultation_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';

String? _role(BuildContext context) =>
    context.read<RealTimeRoleProvider>().role?.toLowerCase();

bool _isGuest(BuildContext context) {
  final r = _role(context);
  return r == null || r.isEmpty || r == "guest";
}

/// Opens the Free Consultation form popup (optionally with [service] pre-selected).
/// Guests get the sign-up prompt and are brought back here after signing in.
void openConsultation(BuildContext context, {String? service}) {
  final params = <String, String>{"isFilingDispute": "true"};
  if (service != null) params["service"] = service;

  if (_isGuest(context)) {
    final redirect = Uri(
      path: AppPathsForScreen.raiseQueryPath,
      queryParameters: params,
    ).toString();
    showDialog(
      context: context,
      builder: (dialogCtx) => LoginRequiredDialog(
        isDarkTheme: !HomeThemeScope.isLightOf(context),
        title: "Get your free consultation",
        message: service == null
            ? "Create a free account in under a minute so our legal expert can reach you."
            : "Talk to our $service experts. Create a free account in under a minute so we can reach you.",
        redirectPath: redirect,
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
  showFreeConsultationDialog(context, initialService: service);
}

/// Lets section widgets know which Home theme they're in without threading
/// an extra parameter everywhere.
class HomeThemeScope extends InheritedWidget {
  final bool isLight;
  const HomeThemeScope({
    super.key,
    required this.isLight,
    required super.child,
  });

  static bool isLightOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeThemeScope>()?.isLight ??
      false;

  @override
  bool updateShouldNotify(HomeThemeScope oldWidget) =>
      oldWidget.isLight != isLight;
}

// ---------------------------------------------------------------------------
// 1. Primary CTA (role-aware)
// ---------------------------------------------------------------------------
class HomePrimaryCta extends StatelessWidget {
  final HomePalette palette;
  final String? userName;
  const HomePrimaryCta({super.key, required this.palette, this.userName});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<RealTimeRoleProvider>().role?.toLowerCase();

    if (role == "client") {
      return _ClientTrackCaseCard(palette: palette);
    }
    if (role == "advocate" || role == "admin") {
      return _HeroCard(
        palette: palette,
        icon: Icons.assignment_ind_outlined,
        title: "Your Leads",
        subtitle:
            "Call new enquiries quickly — faster callbacks win more clients.",
        bullets: const ["New leads", "One-tap call"],
        buttonLabel: "Open leads",
        onPressed: () => role == "advocate"
            ? context.pushNamed(
                AppScreenNames.amaLeadsScreen,
                queryParameters: {"name": userName ?? ""},
              )
            : context.pushNamed(AppScreenNames.adminAmaLeadsScreen),
      );
    }
    if (role == "legal_expert") {
      return _HeroCard(
        palette: palette,
        icon: Icons.forum_outlined,
        title: "Questions waiting for you",
        subtitle:
            "Answer AMA questions and help people with their legal issues.",
        bullets: const ["Unanswered first", "Build trust"],
        buttonLabel: "Open AMA",
        onPressed: () =>
            AppNavigation.openTab(context, AppPathsForScreen.amaPath),
      );
    }

    // guest / user
    return _HeroCard(
      palette: palette,
      icon: Icons.balance,
      title: "Get Consultation",
      subtitle: "Share your issue — a verified lawyer will call you back.",
      bullets: const ["Free first call", "100% confidential"],
      buttonLabel: "Talk to an expert",
      onPressed: () => openConsultation(context),
    );
  }
}

class _ClientTrackCaseCard extends StatefulWidget {
  final HomePalette palette;

  const _ClientTrackCaseCard({required this.palette});

  @override
  State<_ClientTrackCaseCard> createState() => _ClientTrackCaseCardState();
}

class _ClientTrackCaseCardState extends State<_ClientTrackCaseCard>
    with WidgetsBindingObserver {
  bool _hasTriggeredInitialFetch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchRemarks(force: false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchRemarks(force: true);
    }
  }

  Future<void> _fetchRemarks({required bool force}) async {
    if (!mounted) return;
    final remarksProv = context.read<RemarksProvider>();
    if (!force &&
        (_hasTriggeredInitialFetch ||
            remarksProv.loading ||
            remarksProv.remarks.isNotEmpty)) {
      return;
    }
    _hasTriggeredInitialFetch = true;

    try {
      final phone = await LocalStorageHelper.getString("userPhone");
      if (!mounted || phone == null || phone.trim().isEmpty) return;
      await remarksProv.fetchRemarks("", phone.trim());
    } catch (e) {
      debugPrint('Home remarks fetch failed: $e');
    }
  }

  String? _formatDate(int ts) {
    if (ts <= 0) return null;
    final millis = ts > 1000000000000 ? ts : ts * 1000;
    final date = DateTime.fromMillisecondsSinceEpoch(millis);
    return DateFormat('EEE, d MMM yyyy').format(date);
  }

  void _openCaseStatusHistory() {
    context.pushNamed(AppScreenNames.liveCaseStatusScreen);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final remarksProv = context.watch<RemarksProvider>();
    final remarks = remarksProv.remarks;
    final isLoading = remarksProv.loading && remarks.isEmpty;
    final latestItem = remarks.isNotEmpty
        ? remarks.reduce((a, b) => a.createdAt >= b.createdAt ? a : b)
        : null;
    final latestText = latestItem?.remarks.trim() ?? "";
    final hasUpdate = latestText.isNotEmpty;
    final latestDate = latestItem != null
        ? _formatDate(latestItem.createdAt)
        : null;

    final statusPillText = isLoading
        ? "Syncing…"
        : hasUpdate
        ? "${remarks.length} ${remarks.length == 1 ? 'update' : 'updates'}"
        : "Pending";

    final insetBg = p.isDark
        ? const Color.fromRGBO(255, 255, 255, 0.05)
        : const Color.fromRGBO(255, 251, 241, 0.08);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _openCaseStatusHistory,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: p.heroBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.heroAccent.withValues(alpha: 0.35)),
            boxShadow: p.isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color.fromRGBO(45, 35, 25, 0.14),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: icon + title + live count / Pending pill
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: p.heroAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.timeline, color: p.heroAccent, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Track My Case",
                          style: GoogleFonts.outfit(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w600,
                            color: p.heroInk,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "Live case progress",
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: p.heroMuted,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.heroAccent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      statusPillText,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.heroAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Inset Latest Update / Pending / Loading box
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                  decoration: BoxDecoration(
                    color: insetBg,
                    border: Border(
                      left: BorderSide(color: p.heroAccent, width: 3),
                    ),
                  ),
                  child: isLoading
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _shimmerBar(96, 10, p.heroMuted),
                                _shimmerBar(72, 10, p.heroMuted),
                              ],
                            ),
                            const SizedBox(height: 9),
                            _shimmerBar(double.infinity, 12, p.heroMuted),
                            const SizedBox(height: 6),
                            _shimmerBar(190, 12, p.heroMuted),
                          ],
                        )
                      : hasUpdate
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  "LATEST UPDATE",
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.7,
                                    color: p.heroAccent,
                                  ),
                                ),
                                if (latestDate != null) ...[
                                  const Spacer(),
                                  Text(
                                    latestDate,
                                    style: GoogleFonts.outfit(
                                      fontSize: 11,
                                      color: p.heroMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              latestText,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 13.8,
                                height: 1.42,
                                color: p.heroInk,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  "CURRENT STATUS",
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.7,
                                    color: p.heroAccent,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  "Pending",
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    color: p.heroMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "No remarks posted yet. Your assigned advocate will post your first case update here shortly.",
                              style: GoogleFonts.outfit(
                                fontSize: 13.2,
                                height: 1.4,
                                color: p.heroMuted,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Primary CTA button -> Case Status History
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: _openCaseStatusHistory,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.heroBtnBg,
                    foregroundColor: p.heroBtnInk,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        hasUpdate
                            ? "View full case history"
                            : "Open Case Status History",
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shimmerBar(double width, double height, Color base) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: base.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final HomePalette palette;
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> bullets;
  final String buttonLabel;
  final VoidCallback onPressed;

  const _HeroCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.bullets,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.heroBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.heroAccent.withValues(alpha: 0.35)),
        boxShadow: p.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color.fromRGBO(45, 35, 25, 0.14),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: p.heroAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: p.heroAccent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 19.5,
                    fontWeight: FontWeight.w600,
                    color: p.heroInk,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.42,
              color: p.heroMuted,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: bullets
                .map(
                  (b) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 15,
                        color: p.heroAccent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        b,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: p.heroInk.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: p.heroBtnBg,
                foregroundColor: p.heroBtnInk,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    buttonLabel,
                    style: GoogleFonts.outfit(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Quick actions row
// ---------------------------------------------------------------------------
class HomeQuickActions extends StatelessWidget {
  final HomePalette palette;
  const HomeQuickActions({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<RealTimeRoleProvider>().role?.toLowerCase();
    final isStaff =
        role == "advocate" || role == "admin" || role == "legal_expert";

    final List<_QuickAction> actions;
    if (isStaff) {
      actions = [
        _QuickAction(
          icon: Icons.work_outline,
          label: "Casedesk",
          caption: "Your queries",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.caseDeskPath),
        ),
        _QuickAction(
          icon: Icons.forum_outlined,
          label: "AMA",
          caption: "Answer questions",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.amaPath),
        ),
        _QuickAction(
          icon: Icons.notifications_none,
          label: "Alerts",
          caption: "Notifications",
          onTap: () => context.pushNamed(AppScreenNames.notificationScreen),
        ),
      ];
    } else if (role == "client") {
      return _ClientAskLawyerCard(palette: palette);
    } else {
      actions = [
        _QuickAction(
          icon: Icons.question_answer_outlined,
          label: "Ask questions from verified advocate for free",
          caption: "Answer in 45 min",
          onTap: () =>
              AppNavigation.openTab(context, AppPathsForScreen.amaPath),
        ),
      ];
    }

    if (actions.length == 1) {
      return _singleTile(actions.first);
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: _tile(actions[i])),
          ],
        ],
      ),
    );
  }

  Widget _singleTile(_QuickAction a) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: a.onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: palette.card(),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.pillBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(a.icon, color: palette.accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      a.label,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    if (a.caption != null && a.caption!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        a.caption!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.caption.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: palette.textMuted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(_QuickAction a) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: a.onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: palette.card(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(a.icon, color: palette.accent, size: 24),
              const SizedBox(height: 8),
              Text(
                a.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                  height: 1.2,
                ),
              ),
              if (a.caption != null && a.caption!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  a.caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: palette.caption.copyWith(fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final String? caption;
  final VoidCallback onTap;
  _QuickAction({
    required this.icon,
    required this.label,
    this.caption,
    required this.onTap,
  });
}

/// Client Home quick-action card showing "Ask your lawyer" along with the
/// client's assigned primary advocate (`allocAdv`) fetched via [UserInfoProvider].
class _ClientAskLawyerCard extends StatefulWidget {
  final HomePalette palette;

  const _ClientAskLawyerCard({required this.palette});

  @override
  State<_ClientAskLawyerCard> createState() => _ClientAskLawyerCardState();
}

class _ClientAskLawyerCardState extends State<_ClientAskLawyerCard>
    with WidgetsBindingObserver {
  bool _hasTriggeredInitialFetch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchClientInfo(force: false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchClientInfo(force: true);
    }
  }

  Future<void> _fetchClientInfo({required bool force}) async {
    if (!mounted) return;
    final userInfoProv = context.read<UserInfoProvider>();
    if (!force &&
        (_hasTriggeredInitialFetch ||
            userInfoProv.isLoading ||
            userInfoProv.userInfo != null)) {
      return;
    }
    _hasTriggeredInitialFetch = true;
    try {
      await userInfoProv.fetchUserInfo(context, true, silent: true);
    } catch (e) {
      debugPrint('Home client info fetch failed: $e');
    }
  }

  String? _normalizeAdvocateName(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower == 'null' ||
        lower == 'none' ||
        lower == 'n/a' ||
        trimmed == '-') {
      return null;
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final userInfoProv = context.watch<UserInfoProvider>();
    final userInfo = userInfoProv.userInfo;
    final isLoading = userInfoProv.isLoading && userInfo == null;
    final primaryAdvocate = _normalizeAdvocateName(userInfo?.allocAdv);
    final showAdvocateFooter = isLoading || userInfo != null;

    final footerBg = p.isDark
        ? const Color.fromRGBO(242, 206, 99, 0.06)
        : const Color.fromRGBO(243, 235, 221, 0.55);

    return Container(
      width: double.infinity,
      decoration: p.card(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.pushNamed(
            AppScreenNames.askLawyerScreen,
            queryParameters: const {'openPopup': 'true'},
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.pillBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.support_agent,
                        color: p.accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Ask your lawyer",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: p.textMuted,
                      size: 22,
                    ),
                  ],
                ),
              ),
              if (showAdvocateFooter) ...[
                Divider(height: 1, thickness: 1, color: p.border),
                Container(
                  width: double.infinity,
                  color: footerBg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.gavel_rounded,
                        size: 15,
                        color: p.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Primary Advocate",
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: p.textMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: isLoading
                            ? Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  width: 112,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: p.textMuted.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              )
                            : Text(
                                primaryAdvocate ?? "Not assigned yet",
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 13.5,
                                  fontWeight: primaryAdvocate != null
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: primaryAdvocate != null
                                      ? p.textPrimary
                                      : p.textMuted,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Closing CTA (WhatsApp)
// ---------------------------------------------------------------------------
class HomeClosingCta extends StatelessWidget {
  final HomePalette palette;
  const HomeClosingCta({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: p.card(radius: 20, color: p.closingBg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Still unsure where to start?",
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            "Message our legal team on WhatsApp — the first conversation is free.",
            style: p.body,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () => FirmContact.whatsapp(context),
              icon: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: Color(0xFF25D366),
              ),
              label: Text(
                "Chat on WhatsApp",
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: p.closingBtnBg,
                foregroundColor: p.closingBtnInk,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
