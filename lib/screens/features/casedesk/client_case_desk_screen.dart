import 'dart:math' as math;

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/provider/client/check_service_type_provider.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_case_overview_screen.dart'
    show BlinkingDot, openBlog;
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_blogs_section.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

/// Unified Client Case Desk screen supporting both Espresso Refined (light)
/// and Night Desk (dark) palettes via [AppPalette].
///
/// Layout order:
/// 1. Latest Case Updates + "Open Case Status History" CTA
/// 2. Debt & Settlement Tracker (circular progress ring + dues + inspect banks)
///    — gracefully adapts to a Case Overview card for non-loan clients
/// 3. Utility Action List (Ask Your Lawyer + Payment & Fee Details)
/// 4. Signature Editorial "Client Legal Guides" Spotlight Card
class ClientCaseDeskScreen extends StatefulWidget {
  final bool isDark;

  const ClientCaseDeskScreen({super.key, required this.isDark});

  @override
  State<ClientCaseDeskScreen> createState() => _ClientCaseDeskScreenState();
}

class _ClientCaseDeskScreenState extends State<ClientCaseDeskScreen> {
  String _userName = "";
  String? _role;
  String? _phone;
  String? _lastRole;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final role = context.watch<RealTimeRoleProvider>().role ?? "";
    _lastRole ??= role;

    if (_lastRole != role) {
      _lastRole = role;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final lower = role.toLowerCase();
        if (lower == "admin" || lower == "advocate") {
          context.pushReplacement(AppPathsForScreen.caseDeskPath);
        }
      });
    }
  }

  Future<void> _loadInitialData({bool forceBlogRefresh = false}) async {
    try {
      final name = await LocalStorageHelper.getString("userName");
      final role = await LocalStorageHelper.getString("userRole");
      final phone = await LocalStorageHelper.getString("userPhone");

      if (!mounted) return;
      setState(() {
        _userName = (name ?? "").trim().isNotEmpty ? name!.trim() : "Client";
        _role = role;
        _phone = phone;
        _lastRole ??= role;
      });

      // Warm curated legal guides in background (strictly read-only public blog).
      HomeBlogsRepository.load(forceRefresh: forceBlogRefresh);

      final cleanPhone = (phone ?? "").trim();
      if (cleanPhone.isEmpty) return;

      final remarksProv = context.read<RemarksProvider>();
      final serviceTypeProv = context.read<CheckServiceTypeProvider>();
      final userInfoProv = context.read<UserInfoProvider>();
      final queryProv = context.read<QueryProvider>();

      await Future.wait([
        remarksProv.fetchRemarks("", cleanPhone),
        serviceTypeProv.checkServiceType(context, cleanPhone, silent: true),
      ]);

      if (!mounted) return;

      // Fetch CRM client info (banks, dues, monthlyFees, tenure, assigned advocate)
      // silently for all enrolled clients so non-loan overview & billing stay populated.
      final List<Future<void>> secondaryFetches = [
        userInfoProv.fetchUserInfo(context, true, silent: true),
      ];
      final effectiveRole = (role != null && role.trim().isNotEmpty)
          ? role.trim()
          : "client";
      // Fetch resolved first, then pending last so QueryProvider's active view
      // stays aligned with AskYourLawyerScreen's default "Pending" tab.
      secondaryFetches.add(() async {
        await queryProv.fetchQueries(
          context: context,
          role: effectiveRole,
          phone: cleanPhone,
          status: 'resolved',
          limit: 10,
          silent: true,
        );
        if (!mounted) return;
        await queryProv.fetchQueries(
          context: context,
          role: effectiveRole,
          phone: cleanPhone,
          status: 'pending',
          limit: 10,
          silent: true,
        );
      }());

      await Future.wait(secondaryFetches);
    } catch (e) {
      debugPrint('ClientCaseDeskScreen._loadInitialData error: $e');
    }
  }

  Future<void> _handleRefresh() async {
    await _loadInitialData(forceBlogRefresh: true);
  }

  void _openCaseStatusHistory() {
    // Navigate immediately so the button never appears frozen; refresh remarks in background.
    final phone = _phone;
    if (phone != null && phone.isNotEmpty) {
      context.read<RemarksProvider>().fetchRemarks("", phone);
    }
    context.pushNamed(AppScreenNames.liveCaseStatusScreen);
  }

  void _openPortfolio() {
    context.pushNamed(
      AppScreenNames.portfolio,
      queryParameters: {'userRole': _role ?? 'client'},
    );
  }

  String _clientInitial() {
    final trimmed = _userName.trim();
    if (trimmed.isEmpty) return 'C';
    return trimmed[0].toUpperCase();
  }

  String _formatServiceType(String? raw) {
    if (raw == null || raw.trim().isEmpty) return "Client Portal";
    return raw
        .trim()
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  String? _formatRelativeTimestamp(int rawTs) {
    if (rawTs <= 0) return null;
    final millis = rawTs > 1000000000000 ? rawTs : rawTs * 1000;
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(millis);
    final diff = DateTime.now().difference(updatedAt);
    if (diff.isNegative || diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
    if (diff.inHours < 24) {
      return "${diff.inHours} ${diff.inHours == 1 ? 'hr' : 'hrs'} ago";
    }
    return "${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago";
  }

  double _parseRupees(String? raw) {
    if (raw == null) return 0;
    var s = raw.trim().toLowerCase();
    if (s.isEmpty) return 0;
    s = s.replaceAll('₹', '').replaceAll('rs.', '').replaceAll('rs', '');
    s = s.replaceAll(',', '').trim();

    final match = RegExp(
      r'([\d]+(?:\.[\d]+)?)\s*(crores?|cr\b|lakhs?|lacs?|l\b|k\b)?',
    ).firstMatch(s);
    if (match == null) return 0;
    final numVal = double.tryParse(match.group(1) ?? '') ?? 0;
    final unit = match.group(2) ?? '';
    double multiplier = 1;
    if (unit.startsWith('cr')) {
      multiplier = 10000000;
    } else if (unit.startsWith('l')) {
      multiplier = 100000;
    } else if (unit == 'k') {
      multiplier = 1000;
    }
    return numVal * multiplier;
  }

  String _formatIndianCurrency(double amount) {
    if (amount <= 0) return "—";
    if (amount >= 10000000) {
      final cr = amount / 10000000;
      final str = cr.toStringAsFixed(cr >= 10 ? 1 : 2);
      return "₹${_trimTrailingZeros(str)} Cr";
    }
    if (amount >= 100000) {
      final lakhs = amount / 100000;
      final str = lakhs.toStringAsFixed(1);
      return "₹${_trimTrailingZeros(str)}L";
    }
    return "₹${_indianCommas(amount.round())}";
  }

  String _trimTrailingZeros(String value) {
    if (!value.contains('.')) return value;
    return value.replaceAll(RegExp(r'\.?0+$'), '');
  }

  String _indianCommas(int number) {
    final s = number.toString();
    if (s.length <= 3) return s;
    final lastThree = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return "${parts.join(',')},$lastThree";
  }

  String _formatMonthlyFeeSubtitle(UserCompleteInfoModel? info) {
    if (info == null) return "UPI QR & bank transfer details";
    final feeNum = _parseRupees(info.monthlyFees);
    final rawFee = info.monthlyFees.trim();
    final tenure = info.tenure.trim();

    if (feeNum > 0) {
      final feeStr = "₹${_indianCommas(feeNum.round())}/mo";
      if (tenure.isNotEmpty) {
        final hasUnit = RegExp(r'[a-zA-Z]').hasMatch(tenure);
        return "Plan: $feeStr · ${hasUnit ? tenure : '$tenure mo'}";
      }
      return "Plan: $feeStr · UPI & bank";
    }
    if (rawFee.isNotEmpty) {
      final prefixed = rawFee.startsWith('₹') ? rawFee : '₹$rawFee';
      return tenure.isNotEmpty
          ? "Plan: $prefixed · $tenure"
          : "Plan: $prefixed";
    }
    return "UPI QR & bank transfer details";
  }

  HomeBlogPost _selectGuideForClient(
    List<HomeBlogPost> posts,
    bool isLoanSettlement,
    String serviceType,
  ) {
    if (posts.isEmpty) return HomeBlogsRepository.fallbackPosts.first;
    final lowerService = serviceType.toLowerCase();

    if (isLoanSettlement || lowerService.contains('loan')) {
      for (final post in posts) {
        final cat = post.category.toLowerCase();
        if (cat.contains('loan') ||
            cat.contains('banking') ||
            cat.contains('arbitration')) {
          return post;
        }
      }
    }

    if (lowerService.isNotEmpty) {
      for (final post in posts) {
        if (post.category.toLowerCase().contains(lowerService) ||
            post.title.toLowerCase().contains(lowerService)) {
          return post;
        }
      }
    }

    return posts.first;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette(widget.isDark);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: widget.isDark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: widget.isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: p.canvas,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.canvas,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: 0,
          toolbarHeight: 62,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: p.headerBorder),
          ),
          title: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: Image.asset(
                    AppAssets.backArrowIcon,
                    width: 22,
                    height: 22,
                    fit: BoxFit.contain,
                    color: p.textPrimary,
                  ),
                  onPressed: () => AppNavigation.goBack(context),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Consumer<CheckServiceTypeProvider>(
                    builder: (context, serviceProv, _) {
                      final subtitle = _formatServiceType(
                        serviceProv.response?.serviceType,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "Case Desk",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: p.textPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: p.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              height: 1.15,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _openPortfolio,
                      customBorder: const CircleBorder(),
                      child: Tooltip(
                        message: "Client Portfolio",
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.pillBg,
                            border: Border.all(
                              color: p.goldHighlight.withValues(alpha: 0.35),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _clientInitial(),
                            style: GoogleFonts.outfit(
                              color: p.accent,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              color: p.goldHighlight,
              backgroundColor: p.surface,
              onRefresh: _handleRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(16, 16, 16, 112 + bottomInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. LATEST CASE UPDATES + OPEN CASE STATUS HISTORY BUTTON
                    _buildLatestCaseUpdatesCard(p),

                    const SizedBox(height: 14),

                    // 2. DEBT & SETTLEMENT TRACKER (or Case Overview fallback)
                    _buildSettlementTrackerSection(p),

                    const SizedBox(height: 14),

                    // 3. UTILITY ACTION LIST (Ask Your Lawyer + Payment & Fee Details)
                    //    Note: No Case Documents row per client requirements.
                    _buildActionRowsCard(p),

                    const SizedBox(height: 16),

                    // 4. DISTINCTIVE "THODA HATKE" CLIENT LEGAL GUIDES SPOTLIGHT
                    _buildClientLegalGuidesSpotlight(p),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: CustomBottomNav(isLight: !widget.isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. LATEST CASE UPDATES CARD (FIRST) + "OPEN CASE STATUS HISTORY" CTA
  // ===========================================================================
  Widget _buildLatestCaseUpdatesCard(AppPalette p) {
    return Consumer<RemarksProvider>(
      builder: (context, remarksProv, _) {
        final bool loading = remarksProv.loading && remarksProv.remarks.isEmpty;
        final bool hasRemarks = remarksProv.remarks.isNotEmpty;
        final String? relTime = hasRemarks
            ? _formatRelativeTimestamp(remarksProv.remarks.first.createdAt)
            : null;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: p.card(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top header row: blinking dot + title + timestamp pill
              Row(
                children: [
                  if (hasRemarks)
                    const BlinkingDot(size: 9)
                  else
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: p.textMuted.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Latest Case Updates",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  if (loading)
                    _shimmerBox(p, width: 64, height: 22, radius: 10)
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasRemarks ? p.pillBg : p.surfaceAlt,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        relTime ?? (hasRemarks ? "Active" : "Pending"),
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: hasRemarks ? p.accent : p.textMuted,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              // Remark body (multi-line safe — zero horizontal overflow)
              if (loading) ...[
                _shimmerBox(p, width: double.infinity, height: 16, radius: 6),
                const SizedBox(height: 8),
                _shimmerBox(p, width: 210, height: 16, radius: 6),
              ] else if (remarksProv.errorMessage != null && !hasRemarks) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Unable to fetch latest case update right now.",
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          color: p.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _handleRefresh,
                      style: TextButton.styleFrom(
                        foregroundColor: p.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(44, 36),
                      ),
                      child: Text(
                        "Retry",
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (!hasRemarks) ...[
                Text(
                  "Your case desk is active. As soon as your legal team logs an update, it will appear right here.",
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    color: p.textSecondary,
                    height: 1.45,
                  ),
                ),
              ] else ...[
                Text(
                  remarksProv.remarks.first.remarks,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w400,
                    color: p.textPrimary,
                    height: 1.45,
                  ),
                ),
                if (remarksProv.remarks.length > 1) ...[
                  const SizedBox(height: 8),
                  Text(
                    "${remarksProv.remarks.length} logged updates in your timeline",
                    style: GoogleFonts.outfit(fontSize: 12, color: p.textMuted),
                  ),
                ],
              ],

              const SizedBox(height: 16),

              // Primary CTA button directly below Latest Case Updates
              SizedBox(
                width: double.infinity,
                child: Material(
                  color: p.primaryButtonBg,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _openCaseStatusHistory,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              "Open Case Status History",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: p.primaryButtonInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: p.primaryButtonInk,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 2. DEBT & SETTLEMENT TRACKER (Loan Settlement) / CASE OVERVIEW (Non-Loan)
  // ===========================================================================
  Widget _buildSettlementTrackerSection(AppPalette p) {
    return Consumer3<
      CheckServiceTypeProvider,
      UserInfoProvider,
      RemarksProvider
    >(
      builder: (context, serviceProv, userInfoProv, remarksProv, _) {
        if (serviceProv.isLoading && serviceProv.response == null) {
          return _buildTrackerShimmer(p);
        }

        if (!serviceProv.isLoanSettlement) {
          return _buildNonLoanOverviewCard(
            p,
            serviceType: _formatServiceType(serviceProv.response?.serviceType),
            userInfo: userInfoProv.userInfo,
            updatesCount: remarksProv.remarks.length,
          );
        }

        final userInfo = userInfoProv.userInfo;
        if (userInfoProv.isLoading && userInfo == null) {
          return _buildTrackerShimmer(p);
        }

        final banks = userInfo?.banks ?? const <BankModel>[];
        final totalBanks = banks.length;
        final settledCount = banks.where((b) => b.settled).length;
        final double progress = totalBanks > 0
            ? (settledCount / totalBanks).clamp(0.0, 1.0)
            : 0.0;
        final int percent = (progress * 100).round();

        // Compute Personal Loan & Credit Card dues from explicit CRM fields,
        // falling back cleanly to summing banks[] amounts if fields are blank.
        double personalLoanTotal = _parseRupees(userInfo?.personalLoanDues);
        double creditCardTotal = _parseRupees(userInfo?.creditCardDues);

        if (personalLoanTotal <= 0 &&
            creditCardTotal <= 0 &&
            banks.isNotEmpty) {
          for (final b in banks) {
            final amt = _parseRupees(b.loanAmount);
            if (b.loanType.toLowerCase().contains('credit')) {
              creditCardTotal += amt;
            } else {
              personalLoanTotal += amt;
            }
          }
        }

        double totalEnrolled = personalLoanTotal + creditCardTotal;
        if (totalEnrolled <= 0 && banks.isNotEmpty) {
          for (final b in banks) {
            totalEnrolled += _parseRupees(b.loanAmount);
          }
        }

        final String headlineText = totalBanks > 0
            ? "$settledCount of $totalBanks Settled"
            : "Bank Accounts Tracker";

        final String inspectLabel = totalBanks > 0
            ? "Inspect All $totalBanks Bank Accounts"
            : "Inspect Bank Accounts";

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: p.card(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Ring + Progress Summary
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 70,
                    height: 70,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: progress),
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return CustomPaint(
                          painter: _SettlementRingPainter(
                            progress: value,
                            trackColor: p.surfaceAlt,
                            fillColor: p.goldHighlight,
                          ),
                          child: Center(
                            child: Text(
                              "$percent%",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Settlement Progress",
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: p.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          headlineText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          totalEnrolled > 0
                              ? "Total Enrolled: ${_formatIndianCurrency(totalEnrolled)}"
                              : "Your enrolled loan accounts in one place",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              Divider(height: 1, color: p.border),
              const SizedBox(height: 14),

              // Personal Loans & Credit Cards breakdown pills
              Row(
                children: [
                  Expanded(
                    child: _duesMetricTile(
                      p,
                      label: "Personal Loans",
                      value: _formatIndianCurrency(personalLoanTotal),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _duesMetricTile(
                      p,
                      label: "Credit Cards",
                      value: _formatIndianCurrency(creditCardTotal),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Inspect All Bank Accounts button
              SizedBox(
                width: double.infinity,
                child: Material(
                  color: p.primaryButtonBg,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () =>
                        context.pushNamed(AppScreenNames.bankDetailsScreen),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              inspectLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: p.primaryButtonInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: p.primaryButtonInk,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _duesMetricTile(
    AppPalette p, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: p.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNonLoanOverviewCard(
    AppPalette p, {
    required String serviceType,
    required UserCompleteInfoModel? userInfo,
    required int updatesCount,
  }) {
    final statusText = (userInfo?.status.trim().isNotEmpty ?? false)
        ? userInfo!.status.trim()
        : (updatesCount > 0 ? "Active" : "In Progress");
    final advocate = (userInfo?.allocAdv?.trim().isNotEmpty ?? false)
        ? userInfo!.allocAdv!.trim()
        : null;

    final Color badgeBg = widget.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.14)
        : const Color.fromRGBO(16, 138, 68, 0.12);
    final Color badgeInk = widget.isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF0E7A3C);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: p.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                "CASE OVERVIEW",
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: p.accent,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: badgeInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            serviceType,
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            advocate != null
                ? "Assigned Advocate: $advocate · $updatesCount logged updates"
                : "$updatesCount logged case updates · Managed by AMA Legal team",
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: p.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerShimmer(AppPalette p) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: p.card(radius: 18),
      child: Column(
        children: [
          Row(
            children: [
              _shimmerBox(p, width: 70, height: 70, radius: 35),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmerBox(p, width: 110, height: 12, radius: 6),
                    const SizedBox(height: 8),
                    _shimmerBox(p, width: 150, height: 18, radius: 6),
                    const SizedBox(height: 6),
                    _shimmerBox(p, width: 125, height: 13, radius: 6),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _shimmerBox(
                  p,
                  width: double.infinity,
                  height: 58,
                  radius: 14,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _shimmerBox(
                  p,
                  width: double.infinity,
                  height: 58,
                  radius: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _shimmerBox(p, width: double.infinity, height: 46, radius: 14),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. UTILITY ACTION ROWS (My Details + Ask Your Lawyer + Payment Details)
  // ===========================================================================
  Widget _buildActionRowsCard(AppPalette p) {
    return Consumer2<QueryProvider, UserInfoProvider>(
      builder: (context, queryProv, userInfoProv, _) {
        final banks = userInfoProv.userInfo?.banks ?? const <BankModel>[];
        final settledCount = banks.where((b) => b.settled).length;
        final String myDetailsSubtitle = banks.isNotEmpty
            ? "${banks.length} bank ${banks.length == 1 ? 'account' : 'accounts'} · $settledCount settled"
            : "View all your bank details";
        final String myDetailsPill = banks.isNotEmpty
            ? "${banks.length} ${banks.length == 1 ? 'Bank' : 'Banks'}"
            : "Banks";

        final pendingCount = queryProv.pendingQueries.length;
        final resolvedCount = queryProv.resolvedQueries.length;
        final String lawyerSubtitle = (pendingCount > 0 || resolvedCount > 0)
            ? "$pendingCount open · $resolvedCount resolved"
            : "Resolve queries in 45 mins";
        final String lawyerPill = pendingCount > 0
            ? "$pendingCount Open"
            : "45m SLA";

        final String billingSubtitle = _formatMonthlyFeeSubtitle(
          userInfoProv.userInfo,
        );

        return Container(
          width: double.infinity,
          decoration: p.card(radius: 18),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: [
                _actionRow(
                  p,
                  icon: Icons.account_balance_outlined,
                  title: "My Details",
                  subtitle: myDetailsSubtitle,
                  pillText: myDetailsPill,
                  onTap: () =>
                      context.pushNamed(AppScreenNames.bankDetailsScreen),
                ),
                Divider(height: 1, indent: 70, color: p.border),
                _actionRow(
                  p,
                  icon: Icons.chat_bubble_outline_rounded,
                  title: "Ask Your Lawyer",
                  subtitle: lawyerSubtitle,
                  pillText: lawyerPill,
                  onTap: () => context.pushNamed(
                    AppScreenNames.askLawyerScreen,
                    queryParameters: const {'openPopup': 'true'},
                  ),
                ),
                Divider(height: 1, indent: 70, color: p.border),
                _actionRow(
                  p,
                  icon: Icons.account_balance_wallet_outlined,
                  title: "Payment Details",
                  subtitle: billingSubtitle,
                  pillText: "Pay",
                  onTap: () =>
                      context.pushNamed(AppScreenNames.paymentViewScreen),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _actionRow(
    AppPalette p, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String pillText,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(13),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  pillText,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. "THODA HATKE" CLIENT LEGAL GUIDES EDITORIAL SPOTLIGHT CARD
  // ===========================================================================
  Widget _buildClientLegalGuidesSpotlight(AppPalette p) {
    return Consumer<CheckServiceTypeProvider>(
      builder: (context, serviceProv, _) {
        final isLoan = serviceProv.isLoanSettlement;
        final serviceType = serviceProv.response?.serviceType ?? "";

        return ValueListenableBuilder<List<HomeBlogPost>>(
          valueListenable: HomeBlogsRepository.notifier,
          builder: (context, posts, _) {
            final featured = _selectGuideForClient(posts, isLoan, serviceType);

            final List<Color> gradientColors = widget.isDark
                ? const [Color(0xFF1D222B), Color(0xFF2B2318)]
                : const [Color(0xFF2D2319), Color(0xFF42311E)];
            const Color borderColor = Color(0x66F2CE63);
            const Color goldTone = Color(0xFFF2CE63);

            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradientColors,
                ),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: widget.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color.fromRGBO(45, 35, 25, 0.18),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19),
                child: Stack(
                  children: [
                    // Subtle warm corner glow
                    Positioned(
                      top: -36,
                      right: -28,
                      child: Container(
                        width: 135,
                        height: 135,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              goldTone.withValues(alpha: 0.24),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Decorative editorial watermark emblem
                    Positioned(
                      right: -14,
                      bottom: -16,
                      child: Transform.rotate(
                        angle: -0.18,
                        child: Icon(
                          Icons.balance_rounded,
                          size: 112,
                          color: const Color(
                            0xFFFFFBF1,
                          ).withValues(alpha: 0.06),
                        ),
                      ),
                    ),

                    // Foreground content
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => openBlog(matchedText: featured.url),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Eyebrow + Category Pill
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: goldTone.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: goldTone.withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.auto_stories_rounded,
                                          size: 13,
                                          color: goldTone,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          "CLIENT LEGAL GUIDES",
                                          style: GoogleFonts.outfit(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.85,
                                            color: goldTone,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.10,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          featured.category,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.outfit(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(
                                              0xFFFFFBF1,
                                            ).withValues(alpha: 0.88),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 14),

                              // Featured Guide Headline
                              Text(
                                featured.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFFFBF1),
                                  height: 1.28,
                                ),
                              ),

                              const SizedBox(height: 6),

                              Text(
                                "Curated legal playbooks on your RBI rights, notices, and next steps — written in plain English.",
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  color: const Color(
                                    0xFFFFFBF1,
                                  ).withValues(alpha: 0.75),
                                  height: 1.4,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Bottom Action Row: Gold Featured CTA + All Guides link
                              Row(
                                children: [
                                  Material(
                                    color: p.heroBtnBg,
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () =>
                                          openBlog(matchedText: featured.url),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              "Read Guide",
                                              style: GoogleFonts.outfit(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: p.heroBtnInk,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 15,
                                              color: p.heroBtnInk,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () => openBlog(),
                                    style: TextButton.styleFrom(
                                      foregroundColor: goldTone,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      minimumSize: const Size(44, 38),
                                    ),
                                    child: Text(
                                      "All Guides ›",
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _shimmerBox(
    AppPalette p, {
    required double width,
    required double height,
    required double radius,
  }) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: p.shimmerBase,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class _SettlementRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color fillColor;

  _SettlementRingPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.0;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final rect = Rect.fromCircle(center: center, radius: radius);
      final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SettlementRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.fillColor != fillColor;
  }
}
