import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart'
    show LocalStorageHelper;
import 'package:ama_legal_solutions/provider/notifications/notification_history_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

class NotificationHistoryScreen extends StatefulWidget {
  const NotificationHistoryScreen({super.key});

  @override
  State<NotificationHistoryScreen> createState() =>
      _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState extends State<NotificationHistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  String? userId;
  bool _userResolved = false;
  NotificationHistoryProvider? _provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = Provider.of<NotificationHistoryProvider>(
        context,
        listen: false,
      );
      _provider = provider;

      final phone = await LocalStorageHelper.getString("userPhone");
      await provider.adminFetchLastOpenedNotificationTime(phone: phone ?? "");
      if (!mounted) return;

      await _loadUserAndFetch(provider);
      if (!mounted) return;
      _scrollController.addListener(_onScroll);
    });
  }

  String formatNotifDate(DateTime date) {
    return DateFormat('dd/MM/yyyy').format(date);
  }

  String formatNotifTime(DateTime date) {
    return DateFormat('hh:mm a').format(date);
  }

  Future<void> _markNotificationsSeen() async {
    final provider = _provider;
    if (provider == null) return;
    final phone = await LocalStorageHelper.getString("userPhone");
    if (phone != null && phone.trim().isNotEmpty) {
      await provider.adminUpdateLastOpenedNotificationTime(phone: phone.trim());
    }
  }

  @override
  void dispose() {
    _markNotificationsSeen();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadUserAndFetch(NotificationHistoryProvider provider) async {
    final role = (await getUserRole())?.trim();
    final phone = (await getUserPhone())?.trim();
    if (!mounted) return;

    if (role != null && role.isNotEmpty && phone != null && phone.isNotEmpty) {
      final resolvedId = "${role}_$phone";
      setState(() {
        userId = resolvedId;
        _userResolved = true;
      });

      await provider.fetchUserNotificationHistory(resolvedId);
      if (mounted) setState(() {});
    } else {
      setState(() {
        userId = null;
        _userResolved = true;
      });
    }
  }

  int _toUnixSeconds(int timestamp) {
    return timestamp.abs() > 9999999999 ? timestamp ~/ 1000 : timestamp;
  }

  bool shouldShowDot(
    NotificationHistoryProvider provider,
    int notificationTimestamp,
  ) {
    final lastOpened = provider.adminLastOpenedNotificationTime;
    if (lastOpened == null) return true;
    return _toUnixSeconds(notificationTimestamp) > _toUnixSeconds(lastOpened);
  }

  void _onScroll() {
    final id = userId;
    final provider = _provider;
    if (id == null || provider == null || !_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels > 0 &&
        position.pixels >= position.maxScrollExtent - 200 &&
        provider.hasMore &&
        !provider.isPaginating &&
        !provider.isLoading) {
      provider.fetchUserNotificationHistory(id, loadMore: true);
    }
  }

  Future<void> _onRefresh() async {
    final id = userId;
    final provider = _provider;
    if (id == null || provider == null) return;

    provider.reset();
    try {
      await provider.fetchUserNotificationHistory(id);
    } catch (e) {
      debugPrint("Refresh failed: $e");
    }
  }

  PreferredSizeWidget _buildAppBar(double screenWidth, bool isDark) {
    final bgColor = isDark
        ? const Color(0xFF121417).withValues(alpha: 0.96)
        : const Color(0xFFFBF7EE).withValues(alpha: 0.96);
    final borderColor = isDark
        ? const Color(0xFF292D34)
        : const Color(0xFFEAE0CD);
    final fgColor = isDark ? const Color(0xFFECE7DF) : const Color(0xFF2D2319);

    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight + 10),
      child: Container(
        height: kToolbarHeight + MediaQuery.of(context).padding.top,
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            IconButton(
              padding: EdgeInsets.zero,
              icon: Image.asset(
                AppAssets.backArrowIcon,
                width: (screenWidth * 0.06).clamp(20.0, 26.0),
                height: (screenWidth * 0.06).clamp(20.0, 26.0),
                fit: BoxFit.contain,
                color: fgColor,
              ),
              onPressed: () => AppNavigation.goBack(context),
              splashRadius: 24,
            ),
            SizedBox(width: screenWidth * 0.01),
            Text(
              'Notifications History',
              style: GoogleFonts.outfit(
                color: fgColor,
                fontSize: (screenWidth * 0.056).clamp(18.0, 23.0),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String notificationGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final notifDate = DateTime(date.year, date.month, date.day);
    final difference = today.difference(notifDate).inDays;

    if (difference <= 0) return "Today";
    if (difference == 1) return "Yesterday";
    if (difference <= 7) return "Last 7 days";
    return DateFormat('MMMM yyyy').format(date);
  }

  DateTime parseTimestamp(int timestamp) {
    if (timestamp.abs() <= 9999999999) {
      return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    }
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: isDark
            ? const Color(0xFF121417)
            : const Color(0xFFFBF7EE),
        extendBody: true,
        extendBodyBehindAppBar: true,
        appBar: _buildAppBar(screenWidth, isDark),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Consumer<NotificationHistoryProvider>(
            builder: (context, provider, _) {
              return _buildBody(
                provider: provider,
                isDark: isDark,
                screenWidth: screenWidth,
                screenHeight: screenHeight,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required NotificationHistoryProvider provider,
    required bool isDark,
    required double screenWidth,
    required double screenHeight,
  }) {
    final double topPadding =
        MediaQuery.of(context).padding.top + kToolbarHeight;
    final accent = isDark ? const Color(0xFFF2CE63) : const Color(0xFFE2BC42);
    final refreshBg = isDark ? const Color(0xFF1B1E23) : Colors.white;
    final primaryText = isDark
        ? const Color(0xFFECE7DF)
        : const Color(0xFF2D2319);
    final secondaryText = isDark
        ? const Color(0xFF9A968F)
        : const Color(0xFF766A5C);
    final bodyText = isDark ? const Color(0xFFB9B4AC) : const Color(0xFF5F5347);

    if (!_userResolved) {
      return Center(child: CircularProgressIndicator(color: accent));
    }

    if (userId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            "Please sign in to view notification history.",
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(fontSize: 15, color: secondaryText),
          ),
        ),
      );
    }

    return RefreshIndicator(
      edgeOffset: topPadding,
      color: accent,
      backgroundColor: refreshBg,
      onRefresh: _onRefresh,
      child: provider.isLoading && provider.notifications.isEmpty
          ? Center(child: CircularProgressIndicator(color: accent))
          : provider.notifications.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: screenHeight * 0.35),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          provider.errorMessage != null
                              ? Icons.wifi_off_rounded
                              : Icons.notifications_none,
                          color: secondaryText,
                          size: (screenWidth * 0.16).clamp(48.0, 72.0),
                        ),
                        SizedBox(height: screenHeight * 0.02),
                        Text(
                          provider.errorMessage ?? "No notifications yet",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            fontSize: (screenWidth * 0.043).clamp(15.0, 18.0),
                            color: secondaryText,
                          ),
                        ),
                        if (provider.errorMessage != null) ...[
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: _onRefresh,
                            child: Text(
                              "Retry",
                              style: GoogleFonts.outfit(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                0,
                topPadding,
                0,
                MediaQuery.of(context).padding.bottom + screenHeight * 0.02,
              ),
              itemCount:
                  provider.notifications.length +
                  (provider.isPaginating ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == provider.notifications.length &&
                    provider.isPaginating) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(color: accent),
                    ),
                  );
                }

                final notif = provider.notifications[index];
                final DateTime notifDate = parseTimestamp(notif.timestamp);
                final String notifDay = formatNotifDate(notifDate);
                final String notifTime = formatNotifTime(notifDate);
                final currentLabel = notificationGroupLabel(notifDate);

                String? previousLabel;
                if (index > 0) {
                  previousLabel = notificationGroupLabel(
                    parseTimestamp(provider.notifications[index - 1].timestamp),
                  );
                }

                final bool showHeader = currentLabel != previousLabel;
                final bool isUnread = shouldShowDot(provider, notif.timestamp);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showHeader)
                      Padding(
                        padding: EdgeInsets.only(
                          left: screenWidth * 0.04,
                          bottom: screenHeight * 0.01,
                          top: screenHeight * 0.02,
                        ),
                        child: Text(
                          currentLabel,
                          style: GoogleFonts.outfit(
                            fontSize: (screenWidth * 0.048).clamp(16.0, 20.0),
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                    Container(
                      margin: EdgeInsets.only(
                        bottom: screenHeight * 0.014,
                        left: screenWidth * 0.035,
                        right: screenWidth * 0.035,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? (isUnread
                                  ? const Color(0xFF23272E)
                                  : const Color(0xFF1B1E23))
                            : (isUnread
                                  ? const Color(0xFFF8F1E1)
                                  : Colors.white),
                        border: Border.all(
                          color: isUnread
                              ? accent
                              : (isDark
                                    ? const Color(0xFF2A2E35)
                                    : const Color(0xFFE9DFCC)),
                          width: isUnread ? 1.4 : 1,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: isDark
                            ? null
                            : const [
                                BoxShadow(
                                  color: Color.fromRGBO(45, 35, 25, 0.05),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.018,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(right: screenWidth * 0.03),
                            child: Image.asset(
                              isDark
                                  ? AppAssets.notificationAppIcon
                                  : AppAssets.amaNotificationIcon,
                              width: (screenWidth * 0.10).clamp(34.0, 46.0),
                              height: (screenWidth * 0.10).clamp(34.0, 46.0),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        notif.title,
                                        style: GoogleFonts.outfit(
                                          fontSize: (screenWidth * 0.042).clamp(
                                            14.0,
                                            17.0,
                                          ),
                                          fontWeight: FontWeight.w600,
                                          color: primaryText,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: screenWidth * 0.02),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          notifDay,
                                          style: GoogleFonts.outfit(
                                            fontSize: (screenWidth * 0.030)
                                                .clamp(10.5, 13.0),
                                            color: secondaryText,
                                            height: 1.15,
                                          ),
                                        ),
                                        Text(
                                          notifTime,
                                          style: GoogleFonts.outfit(
                                            fontSize: (screenWidth * 0.028)
                                                .clamp(10.0, 12.5),
                                            color: secondaryText,
                                            height: 1.15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: screenHeight * 0.008),
                                Text(
                                  notif.body,
                                  style: GoogleFonts.outfit(
                                    fontSize: (screenWidth * 0.036).clamp(
                                      13.0,
                                      15.5,
                                    ),
                                    fontWeight: FontWeight.w400,
                                    color: bodyText,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
