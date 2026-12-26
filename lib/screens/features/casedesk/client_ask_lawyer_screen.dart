import 'dart:async';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/shimmer_widget.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/screens/features/ama/ama_screen.dart'
    show buildLinkText, timeAgo;
import 'package:ama_legal_solutions/screens/features/casedesk/raise_query_popup.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_casedesk_screen.dart'
    show attachScopedQueriesListener;
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show QuerySnapshot;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

const double _side = 20;

typedef QueriesListenerAttacher =
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? Function({
      required QueryProvider queryProvider,
      required String role,
      required String phone,
      required bool Function() isActive,
    });

/// "Ask your Lawyer" for clients: banner, assigned advocate, and their queries
/// in Pending and Resolved tabs. Staff keep the older screens.
class ClientAskLawyerScreen extends StatefulWidget {
  const ClientAskLawyerScreen({
    super.key,
    this.autoOpenQueryPopup = false,
    this.onAutoOpenConsumed,
    this.attachListener = attachScopedQueriesListener,
  });

  final bool autoOpenQueryPopup;
  final VoidCallback? onAutoOpenConsumed;

  /// Live Firestore updates; replaceable so tests can run without Firebase.
  final QueriesListenerAttacher attachListener;

  @override
  State<ClientAskLawyerScreen> createState() => _ClientAskLawyerScreenState();
}

class _ClientAskLawyerScreenState extends State<ClientAskLawyerScreen> {
  String _status = 'pending';
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  String? _liveRole;
  bool _loadedOnce = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(_load());
      if (context.read<UserInfoProvider>().userInfo == null) {
        unawaited(_loadAdvocate());
      }
      if (!widget.autoOpenQueryPopup) return;
      widget.onAutoOpenConsumed?.call();
      // Let the page transition finish first.
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted) await _askQuery();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final role = context.watch<RealTimeRoleProvider>().role;
    if (role == null || role == _liveRole) return;
    final changed = _liveRole != null;
    _liveRole = role;
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<QueryProvider>();
      final old = _subscription;
      _subscription = null;
      await old?.cancel();
      if (!mounted) return;
      provider.clearAllCaches();
      _loadedOnce = false;
      await _load();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _loadAdvocate() => context
      .read<UserInfoProvider>()
      .fetchUserInfo(context, true, silent: true);

  Future<({String role, String phone})> _account() async {
    final role =
        _liveRole ?? await LocalStorageHelper.getString('userRole') ?? '';
    final phone = await LocalStorageHelper.getString('userPhone') ?? '';
    return (role: role.trim(), phone: phone.trim());
  }

  /// Loads the open tab, and the first time also the other one for its count.
  Future<void> _load() async {
    final token = ++_loadToken;
    final provider = context.read<QueryProvider>();
    final (:role, :phone) = await _account();
    if (!mounted || token != _loadToken) return;
    if (role.isNotEmpty && phone.isNotEmpty) {
      // One after the other: the provider drops an older request when a new
      // one starts. The open tab goes last so it stays the provider's active
      // list.
      final other = _status == 'pending' ? 'resolved' : 'pending';
      for (final status in [if (!_loadedOnce) other, _status]) {
        await provider.fetchQueries(
          context: context,
          role: role,
          phone: phone,
          status: status,
          silent: true,
        );
        if (!mounted || token != _loadToken) return;
      }
      _subscription ??= widget.attachListener(
        queryProvider: provider,
        role: role,
        phone: phone,
        isActive: () => mounted,
      );
    }
    setState(() => _loadedOnce = true);
  }

  Future<void> _loadMore() async {
    final provider = context.read<QueryProvider>();
    final status = _status;
    final cursor = provider.nextCursorFor(status);
    if (cursor == null || provider.isFetchingMore || provider.isLoading) return;
    provider.isFetchingMore = true;
    try {
      final (:role, :phone) = await _account();
      if (!mounted || status != _status || provider.isLoading) return;
      if (role.isEmpty || phone.isEmpty) return;
      await provider.fetchQueries(
        context: context,
        role: role,
        phone: phone,
        status: status,
        lastDocId: cursor,
        append: true,
      );
    } finally {
      provider.isFetchingMore = false;
    }
  }

  void _select(String status) {
    if (_status == status) return;
    setState(() => _status = status);
    _load();
  }

  Future<void> _askQuery() async {
    final sent = await showRaiseQueryPopup(
      context,
      isDark: context.read<ThemeProvider>().isDarkMode,
    );
    if (!mounted || sent != true) return;
    setState(() => _status = 'pending');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = AppPalette(isDark);
    final provider = context.watch<QueryProvider>();
    final list = List<QueryModel>.of(
      _status == 'pending' ? provider.pendingQueries : provider.resolvedQueries,
    )..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    final loading = provider.isLoading || !_loadedOnce;
    final canLoadMore = !loading && provider.nextCursorFor(_status) != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: p.canvas,
        // Only the pop-up has a text field, and it makes room by itself.
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, _side, 6),
                child: _TitleRow(
                  title: 'Ask your Lawyer',
                  color: p.textPrimary,
                  onBack: () => AppNavigation.goBack(context),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: p.accent,
                  backgroundColor: p.surface,
                  onRefresh: () => Future.wait([_load(), _loadAdvocate()]),
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (n) {
                      if (canLoadMore && n.metrics.extentAfter < 300) {
                        _loadMore();
                      }
                      return false;
                    },
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            _side,
                            4,
                            _side,
                            6,
                          ),
                          sliver: SliverList.list(
                            children: [
                              _LawyerBanner(palette: p),
                              const SizedBox(height: 12),
                              _AdvocateCard(palette: p),
                            ],
                          ),
                        ),
                        PinnedHeaderSliver(child: _buildTabs(p, provider)),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            _side,
                            6,
                            _side,
                            24,
                          ),
                          sliver: SliverList.list(
                            children: [
                              if (list.isEmpty && loading)
                                const ShimmerBankCard()
                              else if (list.isEmpty)
                                _buildEmpty(p, provider.errorMessage),
                              for (final query in list)
                                Padding(
                                  key: ValueKey(query.id),
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _QueryCard(query: query, palette: p),
                                ),
                              if (canLoadMore && list.isNotEmpty)
                                TextButton(
                                  onPressed: provider.isFetchingMore
                                      ? null
                                      : _loadMore,
                                  style: TextButton.styleFrom(
                                    foregroundColor: p.accent,
                                  ),
                                  child: Text(
                                    provider.isFetchingMore
                                        ? 'Loading…'
                                        : 'Load more',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _buildAskButton(p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(AppPalette p, String? error) {
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        children: [
          Text(
            error ??
                (_status == 'pending'
                    ? 'No pending queries.'
                    : 'No resolved queries yet.'),
            textAlign: TextAlign.center,
            style: p.body,
          ),
          if (error != null)
            TextButton.icon(
              onPressed: _load,
              style: TextButton.styleFrom(foregroundColor: p.accent),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  Widget _buildTabs(AppPalette p, QueryProvider provider) {
    return Container(
      color: p.canvas,
      padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            _tab(p, provider, 'pending', 'Pending'),
            _tab(p, provider, 'resolved', 'Resolved'),
          ],
        ),
      ),
    );
  }

  Widget _buildAskButton(AppPalette p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(_side, 12, _side, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton.icon(
          onPressed: _askQuery,
          style: ElevatedButton.styleFrom(
            backgroundColor: p.primaryButtonBg,
            foregroundColor: p.primaryButtonInk,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: Icon(
            Icons.add_rounded,
            size: 22,
            color: p.isDark ? p.primaryButtonInk : p.heroAccent,
          ),
          label: Text(
            'Ask a new query',
            style: GoogleFonts.outfit(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    AppPalette p,
    QueryProvider provider,
    String status,
    String label,
  ) {
    final selected = _status == status;
    final loaded = status == 'pending'
        ? provider.pendingQueries.length
        : provider.resolvedQueries.length;
    // "10+" while the server still has older ones to load.
    final more = provider.nextCursorFor(status) != null ? '+' : '';
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: !selected
              ? Colors.transparent
              : p.isDark
              ? p.pillBg
              : p.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _select(status),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (loaded > 0)
                      TextSpan(
                        text: ' $loaded$more',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: p.textMuted,
                        ),
                      ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected ? p.textPrimary : p.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({
    required this.title,
    required this.color,
    required this.onBack,
  });

  final String title;
  final Color color;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: onBack,
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 21, color: color),
        ),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _LawyerBanner extends StatelessWidget {
  const _LawyerBanner({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      height: 142,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.heroBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              // Shrinks instead of overflowing with large phone text.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: 'Trusted\nanswers,\n',
                        children: [
                          TextSpan(
                            text: 'anytime',
                            style: TextStyle(color: p.heroAccent),
                          ),
                        ],
                      ),
                      style: GoogleFonts.outfit(
                        fontSize: 25,
                        height: 1.1,
                        fontWeight: FontWeight.w500,
                        color: p.heroInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '100% confidential',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: p.heroMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Image.asset(
              AppAssets.askLawyerImg,
              fit: BoxFit.cover,
              alignment: const Alignment(0.68, 0),
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdvocateCard extends StatelessWidget {
  const _AdvocateCard({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final info = context.watch<UserInfoProvider>();
    final user = info.userInfo;
    final loading = user == null && (info.isLoading || info.error == null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.pillBg,
              border: Border.all(color: p.goldHighlight, width: 1.5),
            ),
            child: Icon(
              Icons.person_outline_rounded,
              size: 25,
              color: p.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your assigned advocate',
                  style: GoogleFonts.outfit(fontSize: 13, color: p.textMuted),
                ),
                const SizedBox(height: 2),
                if (loading)
                  Container(
                    key: const Key('advocate_loading'),
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    width: 140,
                    height: 12,
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  )
                else
                  Text(
                    user == null
                        ? 'Not available right now'
                        : user.assignedAdvocateName ?? 'Not assigned yet',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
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

/// The lawyer's reply, styled like the expert remark on community questions.
class _ExpertRemark extends StatelessWidget {
  const _ExpertRemark({required this.query, required this.palette});

  final QueryModel query;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final remark = (query.remarks ?? '').trim();
    final name = (query.resolvedBy?.name ?? '').trim();
    final role = query.resolvedBy?.role.toLowerCase() == 'advocate'
        ? 'Advocate'
        : 'AMA Legal Team';
    final resolvedAt = query.resolvedAt ?? 0;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(12),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: p.goldHighlight, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              // Puts the time on its own line when the phone text is large.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  _Pill(
                    icon: Icons.check_rounded,
                    label: remark.isEmpty
                        ? 'Resolved'
                        : 'Verified Expert Remark',
                    ink: _goldInk(p),
                    background: p.pillBg,
                  ),
                  if (resolvedAt > 0)
                    Text(
                      timeAgo(resolvedAt),
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: p.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (remark.isNotEmpty) ...[
              const SizedBox(height: 10),
              buildLinkText(
                remark,
                normalStyle: GoogleFonts.outfit(
                  fontSize: 14.5,
                  height: 1.44,
                  fontWeight: FontWeight.w500,
                  color: p.textPrimary,
                ),
                linkStyle: GoogleFonts.outfit(
                  fontSize: 14.5,
                  height: 1.44,
                  fontWeight: FontWeight.w600,
                  color: p.accent,
                  decoration: TextDecoration.underline,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    AppAssets.appIcon,
                    width: 22,
                    height: 22,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name.isEmpty ? role : '$name · $role',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Gold text that stays readable on the pale gold pills.
Color _goldInk(AppPalette p) => p.isDark ? p.accent : const Color(0xFF7F5F06);

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.ink,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color ink;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: ink),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _sentTime(int seconds) {
  if (seconds <= 0) return '';
  final at = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  final now = DateTime.now();
  final time = DateFormat('h:mm a').format(at);
  if (DateUtils.isSameDay(at, now)) return 'Today, $time';
  if (DateUtils.isSameDay(at, DateTime(now.year, now.month, now.day - 1))) {
    return 'Yesterday, $time';
  }
  return at.year == now.year
      ? '${DateFormat('d MMM').format(at)}, $time'
      : DateFormat('d MMM yyyy').format(at);
}

class _QueryCard extends StatelessWidget {
  const _QueryCard({required this.query, required this.palette});

  final QueryModel query;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final resolved = query.status.toLowerCase() == 'resolved';
    final green = p.isDark ? const Color(0xFF34D399) : const Color(0xFF1F6B3A);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pill(
                icon: resolved ? Icons.check_rounded : Icons.schedule_rounded,
                label: resolved ? 'Resolved' : 'Pending',
                ink: resolved ? green : _goldInk(p),
                background: resolved ? green.withValues(alpha: 0.13) : p.pillBg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _sentTime(query.submittedAt),
                  textAlign: TextAlign.end,
                  style: GoogleFonts.outfit(fontSize: 13, color: p.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            query.clientDisplayText,
            style: GoogleFonts.outfit(
              fontSize: 16,
              height: 1.4,
              color: p.textPrimary,
            ),
          ),
          if (resolved) _ExpertRemark(query: query, palette: p),
        ],
      ),
    );
  }
}
