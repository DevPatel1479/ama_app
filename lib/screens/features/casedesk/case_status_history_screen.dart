import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/remark_response_model.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemUiOverlayStyle;
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

class _TimelineEntry {
  final RemarkItem item;
  final DateTime? date;
  final int stepNumber;
  final String keyId;

  const _TimelineEntry({
    required this.item,
    required this.date,
    required this.stepNumber,
    required this.keyId,
  });

  String get monthGroupLabel {
    if (date == null) return "EARLIER UPDATES";
    return DateFormat('MMMM yyyy').format(date!).toUpperCase();
  }
}

/// Unified Client Case Status History screen supporting both
/// Espresso Refined (light) and Night Desk (dark) palettes via [AppPalette].
///
/// Layout:
/// 1. Sticky AppBar with title and Newest / Oldest sort toggle
/// 2. Signature Espresso Hero Card showcasing the current active status & stats
/// 3. Month-grouped vertical gold timeline of previous milestones (tap to expand)
class CaseStatusHistoryScreen extends StatefulWidget {
  final bool isDark;

  const CaseStatusHistoryScreen({super.key, required this.isDark});

  @override
  State<CaseStatusHistoryScreen> createState() =>
      _CaseStatusHistoryScreenState();
}

class _CaseStatusHistoryScreenState extends State<CaseStatusHistoryScreen> {
  bool _oldestFirst = false;
  String? _expandedKey;
  List<RemarkItem>? _lastRawRemarks;
  List<_TimelineEntry> _cachedNormalized = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final remarksProv = context.read<RemarksProvider>();
      if (remarksProv.remarks.isEmpty && !remarksProv.loading) {
        _refreshRemarks();
      }
    });
  }

  Future<void> _refreshRemarks() async {
    final phone = await LocalStorageHelper.getString("userPhone");
    if (!mounted || phone == null || phone.trim().isEmpty) return;
    await context.read<RemarksProvider>().fetchRemarks("", phone.trim());
  }

  DateTime? _parseTimestamp(int ts) {
    if (ts <= 0) return null;
    try {
      final millis = ts > 1000000000000 ? ts : ts * 1000;
      if (millis > 8640000000000000 || millis < -8640000000000000) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis);
    } catch (_) {
      return null;
    }
  }

  List<_TimelineEntry> _getNormalizedEntries(List<RemarkItem> raw) {
    if (identical(raw, _lastRawRemarks)) {
      return _cachedNormalized;
    }
    _lastRawRemarks = raw;
    _cachedNormalized = _buildNormalizedEntries(raw);
    return _cachedNormalized;
  }

  List<_TimelineEntry> _buildNormalizedEntries(List<RemarkItem> raw) {
    if (raw.isEmpty) return const [];

    // Preserve backend order when timestamps tie; otherwise newest first.
    final indexed = raw.asMap().entries.toList()
      ..sort((a, b) {
        final da = _parseTimestamp(a.value.createdAt);
        final db = _parseTimestamp(b.value.createdAt);
        if (da != null && db != null && da != db) {
          return db.compareTo(da);
        }
        return a.key.compareTo(b.key);
      });

    final total = indexed.length;
    return List<_TimelineEntry>.generate(total, (i) {
      final item = indexed[i].value;
      final date = _parseTimestamp(item.createdAt);
      final stepNumber = total - i;
      return _TimelineEntry(
        item: item,
        date: date,
        stepNumber: stepNumber,
        keyId: "${stepNumber}_${item.createdAt}_${item.remarks.hashCode}",
      );
    });
  }

  String _formatDateLine(DateTime? date) {
    if (date == null) return "Date unavailable";
    return DateFormat('EEE, d MMM yyyy').format(date);
  }

  String? _formatTime(DateTime? date) {
    if (date == null) return null;
    return DateFormat('h:mm a').format(date);
  }

  int _calendarDayDiff(DateTime from, DateTime to) {
    final a = DateTime(from.year, from.month, from.day);
    final b = DateTime(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  String _formatRelativePill(DateTime? date) {
    if (date == null) return "Logged";
    final now = DateTime.now();
    final dayDiff = _calendarDayDiff(date, now);
    if (dayDiff <= 0) return "Today";
    if (dayDiff == 1) return "Yesterday";
    if (dayDiff < 7) return "${dayDiff}d ago";
    final weeks = dayDiff ~/ 7;
    if (weeks < 5) {
      return weeks == 1 ? "1 wk ago" : "$weeks wks ago";
    }
    final months = (dayDiff / 30).floor();
    if (months < 12) {
      return months <= 1 ? "1 mo ago" : "$months mos ago";
    }
    final years = (dayDiff / 365).floor();
    return years <= 1 ? "1 yr ago" : "$years yrs ago";
  }

  String _formatHeroUpdatedLabel(DateTime? date) {
    if (date == null) return "Active";
    return "Updated ${_formatRelativePill(date)}";
  }

  String _computeTrackedSpan(List<_TimelineEntry> entries) {
    final validDates = entries
        .map((e) => e.date)
        .whereType<DateTime>()
        .toList();
    if (validDates.isEmpty) return "—";

    final latest = validDates.first;
    final oldest = validDates.last;
    final now = DateTime.now();
    final end = validDates.length == 1 && now.isAfter(oldest) ? now : latest;
    final days = _calendarDayDiff(oldest, end).abs();

    if (days == 0) return "Today";
    if (days < 60) return "${days}d";
    if (days < 365) return "${(days / 30).round()}mo";
    return "${(days / 365).toStringAsFixed(1)}y";
  }

  ({String value, String label}) _computeCadence(List<_TimelineEntry> entries) {
    final validDates = entries
        .map((e) => e.date)
        .whereType<DateTime>()
        .toList();
    if (validDates.length < 2) {
      return (value: "Active", label: "Status");
    }

    final totalHours = validDates.first
        .difference(validDates.last)
        .inHours
        .abs();
    final avgDays = (totalHours / 24.0) / (validDates.length - 1);

    if (avgDays <= 1.5) return (value: "Daily", label: "Cadence");
    if (avgDays <= 10.5) return (value: "Weekly", label: "Cadence");
    if (avgDays <= 18.5) return (value: "Bi-weekly", label: "Cadence");
    if (avgDays <= 45.0) return (value: "Monthly", label: "Cadence");
    return (value: "Ongoing", label: "Cadence");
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
                  'Case Status History',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: p.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Consumer<RemarksProvider>(
                builder: (context, remarksProv, _) {
                  if (remarksProv.remarks.length <= 2) {
                    return const SizedBox(width: 12);
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: _buildSortButton(p),
                  );
                },
              ),
            ],
          ),
        ),
        body: Consumer<RemarksProvider>(
          builder: (context, remarksProv, _) {
            if (remarksProv.loading && remarksProv.remarks.isEmpty) {
              return _buildLoadingShimmer(p, bottomInset);
            }

            if (remarksProv.errorMessage != null &&
                remarksProv.remarks.isEmpty) {
              return _buildErrorState(p, remarksProv.errorMessage!);
            }

            if (remarksProv.remarks.isEmpty) {
              return _buildEmptyState(p);
            }

            final normalized = _getNormalizedEntries(remarksProv.remarks);
            final latestEntry = normalized.first;
            final historyBase = normalized.length > 1
                ? normalized.sublist(1)
                : const <_TimelineEntry>[];
            final displayedHistory = _oldestFirst
                ? historyBase.reversed.toList()
                : historyBase;

            return RefreshIndicator(
              color: p.goldHighlight,
              backgroundColor: p.surface,
              onRefresh: _refreshRemarks,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 28),
                children: [
                  _buildCurrentStatusHero(
                    p,
                    latest: latestEntry,
                    allEntries: normalized,
                  ),
                  const SizedBox(height: 22),
                  if (displayedHistory.isNotEmpty) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            "Previous Milestones",
                            style: GoogleFonts.outfit(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          "Tap card for details",
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ..._buildGroupedTimeline(p, displayedHistory),
                  ] else ...[
                    _buildSingleUpdateNote(p),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSortButton(AppPalette p) {
    return Material(
      color: p.surfaceAlt,
      shape: StadiumBorder(side: BorderSide(color: p.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _oldestFirst = !_oldestFirst);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert_rounded, size: 15, color: p.textSecondary),
              const SizedBox(width: 4),
              Text(
                _oldestFirst ? "Oldest" : "Newest",
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. SIGNATURE ESPRESSO HERO CARD (CURRENT ACTIVE STATUS)
  // ===========================================================================
  Widget _buildCurrentStatusHero(
    AppPalette p, {
    required _TimelineEntry latest,
    required List<_TimelineEntry> allEntries,
  }) {
    final trackedSpan = _computeTrackedSpan(allEntries);
    final cadence = _computeCadence(allEntries);
    final timeStr = _formatTime(latest.date);
    final dateLine = timeStr != null
        ? "${_formatDateLine(latest.date)} · $timeStr"
        : _formatDateLine(latest.date);

    final Color heroBorder = widget.isDark
        ? const Color.fromRGBO(242, 206, 99, 0.34)
        : const Color.fromRGBO(242, 206, 99, 0.40);
    final Color pillBg = widget.isDark
        ? const Color.fromRGBO(242, 206, 99, 0.14)
        : const Color.fromRGBO(242, 206, 99, 0.18);
    final Color innerDivider = const Color.fromRGBO(255, 255, 255, 0.12);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.heroBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: heroBorder, width: 1),
        boxShadow: widget.isDark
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PulsingStatusDot(color: p.heroAccent),
                    const SizedBox(width: 7),
                    Text(
                      "CURRENT STATUS",
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: p.heroAccent,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  _formatHeroUpdatedLabel(latest.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.heroMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            latest.item.remarks.trim().isNotEmpty
                ? latest.item.remarks.trim()
                : "Status Updated",
            style: GoogleFonts.outfit(
              fontSize: 21,
              fontWeight: FontWeight.w600,
              color: p.heroInk,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            dateLine,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: p.heroMuted,
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: innerDivider),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _heroStatItem(
                    value: "${allEntries.length}",
                    label: allEntries.length == 1 ? "Update" : "Updates",
                    valueColor: p.heroInk,
                    labelColor: p.heroMuted,
                  ),
                ),
                Container(width: 1, color: innerDivider),
                Expanded(
                  child: _heroStatItem(
                    value: trackedSpan,
                    label: "Tracked",
                    valueColor: p.heroInk,
                    labelColor: p.heroMuted,
                  ),
                ),
                Container(width: 1, color: innerDivider),
                Expanded(
                  child: _heroStatItem(
                    value: cadence.value,
                    label: cadence.label,
                    valueColor: p.heroAccent,
                    labelColor: p.heroMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStatItem({
    required String value,
    required String label,
    required Color valueColor,
    required Color labelColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            color: labelColor,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. MONTH-GROUPED TIMELINE
  // ===========================================================================
  List<Widget> _buildGroupedTimeline(
    AppPalette p,
    List<_TimelineEntry> entries,
  ) {
    final widgets = <Widget>[];
    String? currentMonth;

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final month = entry.monthGroupLabel;
      final isNewMonth = month != currentMonth;
      final bool isLastOverall = i == entries.length - 1;
      final bool nextStartsNewMonth =
          !isLastOverall && entries[i + 1].monthGroupLabel != month;

      if (isNewMonth) {
        currentMonth = month;
        widgets.add(_buildMonthDivider(p, month, isFirst: i == 0));
      }

      widgets.add(
        _buildTimelineRow(
          p,
          entry: entry,
          showTopConnector: !isNewMonth,
          showBottomConnector: !isLastOverall && !nextStartsNewMonth,
        ),
      );
    }

    return widgets;
  }

  Widget _buildMonthDivider(
    AppPalette p,
    String label, {
    required bool isFirst,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 10 : 14, bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: p.border),
            ),
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: p.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: p.border)),
        ],
      ),
    );
  }

  Widget _buildTimelineRow(
    AppPalette p, {
    required _TimelineEntry entry,
    required bool showTopConnector,
    required bool showBottomConnector,
  }) {
    final bool isExpanded = _expandedKey == entry.keyId;
    final String stepLabel =
        "Update #${entry.stepNumber.toString().padLeft(2, '0')}";
    final String? recordedTime = _formatTime(entry.date);

    return Stack(
      children: [
        // Vertical timeline rail drawn behind the node (stretches naturally
        // with the Stack height without IntrinsicHeight, avoiding overflow
        // during expand/collapse animations).
        if (showTopConnector)
          Positioned(
            left: 11.25,
            top: 0,
            height: 25,
            child: Container(width: 1.5, color: p.border),
          ),
        if (showBottomConnector)
          Positioned(
            left: 11.25,
            top: 25,
            bottom: 0,
            child: Container(width: 1.5, color: p.border),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left gold timeline node
            SizedBox(
              width: 24,
              child: Padding(
                padding: const EdgeInsets.only(top: 15),
                child: Center(
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.canvas,
                      border: Border.all(color: p.goldHighlight, width: 2),
                    ),
                    child: Center(
                      child: Container(
                        width: 6.5,
                        height: 6.5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.goldHighlight,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Right milestone card
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  decoration: p.card(radius: 16),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _expandedKey = isExpanded ? null : entry.keyId;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.item.remarks.trim().isNotEmpty
                                        ? entry.item.remarks.trim()
                                        : "Status updated",
                                    style: GoogleFonts.outfit(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.pillBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _formatRelativePill(entry.date),
                                    style: GoogleFonts.outfit(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: p.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _formatDateLine(entry.date),
                                    style: GoogleFonts.outfit(
                                      fontSize: 12.5,
                                      color: p.textMuted,
                                    ),
                                  ),
                                ),
                                Text(
                                  stepLabel,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: p.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            ClipRect(
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutCubic,
                                alignment: Alignment.topCenter,
                                child: isExpanded
                                    ? Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const SizedBox(height: 10),
                                          Container(height: 1, color: p.border),
                                          const SizedBox(height: 9),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.schedule_rounded,
                                                size: 14,
                                                color: p.textMuted,
                                              ),
                                              const SizedBox(width: 5),
                                              Expanded(
                                                child: Text(
                                                  recordedTime != null
                                                      ? "Recorded $recordedTime"
                                                      : "Logged on case record",
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 12,
                                                    color: p.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      )
                                    : const SizedBox(
                                        width: double.infinity,
                                        height: 0,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSingleUpdateNote(AppPalette p) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: p.card(radius: 16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: p.pillBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.timeline_rounded, size: 19, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "Your timeline has started. Future case updates will appear below as your legal team logs progress.",
              style: GoogleFonts.outfit(
                fontSize: 13,
                height: 1.4,
                color: p.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. SHIMMER LOADING, EMPTY & ERROR STATES
  // ===========================================================================
  Widget _buildLoadingShimmer(AppPalette p, double bottomInset) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 24),
        children: [
          Container(
            height: 174,
            decoration: BoxDecoration(
              color: p.shimmerBase,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                width: 136,
                height: 16,
                decoration: BoxDecoration(
                  color: p.shimmerBase,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const Spacer(),
              Container(
                width: 96,
                height: 12,
                decoration: BoxDecoration(
                  color: p.shimmerBase,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(
            4,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: p.shimmerBase,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Container(
                      height: 82,
                      decoration: BoxDecoration(
                        color: p.shimmerBase,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppPalette p) {
    return RefreshIndicator(
      color: p.goldHighlight,
      backgroundColor: p.surface,
      onRefresh: _refreshRemarks,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 72),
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
                    Icons.history_toggle_off_rounded,
                    size: 28,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "No Case Updates Yet",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Live milestones and remarks from your legal team will appear here as your case progresses.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    height: 1.45,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _refreshRemarks,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text("Refresh"),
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

  Widget _buildErrorState(AppPalette p, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: p.card(radius: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.cloud_off_rounded, size: 26, color: p.accent),
              ),
              const SizedBox(height: 14),
              Text(
                "Unable to Load History",
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  height: 1.4,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _refreshRemarks,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text("Try Again"),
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
      ),
    );
  }
}

class _PulsingStatusDot extends StatefulWidget {
  final Color color;

  const _PulsingStatusDot({required this.color});

  @override
  State<_PulsingStatusDot> createState() => _PulsingStatusDotState();
}

class _PulsingStatusDotState extends State<_PulsingStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 10,
      height: 10,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_controller.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1.0 + (t * 0.65),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: 0.35 * (1.0 - t)),
                  ),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
