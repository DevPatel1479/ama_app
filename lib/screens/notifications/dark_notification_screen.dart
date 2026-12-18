import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart'
    show LocalStorageHelper;
import 'package:ama_legal_solutions/models/notification_model.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart'
    show notificationReadStateProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

enum _NotifFilter { all, unread, ama, tips }

class _NotificationGroup {
  final String label;
  final List<NotificationModel> items;

  const _NotificationGroup({required this.label, required this.items});
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  NotificationProvider? _provider;
  final ScrollController _scrollController = ScrollController();

  String? _userRole;
  bool _isFetchingMore = false;
  bool _allMarkedReadLocally = false;
  bool _hasMarkedSeenOnServer = false;
  _NotifFilter _selectedFilter = _NotifFilter.all;
  final Set<String> _locallyReadIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider = Provider.of<NotificationProvider>(context, listen: false);
      _provider!.clearNotifications();

      final phone = await LocalStorageHelper.getString("userPhone");
      await _provider!.fetchLastOpenedNotificationTime(phone: phone ?? "");
      if (!mounted) return;

      await _loadRoleAndFetch();
      if (!mounted) return;

      _scrollController.addListener(_onScroll);
    });
  }

  void _onScroll() {
    final provider = _provider;
    if (provider == null || !_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isFetchingMore &&
        !provider.isLoading &&
        provider.hasMore) {
      _fetchMore();
    }
  }

  Future<void> _loadRoleAndFetch() async {
    final role = await LocalStorageHelper.getString("userRole");
    if (!mounted) return;

    setState(() => _userRole = role);

    if (role != null && role.isNotEmpty) {
      await _provider?.fetchNotifications(context: context, role: role);
    }
  }

  Future<void> _fetchMore() async {
    if (_userRole == null || _userRole!.isEmpty || _provider == null) return;

    setState(() => _isFetchingMore = true);
    try {
      await _provider!.fetchNotifications(
        context: context,
        role: _userRole!,
        loadMore: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isFetchingMore = false);
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_userRole != null && _userRole!.isNotEmpty && _provider != null) {
      await _provider!.fetchNotifications(context: context, role: _userRole!);
      if (!mounted) return;
      setState(() {
        _allMarkedReadLocally = false;
        _hasMarkedSeenOnServer = false;
      });
    }
  }

  Future<void> _markNotificationsSeen() async {
    if (_hasMarkedSeenOnServer) return;
    _hasMarkedSeenOnServer = true;

    await notificationReadStateProvider.clearNotification();
    final phone = await LocalStorageHelper.getString("userPhone");
    if (phone != null && phone.isNotEmpty) {
      await _provider?.updateLastOpenedNotificationTime(phone: phone);
    }
  }

  Future<void> _handleMarkAllRead() async {
    setState(() {
      _allMarkedReadLocally = true;
    });
    await _markNotificationsSeen();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  int _toUnixSeconds(int timestamp) {
    return timestamp.abs() > 9999999999 ? timestamp ~/ 1000 : timestamp;
  }

  DateTime _parseTimestamp(int timestamp) {
    if (timestamp.abs() <= 9999999999) {
      return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    }
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  String _formatNotifTime(DateTime date) => DateFormat('hh:mm a').format(date);

  String _formatShortDate(DateTime date) => DateFormat('dd MMM').format(date);

  String _formatFullDateTime(DateTime date) =>
      DateFormat('dd MMM yyyy · hh:mm a').format(date);

  String _notificationGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final notifDate = DateTime(date.year, date.month, date.day);
    final difference = today.difference(notifDate).inDays;

    if (difference <= 0) return "Today";
    if (difference == 1) return "Yesterday";
    if (difference <= 7) return "Last 7 days";
    return DateFormat('MMMM yyyy').format(date);
  }

  bool _isUnread(NotificationProvider provider, NotificationModel notif) {
    if (_allMarkedReadLocally || _locallyReadIds.contains(notif.id)) {
      return false;
    }
    final lastOpened = provider.lastOpenedNotificationTime;
    if (lastOpened == null) return true;

    return _toUnixSeconds(notif.timestamp) > _toUnixSeconds(lastOpened);
  }

  bool _isAmaNotification(NotificationModel notif) {
    final title = notif.title.toLowerCase();
    final topics = (notif.topics ?? const <String>[])
        .map((t) => t.toLowerCase())
        .toList();

    return title.contains('ama question') ||
        title.contains('new answer') ||
        title.contains('new comment') ||
        title.contains('answered your') ||
        title.contains('replied to your') ||
        (title.contains('answer from') && title.contains('ama')) ||
        topics.any(
          (t) => t.contains('ama_answer') || t.contains('ama_comment'),
        );
  }

  String _categoryLabel(NotificationModel notif) {
    if (_isAmaNotification(notif)) return 'AMA Reply';
    final text = '${notif.title} ${notif.body}'.toLowerCase();
    if (text.contains('right') || text.contains('consumer')) {
      return 'Know Your Rights';
    }
    if (text.contains('fact') ||
        text.contains('boost') ||
        text.contains('safety') ||
        text.contains('morning') ||
        text.contains('wake up')) {
      return 'Legal Fact';
    }
    return 'Legal Update';
  }

  List<NotificationModel> _applyFilter(
    NotificationProvider provider,
    List<NotificationModel> all,
  ) {
    switch (_selectedFilter) {
      case _NotifFilter.all:
        return all;
      case _NotifFilter.unread:
        return all.where((n) => _isUnread(provider, n)).toList();
      case _NotifFilter.ama:
        return all.where(_isAmaNotification).toList();
      case _NotifFilter.tips:
        return all.where((n) => !_isAmaNotification(n)).toList();
    }
  }

  List<_NotificationGroup> _groupNotifications(List<NotificationModel> items) {
    final groups = <_NotificationGroup>[];
    for (final notif in items) {
      final label = _notificationGroupLabel(_parseTimestamp(notif.timestamp));
      if (groups.isEmpty || groups.last.label != label) {
        groups.add(_NotificationGroup(label: label, items: [notif]));
      } else {
        groups.last.items.add(notif);
      }
    }
    return groups;
  }

  void _openAma() {
    AppNavigation.openTab(context, AppPathsForScreen.amaPath);
  }

  void _onTapNotification(NotificationModel notif, bool isDark) {
    if (!_locallyReadIds.contains(notif.id)) {
      setState(() => _locallyReadIds.add(notif.id));
    }
    _showNotificationDetailSheet(notif, isDark);
  }

  void _showNotificationDetailSheet(NotificationModel notif, bool isDark) {
    final p = HomePalette(isDark);
    final isAma = _isAmaNotification(notif);
    final dateText = _formatFullDateTime(_parseTimestamp(notif.timestamp));
    final amaLogoAsset = isDark
        ? AppAssets.notificationAppIcon
        : AppAssets.amaNotificationIcon;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildAmaLogoBadge(
                      assetPath: amaLogoAsset,
                      palette: p,
                      isDark: isDark,
                      isAma: isAma,
                      size: 42,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: p.pillBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              _categoryLabel(notif),
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dateText,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  notif.title,
                  style: GoogleFonts.outfit(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                    height: 1.3,
                  ),
                ),
                if (notif.body.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(sheetCtx).size.height * 0.36,
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        notif.body,
                        style: GoogleFonts.outfit(
                          fontSize: 14.5,
                          color: p.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final copyText = notif.body.trim().isEmpty
                            ? notif.title
                            : '${notif.title}\n\n${notif.body}';
                        await Clipboard.setData(ClipboardData(text: copyText));
                        if (!sheetCtx.mounted) return;
                        Navigator.of(sheetCtx).pop();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Copied to clipboard'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.textPrimary,
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(
                        'Copy',
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          if (isAma) {
                            _openAma();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.primaryButtonBg,
                          foregroundColor: p.primaryButtonInk,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isAma ? 'Open conversation' : 'Done',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (isAma) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward_rounded, size: 16),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDark);

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          bottom: false,
          child: Consumer<NotificationProvider>(
            builder: (context, provider, _) {
              final allNotifs = provider.notifications;
              final unreadCount = allNotifs
                  .where((n) => _isUnread(provider, n))
                  .length;
              final filteredNotifs = _applyFilter(provider, allNotifs);

              return Column(
                children: [
                  _buildHeader(
                    palette: p,
                    isDark: isDark,
                    totalCount: allNotifs.length,
                    unreadCount: unreadCount,
                  ),
                  Expanded(
                    child: _buildBody(
                      provider: provider,
                      palette: p,
                      isDark: isDark,
                      filteredNotifs: filteredNotifs,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({
    required HomePalette palette,
    required bool isDark,
    required int totalCount,
    required int unreadCount,
  }) {
    final amaLogoAsset = isDark
        ? AppAssets.notificationAppIcon
        : AppAssets.amaNotificationIcon;

    return Container(
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(
          bottom: BorderSide(color: palette.headerBorder, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () => AppNavigation.goBack(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 38,
                  ),
                  splashRadius: 22,
                  icon: Image.asset(
                    AppAssets.backArrowIcon,
                    width: 21,
                    height: 21,
                    fit: BoxFit.contain,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(width: 2),
                Image.asset(
                  amaLogoAsset,
                  width: 27,
                  height: 27,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Notifications',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: palette.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (unreadCount > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: palette.pillBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '$unreadCount new',
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 24,
                        height: 2.2,
                        decoration: BoxDecoration(
                          color: palette.goldHighlight,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: unreadCount > 0 ? _handleMarkAllRead : null,
                  borderRadius: BorderRadius.circular(10),
                  child: Opacity(
                    opacity: unreadCount > 0 ? 1.0 : 0.42,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.done_all_rounded,
                            size: 16,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Read all',
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildFilterPill(
                  palette: palette,
                  filter: _NotifFilter.all,
                  label: totalCount > 0 ? 'All ($totalCount)' : 'All',
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  palette: palette,
                  filter: _NotifFilter.unread,
                  label: 'Unread ($unreadCount)',
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  palette: palette,
                  filter: _NotifFilter.ama,
                  label: 'AMA Replies',
                ),
                const SizedBox(width: 8),
                _buildFilterPill(
                  palette: palette,
                  filter: _NotifFilter.tips,
                  label: 'Legal Tips',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildFilterPill({
    required HomePalette palette,
    required _NotifFilter filter,
    required String label,
  }) {
    final isSelected = _selectedFilter == filter;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (_selectedFilter != filter) {
            setState(() => _selectedFilter = filter);
          }
        },
        borderRadius: BorderRadius.circular(99),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? palette.primaryButtonBg : palette.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: isSelected ? Colors.transparent : palette.border,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? palette.primaryButtonInk
                  : palette.textSecondary,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required NotificationProvider provider,
    required HomePalette palette,
    required bool isDark,
    required List<NotificationModel> filteredNotifs,
  }) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return _buildLoadingSkeleton(palette);
    }

    if (provider.notifications.isEmpty) {
      if (provider.errorMessage != null) {
        return RefreshIndicator(
          color: palette.goldHighlight,
          backgroundColor: palette.surface,
          onRefresh: _onRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    size: 46,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Could not load notifications',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    provider.errorMessage!,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _onRefresh,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.primaryButtonBg,
                      foregroundColor: palette.primaryButtonInk,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }

      return RefreshIndicator(
        color: palette.goldHighlight,
        backgroundColor: palette.surface,
        onRefresh: _onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
          children: [
            _buildEmptyState(
              palette: palette,
              title: 'No notifications yet',
              subtitle:
                  'Legal facts, rights updates, and replies to your AMA questions will appear here.',
              showResetFilter: false,
            ),
          ],
        ),
      );
    }

    if (filteredNotifs.isEmpty) {
      final isUnreadEmpty = _selectedFilter == _NotifFilter.unread;
      return RefreshIndicator(
        color: palette.goldHighlight,
        backgroundColor: palette.surface,
        onRefresh: _onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
          children: [
            _buildEmptyState(
              palette: palette,
              title: isUnreadEmpty
                  ? 'You’re all caught up'
                  : 'No updates in this filter',
              subtitle: isUnreadEmpty
                  ? 'You have read all of your latest legal notifications.'
                  : 'Switch back to All to view every notification.',
              showResetFilter: true,
            ),
          ],
        ),
      );
    }

    final groups = _groupNotifications(filteredNotifs);
    final showLoaderFooter =
        provider.hasMore && _selectedFilter == _NotifFilter.all;

    return RefreshIndicator(
      color: palette.goldHighlight,
      backgroundColor: palette.surface,
      onRefresh: _onRefresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        itemCount: groups.length + (showLoaderFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == groups.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: palette.goldHighlight,
                  ),
                ),
              ),
            );
          }

          final group = groups[index];
          return _buildDateGroupSection(
            provider: provider,
            palette: palette,
            isDark: isDark,
            group: group,
          );
        },
      ),
    );
  }

  Widget _buildDateGroupSection({
    required NotificationProvider provider,
    required HomePalette palette,
    required bool isDark,
    required _NotificationGroup group,
  }) {
    final count = group.items.length;
    final countLabel = count == 1 ? '1 update' : '$count updates';

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  group.label.toUpperCase(),
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.85,
                    color: palette.textMuted,
                  ),
                ),
                Text(
                  countLabel,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.border, width: 1),
              boxShadow: isDark
                  ? null
                  : const [
                      BoxShadow(
                        color: Color.fromRGBO(45, 35, 25, 0.055),
                        blurRadius: 12,
                        offset: Offset(0, 3),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Column(
                children: [
                  for (int i = 0; i < group.items.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, thickness: 1, color: palette.border),
                    _buildNotificationRow(
                      notif: group.items[i],
                      groupLabel: group.label,
                      isUnread: _isUnread(provider, group.items[i]),
                      palette: palette,
                      isDark: isDark,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationRow({
    required NotificationModel notif,
    required String groupLabel,
    required bool isUnread,
    required HomePalette palette,
    required bool isDark,
  }) {
    final notifDate = _parseTimestamp(notif.timestamp);
    final isRecentGroup = groupLabel == 'Today' || groupLabel == 'Yesterday';
    final timeText = isRecentGroup
        ? _formatNotifTime(notifDate)
        : _formatShortDate(notifDate);
    final isAma = _isAmaNotification(notif);
    final amaLogoAsset = isDark
        ? AppAssets.notificationAppIcon
        : AppAssets.amaNotificationIcon;
    final unreadBg = isDark ? const Color(0xFF22262E) : const Color(0xFFFAF3E3);

    return Material(
      color: isUnread ? unreadBg : palette.surface,
      child: InkWell(
        onTap: () => _onTapNotification(notif, isDark),
        splashColor: palette.pillBg,
        highlightColor: palette.pillBg.withValues(alpha: 0.45),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAmaLogoBadge(
                assetPath: amaLogoAsset,
                palette: palette,
                isDark: isDark,
                isAma: isAma,
                size: 42,
              ),
              const SizedBox(width: 12),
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
                              fontSize: 14.5,
                              fontWeight: isUnread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: palette.textPrimary,
                              height: 1.28,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 1.5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                timeText,
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: palette.textMuted,
                                ),
                              ),
                              if (isUnread) ...[
                                const SizedBox(width: 6),
                                Container(
                                  width: 7.5,
                                  height: 7.5,
                                  decoration: BoxDecoration(
                                    color: palette.goldHighlight,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (notif.body.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notif.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: palette.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (isAma) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (!_locallyReadIds.contains(notif.id)) {
                            setState(() => _locallyReadIds.add(notif.id));
                          }
                          _openAma();
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Open conversation',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: palette.accent,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Preserves the recognizable AMA cube logo inside a clean Espresso Inbox
  /// squircle badge, adding a tiny reply indicator on AMA conversations.
  Widget _buildAmaLogoBadge({
    required String assetPath,
    required HomePalette palette,
    required bool isDark,
    required bool isAma,
    double size = 42,
  }) {
    final badgeBg = isDark ? palette.surfaceAlt : const Color(0xFFF6EFE1);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: palette.border.withValues(alpha: isDark ? 0.9 : 0.75),
                width: 1,
              ),
            ),
            child: Image.asset(assetPath, fit: BoxFit.contain),
          ),
          if (isAma)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  color: palette.goldHighlight,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.surface, width: 1.8),
                ),
                child: Icon(
                  Icons.chat_bubble_rounded,
                  size: 8.5,
                  color: isDark ? HomePalette.nightCanvas : Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required HomePalette palette,
    required String title,
    required String subtitle,
    required bool showResetFilter,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: palette.pillBg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            showResetFilter
                ? Icons.done_all_rounded
                : Icons.notifications_none_rounded,
            size: 28,
            color: palette.accent,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            color: palette.textMuted,
            height: 1.45,
          ),
        ),
        if (showResetFilter) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => setState(() => _selectedFilter = _NotifFilter.all),
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.accent,
              side: BorderSide(color: palette.border),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            child: Text(
              'Show all notifications',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadingSkeleton(HomePalette palette) {
    return Shimmer.fromColors(
      baseColor: palette.shimmerBase,
      highlightColor: palette.shimmerHighlight,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _skeletonGroup(palette, itemCount: 1),
          const SizedBox(height: 18),
          _skeletonGroup(palette, itemCount: 2),
          const SizedBox(height: 18),
          _skeletonGroup(palette, itemCount: 2),
        ],
      ),
    );
  }

  Widget _skeletonGroup(HomePalette palette, {required int itemCount}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 74,
          height: 12,
          margin: const EdgeInsets.only(left: 4, bottom: 9),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: List.generate(itemCount, (i) {
              return Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 14,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: palette.surfaceAlt,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 12,
                            width: 190,
                            decoration: BoxDecoration(
                              color: palette.surfaceAlt,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    if (!_hasMarkedSeenOnServer) {
      _markNotificationsSeen();
    }
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }
}
