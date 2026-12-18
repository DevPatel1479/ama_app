import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemUiOverlayStyle;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

enum _AccountFilter { all, personalLoan, creditCard }

/// Unified Client Banking Details screen supporting both
/// Espresso Refined (light) and Night Desk (dark) palettes via [AppPalette].
///
/// Layout:
/// 1. Sticky AppBar ("Banking Details")
/// 2. Executive Bento Summary Grid (Total Enrolled + Personal Loans / Credit Cards)
/// 3. Filter strip ("Accounts" + All / Personal Loan / Credit Card pills)
/// 4. Compact 2-row split account cards with clean Indian currency formatting
///    and Settled / Active status pills
class BankingDetailsScreen extends StatefulWidget {
  final bool isDark;

  const BankingDetailsScreen({super.key, required this.isDark});

  @override
  State<BankingDetailsScreen> createState() => _BankingDetailsScreenState();
}

class _BankingDetailsScreenState extends State<BankingDetailsScreen> {
  _AccountFilter _filter = _AccountFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<UserInfoProvider>();
      provider.fetchUserInfo(context, true, silent: provider.userInfo != null);
    });
  }

  Future<void> _handleRefresh() async {
    await context.read<UserInfoProvider>().fetchUserInfo(
      context,
      true,
      silent: true,
    );
  }

  bool _isCreditCard(BankModel bank) {
    return bank.loanType.toLowerCase().contains('credit');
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

  String _trimTrailingZeros(String value) {
    if (!value.contains('.')) return value;
    return value.replaceAll(RegExp(r'\.?0+$'), '');
  }

  /// Full Indian Rupee format with commas (e.g. "₹12,00,000").
  /// Safely avoids duplicate "₹₹" even if backend strings already contain "₹".
  String _formatFullRupees(double amount, {String? fallbackRaw}) {
    if (amount > 0) {
      return "₹${_indianCommas(amount.round())}";
    }
    final cleaned = (fallbackRaw ?? '')
        .trim()
        .replaceAll(RegExp(r'^₹+'), '')
        .trim();
    if (cleaned.isEmpty) return "—";
    return "₹$cleaned";
  }

  /// Compact Indian currency format (e.g. "₹8.4L", "₹1.25 Cr", "₹75,000").
  String _formatCompactRupees(double amount) {
    if (amount <= 0) return "₹0";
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
        backgroundColor: p.canvas,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.canvas,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          titleSpacing: 0,
          toolbarHeight: kToolbarHeight,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: p.headerBorder),
          ),
          title: Row(
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Image.asset(
                  AppAssets.backArrowIcon,
                  width: 22,
                  height: 22,
                  fit: BoxFit.contain,
                  color: p.textPrimary,
                ),
                onPressed: () => AppNavigation.goBack(context),
              ),
              Expanded(
                child: Text(
                  'Banking Details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: p.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
        body: Consumer<UserInfoProvider>(
          builder: (context, provider, _) {
            final userInfo = provider.userInfo;
            final banks = userInfo?.banks ?? const <BankModel>[];
            final isLoading = provider.isLoading && banks.isEmpty;

            if (isLoading) {
              return _buildLoadingShimmer(p, bottomInset);
            }

            if (banks.isEmpty) {
              return _buildEmptyState(
                p,
                bottomInset,
                errorMessage: provider.errorMessage,
              );
            }

            final personalLoanBanks = banks
                .where((b) => !_isCreditCard(b))
                .toList();
            final creditCardBanks = banks.where(_isCreditCard).toList();

            double personalLoanSum = 0;
            for (final b in personalLoanBanks) {
              personalLoanSum += _parseRupees(b.loanAmount);
            }
            if (personalLoanSum <= 0) {
              personalLoanSum = _parseRupees(userInfo?.personalLoanDues);
            }

            double creditCardSum = 0;
            for (final b in creditCardBanks) {
              creditCardSum += _parseRupees(b.loanAmount);
            }
            if (creditCardSum <= 0) {
              creditCardSum = _parseRupees(userInfo?.creditCardDues);
            }

            final double totalEnrolled = personalLoanSum + creditCardSum;
            final int settledCount = banks.where((b) => b.settled).length;

            final List<BankModel> filteredBanks = switch (_filter) {
              _AccountFilter.all => banks,
              _AccountFilter.personalLoan => personalLoanBanks,
              _AccountFilter.creditCard => creditCardBanks,
            };

            return RefreshIndicator(
              color: p.goldHighlight,
              backgroundColor: p.surface,
              onRefresh: _handleRefresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 28),
                children: [
                  _buildBentoSummary(
                    p,
                    totalEnrolled: totalEnrolled,
                    totalAccounts: banks.length,
                    settledCount: settledCount,
                    personalLoanTotal: personalLoanSum,
                    personalLoanCount: personalLoanBanks.length,
                    creditCardTotal: creditCardSum,
                    creditCardCount: creditCardBanks.length,
                  ),
                  const SizedBox(height: 18),
                  _buildAccountsFilterHeader(p),
                  const SizedBox(height: 12),
                  if (filteredBanks.isEmpty)
                    _buildEmptyFilterCard(p)
                  else
                    ...filteredBanks.map(
                      (bank) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildAccountRowCard(p, bank),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. EXECUTIVE BENTO SUMMARY GRID
  // ===========================================================================
  Widget _buildBentoSummary(
    AppPalette p, {
    required double totalEnrolled,
    required int totalAccounts,
    required int settledCount,
    required double personalLoanTotal,
    required int personalLoanCount,
    required double creditCardTotal,
    required int creditCardCount,
  }) {
    final Color heroBorder = widget.isDark
        ? const Color.fromRGBO(242, 206, 99, 0.34)
        : const Color.fromRGBO(242, 206, 99, 0.40);

    final String accountWord = totalAccounts == 1 ? "Account" : "Accounts";

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left Dark Espresso Hero Tile (flex: 7)
          Expanded(
            flex: 7,
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: p.heroBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: heroBorder, width: 1),
                boxShadow: widget.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color.fromRGBO(45, 35, 25, 0.14),
                          blurRadius: 14,
                          offset: Offset(0, 5),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "TOTAL ENROLLED",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: p.heroAccent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _formatFullRupees(totalEnrolled),
                      style: GoogleFonts.outfit(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: p.heroInk,
                        height: 1.15,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "$totalAccounts $accountWord · $settledCount Settled",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: p.heroMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Right Stacked Mini Tiles (flex: 5)
          Expanded(
            flex: 5,
            child: Column(
              children: [
                Expanded(
                  child: _bentoMiniTile(
                    p,
                    label: "PERSONAL LOANS",
                    amount: _formatCompactRupees(personalLoanTotal),
                    count: personalLoanCount,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _bentoMiniTile(
                    p,
                    label: "CREDIT CARDS",
                    amount: _formatCompactRupees(creditCardTotal),
                    count: creditCardCount,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bentoMiniTile(
    AppPalette p, {
    required String label,
    required String amount,
    required int count,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: p.card(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.55,
              color: p.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  amount,
                  style: GoogleFonts.outfit(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  " · $count",
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: p.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. ACCOUNTS HEADER + FILTER PILLS
  // ===========================================================================
  Widget _buildAccountsFilterHeader(AppPalette p) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Text(
            "Accounts",
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _filterChip(p, _AccountFilter.all, "All"),
              _filterChip(p, _AccountFilter.personalLoan, "Personal Loan"),
              _filterChip(p, _AccountFilter.creditCard, "Credit Card"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(AppPalette p, _AccountFilter value, String label) {
    final bool selected = _filter == value;
    return Material(
      color: selected ? p.primaryButtonBg : p.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? Colors.transparent : p.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          if (_filter == value) return;
          HapticFeedback.selectionClick();
          setState(() => _filter = value);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? p.primaryButtonInk : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. COMPACT 2-ROW SPLIT ACCOUNT CARD
  // ===========================================================================
  Widget _buildAccountRowCard(AppPalette p, BankModel bank) {
    final bool settled = bank.settled;
    final Color greenInk = widget.isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF0E7A3C);
    final Color greenBg = widget.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.14)
        : const Color.fromRGBO(16, 138, 68, 0.11);
    final Color greenBorder = widget.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.30)
        : const Color.fromRGBO(16, 138, 68, 0.28);

    final double parsedAmt = _parseRupees(bank.loanAmount);
    final String formattedAmount = _formatFullRupees(
      parsedAmt,
      fallbackRaw: bank.loanAmount,
    );

    final String bankName = bank.bankName.trim().isNotEmpty
        ? bank.bankName.trim()
        : "Bank Account";
    final String loanType = bank.loanType.trim().isNotEmpty
        ? bank.loanType.trim()
        : "Loan";
    final String accountNo = bank.accountNumber.trim();
    final String metaLine = accountNo.isNotEmpty
        ? "$loanType  ·  $accountNo"
        : loanType;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: p.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Status dot + Bank Name | Formatted Amount
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: settled ? greenInk : p.goldHighlight,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  bankName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formattedAmount,
                style: GoogleFonts.outfit(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 2: Loan Type · Account Number | Settled / Active pill
          Row(
            children: [
              Expanded(
                child: Text(
                  metaLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: p.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (settled)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: greenBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: greenBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded, size: 12.5, color: greenInk),
                      const SizedBox(width: 4),
                      Text(
                        "Settled",
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: greenInk,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.pillBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5.5,
                        height: 5.5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        "Active",
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFilterCard(AppPalette p) {
    final String label = _filter == _AccountFilter.creditCard
        ? "Credit Card"
        : "Personal Loan";
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: p.card(radius: 16),
      child: Column(
        children: [
          Icon(Icons.filter_list_off_rounded, size: 28, color: p.textMuted),
          const SizedBox(height: 8),
          Text(
            "No $label Accounts",
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Tap \"All\" above to view all enrolled accounts.",
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(fontSize: 12.5, color: p.textMuted),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. SHIMMER LOADING & EMPTY STATES
  // ===========================================================================
  Widget _buildLoadingShimmer(AppPalette p, double bottomInset) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 24),
        children: [
          Row(
            children: [
              Expanded(
                flex: 7,
                child: Container(
                  height: 126,
                  decoration: BoxDecoration(
                    color: p.shimmerBase,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: p.shimmerBase,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: p.shimmerBase,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 80,
                height: 16,
                decoration: BoxDecoration(
                  color: p.shimmerBase,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const Spacer(),
              Container(
                width: 170,
                height: 28,
                decoration: BoxDecoration(
                  color: p.shimmerBase,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...List.generate(
            4,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                height: 76,
                decoration: BoxDecoration(
                  color: p.shimmerBase,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    AppPalette p,
    double bottomInset, {
    String? errorMessage,
  }) {
    final hasError = errorMessage != null && errorMessage.trim().isNotEmpty;
    return RefreshIndicator(
      color: p.goldHighlight,
      backgroundColor: p.surface,
      onRefresh: _handleRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(24, 72, 24, bottomInset + 24),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: p.card(radius: 20),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: p.pillBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasError
                        ? Icons.wifi_off_rounded
                        : Icons.account_balance_outlined,
                    size: 28,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  hasError
                      ? "Could Not Load Bank Details"
                      : "No Bank Details Found",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasError
                      ? errorMessage
                      : "Your enrolled bank and loan accounts will appear here once added to your case file.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    height: 1.45,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _handleRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(hasError ? "Retry" : "Refresh"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.primaryButtonBg,
                    foregroundColor: p.primaryButtonInk,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
