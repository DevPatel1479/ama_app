import 'dart:async';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';

import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/resolve_query_bottom_sheet.dart';
import 'package:ama_legal_solutions/custom_widgets/shimmer_widget.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/resolve_query/query_remarks_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';

import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

DateTime _safeDateTimeFromEpoch(int ts) {
  if (ts <= 0) return DateTime.fromMillisecondsSinceEpoch(0);
  final millis = (ts > 1000000000000) ? ts : ts * 1000;
  return DateTime.fromMillisecondsSinceEpoch(millis);
}

String formatTimestamp(int ts) {
  if (ts <= 0) return '';
  final dt = _safeDateTimeFromEpoch(ts);
  return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
}

/// Attaches a bounded, role-scoped Firestore listener for case queries:
/// - Admins & advocates listen to the 30 most recent docs in `allQueries`.
/// - Clients/users listen ONLY to their own `queries/91<phone>/userQueries`
///   subcollection (30 most recent), avoiding downloading other clients' PII.
StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
attachScopedQueriesListener({
  required QueryProvider queryProvider,
  required String role,
  required String phone,
  required bool Function() isActive,
}) {
  final normalizedRole = role.trim().toLowerCase();
  final digits = phone.replaceAll(RegExp(r'\D'), '');

  final Query<Map<String, dynamic>> query;
  if (normalizedRole == 'admin' || normalizedRole == 'advocate') {
    query = FirebaseFirestore.instance
        .collection('allQueries')
        .orderBy('submitted_at', descending: true)
        .limit(30);
  } else {
    if (digits.isEmpty) return null;
    final parentDoc = digits.startsWith('91') && digits.length > 10
        ? digits
        : '91$digits';
    query = FirebaseFirestore.instance
        .collection('queries')
        .doc(parentDoc)
        .collection('userQueries')
        .orderBy('submitted_at', descending: true)
        .limit(30);
  }

  return query.snapshots().listen((snapshot) {
    if (!isActive()) return;
    for (final change in snapshot.docChanges) {
      final doc = change.doc;
      if (change.type == DocumentChangeType.removed) {
        queryProvider.removeQueryById(doc.id);
        continue;
      }
      final raw = doc.data();
      if (raw == null) continue;
      try {
        final map = Map<String, dynamic>.from(raw);
        map['id'] = doc.id;
        map['parentDocId'] ??= doc.reference.parent.parent?.id;
        final submittedRaw = map['submitted_at'] ?? map['submittedAt'];
        if (submittedRaw is Timestamp) {
          map['submitted_at'] = submittedRaw.millisecondsSinceEpoch ~/ 1000;
        } else if (submittedRaw is int) {
          map['submitted_at'] = submittedRaw;
        } else if (submittedRaw is String) {
          map['submitted_at'] = int.tryParse(submittedRaw) ?? 0;
        } else if (submittedRaw is Map &&
            submittedRaw.containsKey('_seconds')) {
          map['submitted_at'] = (submittedRaw['_seconds'] is int)
              ? submittedRaw['_seconds']
              : int.tryParse(submittedRaw['_seconds'].toString()) ?? 0;
        }

        final qm = QueryModel.fromJson(map);
        queryProvider.upsertQueryInCache(qm);
      } catch (_) {
        // Ignore malformed realtime query docs without breaking the stream.
      }
    }
  }, onError: (_) {});
}

class DarkCasedeskScreen extends StatefulWidget {
  const DarkCasedeskScreen({super.key});

  @override
  State<DarkCasedeskScreen> createState() => _DarkCasedeskScreenState();
}

class _DarkCasedeskScreenState extends State<DarkCasedeskScreen> {
  bool isMyCaseActive = true;
  bool isPendingActive = true; // secondary toggle

  late ScrollController _scrollController;
  bool _userScrolled = false;
  String? userRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _queriesSubscription;
  String? _role;
  String? _phone;
  bool isExpanded = false;
  String? _lastRole;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_scrollListener);
    fetchUserRole();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final newRole = context.watch<RealTimeRoleProvider>().role;
    _lastRole ??= newRole;

    if (newRole != null && newRole != _lastRole) {
      _lastRole = newRole;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final lower = newRole.trim().toLowerCase();
        if (lower == 'client') {
          context.pushReplacement(AppPathsForScreen.overviewCaseDeskPath);
        } else {
          _onRoleChanged(newRole);
        }
      });
    }
  }

  Future<void> _onRoleChanged(String newRole) async {
    if (!mounted) return;
    final provider = Provider.of<QueryProvider>(context, listen: false);

    _role = newRole;
    setState(() {
      userRole = newRole;
    });

    await _detachFirestoreListener();
    provider.clearAllCaches();

    _userScrolled = false;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    }

    final phone = await LocalStorageHelper.getString("userPhone");
    if (!mounted || phone == null || phone.trim().isEmpty) return;
    _phone = phone;

    await provider.fetchQueries(
      context: context,
      role: newRole,
      phone: phone,
      status: isPendingActive ? 'pending' : 'resolved',
      reset: true,
    );
    if (!mounted) return;

    if (isMyCaseActive) {
      _attachFirestoreListener(context, newRole, phone);
    }
  }

  Future<void> fetchUserRole() async {
    final role = await LocalStorageHelper.getString("userRole");
    final phone = await LocalStorageHelper.getString("userPhone");
    if (!mounted) return;

    _role = role;
    _phone = phone;
    setState(() {
      userRole = _role;
    });

    if (_role != null &&
        _role!.trim().isNotEmpty &&
        _phone != null &&
        _phone!.trim().isNotEmpty) {
      final provider = Provider.of<QueryProvider>(context, listen: false);
      provider.fetchQueries(
        context: context,
        role: _role!,
        phone: _phone!,
        status: isPendingActive ? 'pending' : 'resolved',
      );
      if (isMyCaseActive) {
        _attachFirestoreListener(context, _role!, _phone!);
      }
    }

    final lowerRole = (_role ?? '').trim().toLowerCase();
    if (_phone != null &&
        _phone!.trim().isNotEmpty &&
        lowerRole != 'admin' &&
        lowerRole != 'advocate') {
      final remarksProv = Provider.of<RemarksProvider>(context, listen: false);
      await remarksProv.fetchRemarks("", _phone!);
    }
  }

  void _attachFirestoreListener(
    BuildContext context,
    String role,
    String phone,
  ) {
    if (_queriesSubscription != null) return;
    final queryProvider = Provider.of<QueryProvider>(context, listen: false);
    _queriesSubscription = attachScopedQueriesListener(
      queryProvider: queryProvider,
      role: role,
      phone: phone,
      isActive: () => mounted && isMyCaseActive,
    );
  }

  Future<void> _detachFirestoreListener() async {
    await _queriesSubscription?.cancel();
    _queriesSubscription = null;
  }

  Future<void> _scrollListener() async {
    if (!mounted || !_scrollController.hasClients) return;
    final provider = Provider.of<QueryProvider>(context, listen: false);

    if (_scrollController.position.userScrollDirection !=
        ScrollDirection.idle) {
      _userScrolled = true;
    }

    final shouldTrigger =
        _userScrolled &&
        _scrollController.position.extentAfter < 300 &&
        provider.nextPageCursor != null &&
        !provider.isFetchingMore;

    if (shouldTrigger) {
      provider.isFetchingMore = true;
      try {
        final role = _role;
        final phone = _phone;
        if (role != null &&
            role.trim().isNotEmpty &&
            phone != null &&
            phone.trim().isNotEmpty) {
          await provider.fetchQueries(
            context: context,
            role: role,
            phone: phone,
            lastDocId: provider.nextPageCursor,
            append: true,
            status: isPendingActive ? 'pending' : 'resolved',
          );
        }
      } finally {
        provider.isFetchingMore = false;
      }
    }
  }

  Future<void> _onToggleMyCase(bool value) async {
    setState(() => isMyCaseActive = value);

    if (isMyCaseActive) {
      final role = _role;
      final phone = _phone;
      if (role != null && phone != null) {
        _attachFirestoreListener(context, role, phone);
      }
    } else {
      await _detachFirestoreListener();
    }
  }

  Future<void> _refreshQueries(QueryProvider provider) async {
    final role = _role ?? await LocalStorageHelper.getString("userRole");
    final phone = _phone ?? await LocalStorageHelper.getString("userPhone");
    if (!mounted || role == null || phone == null) return;
    await provider.fetchQueries(
      context: context,
      role: role,
      phone: phone,
      status: isPendingActive ? 'pending' : 'resolved',
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _detachFirestoreListener();
    super.dispose();
  }

  // @override
  // void initState() {
  //   super.initState();
  //   Future.microtask(() {
  //     final userInfoProvider = Provider.of<UserInfoProvider>(
  //       context,
  //       listen: false,
  //     );

  //     if (userInfoProvider.userInfo == null) {
  //       userInfoProvider.fetchUserInfo(context, true);
  //     }
  //     // Provider.of<UserInfoProvider>(
  //     //   context,
  //     //   listen: false,
  //     // ).fetchUserInfo(context, true);
  //   });
  // }
  Widget buildTimelineStep({
    required String remarks,
    required String dateTime,
    bool isFirst = false,
    bool isLast = false,
  }) {
    final double dotSize = 12;
    final double lineWidth = 2;
    final double segmentHeight = 6;
    final double segmentGap = 4;
    final int segmentCount = 4;

    List<Widget> buildBrokenLine() {
      return List.generate(segmentCount, (index) {
        return Container(
          width: lineWidth,
          height: segmentHeight,
          margin: EdgeInsets.only(top: segmentGap),
          color: Color(0xFF04C527),
        );
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // TOP ROW → DOT + REMARKS + DATE/TIME
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // DOT
            Container(
              width: dotSize,
              height: dotSize,
              decoration: const BoxDecoration(
                color: Color(0xFFF2CE63),
                shape: BoxShape.circle,
              ),
            ),

            const SizedBox(width: 10),

            // REMARKS + DATE/TIME TOGETHER
            Flexible(
              child: Row(
                children: [
                  // REMARKS (flexible)
                  Flexible(
                    child: Text(
                      remarks,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFFECE7DF),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // DATE + TIME (inline next to remarks)
                  Text(
                    dateTime,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF9A968F),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // BROKEN LINE UNDER DOT — CONNECTED PERFECTLY
        if (!isLast)
          Padding(
            padding: EdgeInsets.only(left: dotSize / 2 - lineWidth / 2),
            child: Column(children: buildBrokenLine()),
          ),
      ],
    );
  }

  Future<void> openCaseStatusSheet(BuildContext context) async {
    final size = MediaQuery.of(context).size;
    final phone = await LocalStorageHelper.getString("userPhone");
    if (!context.mounted) return;
    if (phone != null) {
      final remarksProv = Provider.of<RemarksProvider>(context, listen: false);
      // fetch latest; backend returns reversed list (newest first)
      await remarksProv.fetchRemarks("", phone);
    }
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final themeProvider = Provider.of<ThemeProvider>(context, listen: true);
        final isDark = themeProvider.isDarkMode;
        final p = HomePalette(isDark);

        return SizedBox(
          height: size.height * 0.80,
          width: size.width,
          child: Container(
            width: size.width,
            height: size.height * 0.80,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                /// TOP BAR 40px
                SizedBox(
                  height: 44,
                  width: size.width,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      /// Title
                      Text(
                        "Live Status",
                        style: GoogleFonts.outfit(
                          fontSize: size.width * 0.045,
                          fontWeight: FontWeight.w600,
                          color: p.accent,
                        ),
                      ),

                      /// Close arrow
                      Positioned(
                        right: 16,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: AnimatedRotation(
                            duration: const Duration(milliseconds: 200),
                            turns: 0.5,
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: p.textPrimary,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Consumer<RemarksProvider>(
                    builder: (context, remarksProv, _) {
                      // Loading skeleton: show shimmer-like placeholders while fetching
                      if (remarksProv.loading && remarksProv.remarks.isEmpty) {
                        return Column(
                          children: List.generate(
                            3,
                            (_) => Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8.0,
                              ),
                              child: Container(
                                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade800.withValues(
                                    alpha: 0.3,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      // Error / no data cases
                      if (remarksProv.errorMessage != null &&
                          remarksProv.remarks.isEmpty) {
                        return Column(
                          children: [
                            SizedBox(height: 24),
                            Text(
                              remarksProv.errorMessage!,
                              style: GoogleFonts.outfit(
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () async {
                                final phone =
                                    await LocalStorageHelper.getString(
                                      "userPhone",
                                    );
                                if (phone != null) {
                                  await remarksProv.fetchRemarks("", phone);
                                }
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text("Retry"),
                            ),
                          ],
                        );
                      }

                      if (remarksProv.remarks.isEmpty) {
                        // show no case found
                        return Column(
                          children: [
                            SizedBox(height: 24),
                            Text(
                              "Pending",
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () async {
                                final phone =
                                    await LocalStorageHelper.getString(
                                      "userPhone",
                                    );
                                if (phone != null) {
                                  await remarksProv.fetchRemarks("", phone);
                                }
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text("Refresh"),
                            ),
                          ],
                        );
                      }

                      // If we have data use RefreshIndicator + ListView
                      return SizedBox(
                        height:
                            size.height * 0.60, // allow sheet to scroll inside
                        child: RefreshIndicator(
                          onRefresh: () async {
                            final phone = await LocalStorageHelper.getString(
                              "userPhone",
                            );
                            if (phone != null) {
                              await remarksProv.fetchRemarks("", phone);
                            }
                          },
                          child: ListView.separated(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: remarksProv.remarks.length,
                            itemBuilder: (context, idx) {
                              final remarkItem = remarksProv.remarks[idx];
                              // provider already has reversed list (newest first)
                              final isLast =
                                  idx == remarksProv.remarks.length - 1;
                              return buildTimelineStep(
                                remarks: remarkItem.remarks,
                                dateTime: formatTimestamp(remarkItem.createdAt),
                                isFirst: idx == 0,
                                isLast: isLast,
                              );
                            },
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                          ),
                        ),
                      );
                    },
                  ),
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
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    const scaleFactor = 0.85;

    final navHeight = (screenWidth * 0.18).clamp(56.0, 84.0);
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final contentBottomPadding =
        navHeight + (bottomInset > 0 ? bottomInset * 0.6 : 0.0) + 12.0;
    final liveRole = context.watch<RealTimeRoleProvider>().role;
    final effectiveRole = (liveRole ?? userRole ?? _role)?.trim();
    final isStaffRole =
        effectiveRole?.toLowerCase() == 'admin' ||
        effectiveRole?.toLowerCase() == 'advocate';
    final remarksProv = context.watch<RemarksProvider>();
    Widget liveStatusContent;

    if (remarksProv.loading) {
      liveStatusContent = const SizedBox(
        width: 120,
        height: 16,
        child: LinearProgressIndicator(
          minHeight: 12,
          color: Color(0xFFF2CE63),
          backgroundColor: Colors.white24,
        ),
      );
    } else if (remarksProv.errorMessage != null) {
      liveStatusContent = Text(
        "Error",
        style: GoogleFonts.outfit(
          fontSize: screenWidth * 0.045,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      );
    } else if (remarksProv.remarks.isEmpty) {
      liveStatusContent = Text(
        "Pending",
        style: GoogleFonts.outfit(
          fontSize: screenWidth * 0.045,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      );
    } else {
      final latest = remarksProv.remarks.first;
      liveStatusContent = Text(
        latest.remarks,
        style: GoogleFonts.outfit(
          fontSize: screenWidth * 0.045,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xFF121417),
        extendBodyBehindAppBar: true,
        body: Consumer<UserInfoProvider>(
          builder: (context, provider, _) {
            return Stack(
              children: [
                Positioned.fill(
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Bar
                        Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFF121417),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFF292D34)),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: screenHeight * 0.012 * scaleFactor,
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                padding: EdgeInsets.zero,
                                icon: Image.asset(
                                  AppAssets.backArrowIcon,
                                  width: screenWidth * 0.06,
                                  height: screenWidth * 0.06,
                                  fit: BoxFit.contain,
                                  color: const Color(0xFFECE7DF),
                                ),
                                onPressed: () => AppNavigation.goBack(context),
                                splashRadius: 24,
                              ),
                              Text(
                                "My Casedesk",
                                style: GoogleFonts.outfit(
                                  fontSize: screenWidth * 0.062 * scaleFactor,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFECE7DF),
                                ),
                              ),
                              const Spacer(),

                              if (!isStaffRole)
                                SizedBox(
                                  width: screenWidth * 0.35 * scaleFactor,
                                  height: screenHeight * 0.05 * scaleFactor,
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      final result = await context.pushNamed(
                                        AppScreenNames.raiseQuery,
                                      );
                                      if (!context.mounted) return;
                                      if (result == true) {
                                        final queryProv =
                                            Provider.of<QueryProvider>(
                                              context,
                                              listen: false,
                                            );
                                        final role =
                                            await LocalStorageHelper.getString(
                                              "userRole",
                                            );
                                        final phone =
                                            await LocalStorageHelper.getString(
                                              "userPhone",
                                            );
                                        if (!context.mounted) return;
                                        if (role != null && phone != null) {
                                          await queryProv.fetchQueries(
                                            context: context,
                                            role: role,
                                            phone: phone,
                                            status: isPendingActive
                                                ? 'pending'
                                                : 'resolved',
                                            reset: true,
                                          );
                                        }
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                      backgroundColor: const Color(0xFFF2CE63),
                                      foregroundColor: const Color(0xFF121417),
                                      elevation: 0,
                                    ),
                                    child: Text(
                                      "Ask Query",
                                      style: GoogleFonts.outfit(
                                        fontSize: 14 * scaleFactor,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF121417),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!isStaffRole)
                          SizedBox(height: screenHeight * 0.025 * scaleFactor),
                        if (!isStaffRole)
                          // Primary Toggle bar (My Case / Bank Details)
                          Center(
                            child: Container(
                              width: screenWidth * 0.8 * scaleFactor,
                              height: screenHeight * 0.06 * scaleFactor,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                color: const Color(0xFF1B1E23),
                                border: Border.all(
                                  color: const Color(0xFF2A2E35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _onToggleMyCase(true),
                                      child: Container(
                                        margin: EdgeInsets.all(
                                          screenWidth * 0.01 * scaleFactor,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMyCaseActive
                                              ? const Color(0xFFF2CE63)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          "My Case",
                                          style: GoogleFonts.outfit(
                                            fontSize:
                                                screenWidth *
                                                0.04 *
                                                scaleFactor,
                                            fontWeight: FontWeight.w600,
                                            color: isMyCaseActive
                                                ? const Color(0xFF121417)
                                                : const Color(0xFFB9B4AC),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        _onToggleMyCase(false);

                                        if (provider.userInfo != null) return;
                                        provider.fetchUserInfo(context, true);
                                      },
                                      child: Container(
                                        margin: EdgeInsets.all(
                                          screenWidth * 0.01 * scaleFactor,
                                        ),
                                        decoration: BoxDecoration(
                                          color: !isMyCaseActive
                                              ? const Color(0xFFF2CE63)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          "Bank Details",
                                          style: GoogleFonts.outfit(
                                            fontSize:
                                                screenWidth *
                                                0.04 *
                                                scaleFactor,
                                            fontWeight: FontWeight.w600,
                                            color: !isMyCaseActive
                                                ? const Color(0xFF121417)
                                                : const Color(0xFFB9B4AC),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!isStaffRole) ...[
                          SizedBox(height: screenHeight * 0.025 * scaleFactor),

                          GestureDetector(
                            onTap: () async {
                              setState(() => isExpanded = true);
                              await openCaseStatusSheet(context);
                              if (!mounted) return;
                              setState(() => isExpanded = false);
                            },
                            child: Container(
                              width: double.infinity,
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: const BoxDecoration(
                                color: Color(0xFF1B1E23),
                                border: Border.symmetric(
                                  horizontal: BorderSide(
                                    color: Color(0xFF2A2E35),
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Text(
                                          "Live Status: ",
                                          style: GoogleFonts.outfit(
                                            fontSize: screenWidth * 0.042,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFFF2CE63),
                                          ),
                                        ),
                                        Expanded(child: liveStatusContent),
                                      ],
                                    ),
                                  ),
                                  AnimatedRotation(
                                    duration: const Duration(milliseconds: 250),
                                    turns: isExpanded ? 0.5 : 0,
                                    child: const Icon(
                                      Icons.keyboard_arrow_down,
                                      color: Color(0xFFECE7DF),
                                      size: 26,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        SizedBox(height: screenHeight * 0.025 * scaleFactor),

                        // Secondary toggle row (Pending / Resolved) only for My Case
                        if (isMyCaseActive)
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.15 * scaleFactor,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Pending
                                GestureDetector(
                                  onTap: () async {
                                    if (isPendingActive) return;
                                    setState(() => isPendingActive = true);

                                    if (_scrollController.hasClients) {
                                      _scrollController.jumpTo(0);
                                    } else {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (mounted &&
                                                _scrollController.hasClients) {
                                              _scrollController.jumpTo(0);
                                            }
                                          });
                                    }
                                    _userScrolled = false;

                                    final queryProv =
                                        Provider.of<QueryProvider>(
                                          context,
                                          listen: false,
                                        );
                                    final role =
                                        await LocalStorageHelper.getString(
                                          "userRole",
                                        );
                                    final phone =
                                        await LocalStorageHelper.getString(
                                          "userPhone",
                                        );
                                    if (!context.mounted) return;
                                    if (role != null && phone != null) {
                                      await queryProv.fetchQueries(
                                        context: context,
                                        role: role,
                                        phone: phone,
                                        status: 'pending',
                                      );
                                    }
                                  },
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.only(
                                          left:
                                              screenWidth * 0.02 * scaleFactor,
                                        ),
                                        child: Text(
                                          "Pending",
                                          style: GoogleFonts.outfit(
                                            fontSize:
                                                screenWidth *
                                                0.04 *
                                                scaleFactor,
                                            fontWeight: isPendingActive
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: isPendingActive
                                                ? const Color(0xFFF2CE63)
                                                : const Color(0xFF9A968F),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: 6 * scaleFactor),
                                      Padding(
                                        padding: EdgeInsets.only(
                                          left:
                                              screenWidth * 0.03 * scaleFactor,
                                        ),
                                        child: Container(
                                          width:
                                              screenWidth * 0.15 * scaleFactor,
                                          height: 2.5 * scaleFactor,
                                          color: isPendingActive
                                              ? const Color(0xFFF2CE63)
                                              : Colors.transparent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Resolved
                                GestureDetector(
                                  onTap: () async {
                                    if (!isPendingActive) return;
                                    setState(() => isPendingActive = false);

                                    if (_scrollController.hasClients) {
                                      _scrollController.jumpTo(0);
                                    } else {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (mounted &&
                                                _scrollController.hasClients) {
                                              _scrollController.jumpTo(0);
                                            }
                                          });
                                    }
                                    _userScrolled = false;

                                    final queryProv =
                                        Provider.of<QueryProvider>(
                                          context,
                                          listen: false,
                                        );
                                    final role =
                                        await LocalStorageHelper.getString(
                                          "userRole",
                                        );
                                    final phone =
                                        await LocalStorageHelper.getString(
                                          "userPhone",
                                        );
                                    if (!context.mounted) return;
                                    if (role != null && phone != null) {
                                      await queryProv.fetchQueries(
                                        context: context,
                                        role: role,
                                        phone: phone,
                                        status: 'resolved',
                                      );
                                    }
                                  },
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.only(
                                          right:
                                              screenWidth * 0.02 * scaleFactor,
                                        ),
                                        child: Text(
                                          "Resolved",
                                          style: GoogleFonts.outfit(
                                            fontSize:
                                                screenWidth *
                                                0.04 *
                                                scaleFactor,
                                            fontWeight: !isPendingActive
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: !isPendingActive
                                                ? const Color(0xFFF2CE63)
                                                : const Color(0xFF9A968F),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: 6 * scaleFactor),
                                      Padding(
                                        padding: EdgeInsets.only(
                                          right:
                                              screenWidth * 0.01 * scaleFactor,
                                        ),
                                        child: Container(
                                          width:
                                              screenWidth * 0.15 * scaleFactor,
                                          height: 2.5 * scaleFactor,
                                          color: !isPendingActive
                                              ? const Color(0xFFF2CE63)
                                              : Colors.transparent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                        SizedBox(height: screenHeight * 0.03 * scaleFactor),

                        // Content Section - scrollable
                        Expanded(
                          child: isMyCaseActive
                              ? Consumer<QueryProvider>(
                                  builder: (context, queryProv, _) {
                                    if (queryProv.isLoading) {
                                      return ListView.builder(
                                        padding:
                                            EdgeInsets.symmetric(
                                              horizontal:
                                                  screenWidth *
                                                  0.04 *
                                                  scaleFactor,
                                              vertical:
                                                  screenHeight *
                                                  0.015 *
                                                  scaleFactor,
                                            ).copyWith(
                                              bottom: contentBottomPadding,
                                            ),
                                        itemCount: 3,
                                        itemBuilder: (context, index) =>
                                            Padding(
                                              padding: EdgeInsets.only(
                                                bottom:
                                                    screenHeight *
                                                    0.02 *
                                                    scaleFactor,
                                              ),
                                              child: const ShimmerBankCard(),
                                            ),
                                      );
                                    }

                                    final activeQueries =
                                        List<QueryModel>.from(queryProv.queries)
                                          ..sort(
                                            (a, b) => b.submittedAt.compareTo(
                                              a.submittedAt,
                                            ),
                                          );

                                    if (activeQueries.isEmpty) {
                                      return RefreshIndicator(
                                        color: const Color(0xFFF2CE63),
                                        backgroundColor: const Color(
                                          0xFF1B1E23,
                                        ),
                                        onRefresh: () =>
                                            _refreshQueries(queryProv),
                                        child: ListView(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          padding: EdgeInsets.only(
                                            top: screenHeight * 0.18,
                                            left: 24,
                                            right: 24,
                                            bottom: contentBottomPadding,
                                          ),
                                          children: [
                                            Center(
                                              child: Column(
                                                children: [
                                                  Text(
                                                    queryProv.errorMessage ??
                                                        "No queries found",
                                                    textAlign: TextAlign.center,
                                                    style: GoogleFonts.outfit(
                                                      fontSize:
                                                          screenWidth *
                                                          0.045 *
                                                          scaleFactor,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  if (queryProv.errorMessage !=
                                                      null) ...[
                                                    const SizedBox(height: 12),
                                                    ElevatedButton.icon(
                                                      onPressed: () =>
                                                          _refreshQueries(
                                                            queryProv,
                                                          ),
                                                      icon: const Icon(
                                                        Icons.refresh,
                                                      ),
                                                      label: const Text(
                                                        "Retry",
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }

                                    final hasMoreData =
                                        queryProv.nextPageCursor != null;
                                    return RefreshIndicator(
                                      color: const Color(0xFFF2CE63),
                                      backgroundColor: const Color(0xFF1B1E23),
                                      onRefresh: () =>
                                          _refreshQueries(queryProv),
                                      child: ListView.builder(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        controller: _scrollController,
                                        padding:
                                            EdgeInsets.symmetric(
                                              horizontal:
                                                  screenWidth *
                                                  0.04 *
                                                  scaleFactor,
                                              vertical:
                                                  screenHeight *
                                                  0.015 *
                                                  scaleFactor,
                                            ).copyWith(
                                              bottom: contentBottomPadding,
                                            ),
                                        itemCount: hasMoreData
                                            ? activeQueries.length + 1
                                            : activeQueries.length,
                                        itemBuilder: (context, index) {
                                          if (index < activeQueries.length) {
                                            final query = activeQueries[index];
                                            return Padding(
                                              padding: EdgeInsets.only(
                                                bottom:
                                                    screenHeight *
                                                    0.02 *
                                                    scaleFactor,
                                              ),
                                              child: QueryCard(
                                                key: ValueKey(query.id),
                                                query: query,
                                                userRole: effectiveRole,
                                                isDark: true,
                                              ),
                                            );
                                          } else {
                                            return queryProv.isFetchingMore
                                                ? Padding(
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                          vertical:
                                                              screenHeight *
                                                              0.02 *
                                                              scaleFactor,
                                                        ),
                                                    child: const Center(
                                                      child:
                                                          CircularProgressIndicator(
                                                            color: Color(
                                                              0xFFF2CE63,
                                                            ),
                                                          ),
                                                    ),
                                                  )
                                                : const SizedBox.shrink();
                                          }
                                        },
                                      ),
                                    );
                                  },
                                )
                              : RefreshIndicator(
                                  onRefresh: () async {
                                    await provider.fetchUserInfo(context, true);
                                  },
                                  child: provider.isLoading
                                      ? ListView.builder(
                                          padding:
                                              EdgeInsets.symmetric(
                                                horizontal:
                                                    screenWidth *
                                                    0.04 *
                                                    scaleFactor,
                                                vertical:
                                                    screenHeight *
                                                    0.015 *
                                                    scaleFactor,
                                              ).copyWith(
                                                bottom: contentBottomPadding,
                                              ),
                                          itemCount: 3,
                                          itemBuilder: (context, index) =>
                                              Padding(
                                                padding: EdgeInsets.only(
                                                  bottom:
                                                      screenHeight *
                                                      0.02 *
                                                      scaleFactor,
                                                ),
                                                child: const ShimmerBankCard(),
                                              ),
                                        )
                                      : (provider.userInfo == null ||
                                            provider.userInfo!.banks.isEmpty)
                                      ? ListView(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          children: [
                                            SizedBox(
                                              height: screenHeight * 0.3,
                                            ),
                                            Center(
                                              child: Column(
                                                children: [
                                                  const Icon(
                                                    Icons.wifi_off,
                                                    color: Colors.grey,
                                                    size: 60,
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    provider.error ??
                                                        "No bank details found.",
                                                    style: const TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  ElevatedButton.icon(
                                                    onPressed: () async {
                                                      await provider
                                                          .fetchUserInfo(
                                                            context,
                                                            true,
                                                          );
                                                    },
                                                    icon: const Icon(
                                                      Icons.refresh,
                                                    ),
                                                    label: const Text("Retry"),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        )
                                      : Builder(
                                          builder: (_) {
                                            final banks =
                                                provider.userInfo?.banks ??
                                                const [];
                                            return ListView.builder(
                                              padding:
                                                  EdgeInsets.symmetric(
                                                    horizontal:
                                                        screenWidth *
                                                        0.04 *
                                                        scaleFactor,
                                                    vertical:
                                                        screenHeight *
                                                        0.015 *
                                                        scaleFactor,
                                                  ).copyWith(
                                                    bottom:
                                                        contentBottomPadding,
                                                  ),
                                              itemCount: banks.length,
                                              itemBuilder: (context, index) {
                                                final bank = banks[index];
                                                return Padding(
                                                  padding: EdgeInsets.only(
                                                    bottom:
                                                        screenHeight *
                                                        0.02 *
                                                        scaleFactor,
                                                  ),
                                                  child: BankCard(
                                                    bankName: bank.bankName,
                                                    accountNumber:
                                                        bank.accountNumber,
                                                    type: bank.loanType,
                                                    typeColor:
                                                        bank.loanType ==
                                                            "Credit Card"
                                                        ? const Color(
                                                            0xFF337EFF,
                                                          )
                                                        : const Color(
                                                            0xFF008C38,
                                                          ),
                                                    amount: bank.loanAmount,
                                                    amountColor: const Color(
                                                      0xFFFF5858,
                                                    ),
                                                    settled: bank.settled,
                                                  ),
                                                );
                                              },
                                            );
                                          },
                                        ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: CustomBottomNav(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// Reusable Bank Card widget
class BankCard extends StatelessWidget {
  final String bankName;
  final String accountNumber;
  final String type;
  final Color typeColor;
  final String amount;
  final Color amountColor;
  final bool settled;
  final bool isLight;

  const BankCard({
    super.key,
    required this.bankName,
    required this.accountNumber,
    required this.type,
    required this.typeColor,
    required this.amount,
    required this.amountColor,
    required this.settled,
    this.isLight = false,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    const scaleFactor = 0.85;
    final p = HomePalette(!isLight);

    // Fixed width for left labels so right values start at same position
    final leftColumnWidth = screenWidth * 0.45;

    return Stack(
      children: [
        /// Main Card
        Container(
          decoration: p.card(radius: 16),
          padding: EdgeInsets.fromLTRB(
            screenWidth * 0.05 * scaleFactor,
            settled
                ? screenHeight * 0.055 * scaleFactor
                : screenHeight * 0.025 * scaleFactor,
            screenWidth * 0.05 * scaleFactor,
            screenHeight * 0.025 * scaleFactor,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bankRow(
                "Bank Name",
                bankName,
                leftColumnWidth,
                p.textPrimary,
                p.textMuted,
              ),
              _bankRow(
                "Account Number",
                accountNumber,
                leftColumnWidth,
                p.textPrimary,
                p.textMuted,
              ),
              _bankRow("Type", type, leftColumnWidth, typeColor, p.textMuted),
              _bankRow(
                "Amount",
                "₹${amount.trim().replaceFirst(RegExp(r'^(₹|Rs\.?|\$)\s*', caseSensitive: false), '')}",
                leftColumnWidth,
                isLight ? const Color(0xFFD94A4A) : amountColor,
                p.textMuted,
              ),
            ],
          ),
        ),

        /// Settled Chip (Top Right)
        if (settled)
          Positioned(
            top: screenHeight * 0.015,
            right: screenWidth * 0.04,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.03,
                vertical: screenHeight * 0.005,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF04C527).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(screenWidth * 0.035),
                border: Border.all(color: const Color(0xFF04C527), width: 1),
              ),
              child: Text(
                'Settled',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF04C527),
                  fontSize: screenWidth * 0.032,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Row with fixed left width so right value always starts at same position
  Widget _bankRow(
    String label,
    String value,
    double leftWidth,
    Color valueColor,
    Color labelColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: leftWidth,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: labelColor,
                fontWeight: FontWeight.w400,
                fontSize: 15,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: GoogleFonts.outfit(
                color: valueColor,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Gradient Border Shape
class GradientBoxBorder extends ShapeBorder {
  final Gradient gradient;
  final double width;
  final BorderRadius borderRadius;

  const GradientBoxBorder({
    required this.gradient,
    this.width = 2.0,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  ShapeBorder scale(double t) {
    return GradientBoxBorder(
      gradient: gradient,
      width: width * t,
      borderRadius: borderRadius * t,
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRRect(borderRadius.toRRect(rect).deflate(width));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRRect(borderRadius.toRRect(rect));
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

    final rrect = (borderRadius ?? this.borderRadius)
        .toRRect(rect)
        .deflate(width / 2);
    canvas.drawRRect(rrect, paint);
  }
}

class QueryCard extends StatefulWidget {
  final QueryModel query;
  final String? userRole;
  final VoidCallback? onSolve;
  final bool isDark;

  const QueryCard({
    super.key,
    required this.query,
    this.onSolve,
    this.userRole,
    this.isDark = false,
  });

  @override
  State<QueryCard> createState() => _QueryCardState();
}

class _QueryCardState extends State<QueryCard> {
  bool _isExpanded = false;
  bool isEditingRemarks = false;
  bool isSavingRemarks = false;
  bool _isOpeningResolveSheet = false;
  String? localRemarks;
  late TextEditingController remarksController;
  late QueryRemarksProvider remarksProvider;

  @override
  void initState() {
    super.initState();
    localRemarks = widget.query.remarks;
    remarksController = TextEditingController(text: widget.query.remarks ?? "");
    remarksProvider = context.read<QueryRemarksProvider>();
  }

  @override
  void didUpdateWidget(covariant QueryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query.id != widget.query.id) {
      _isExpanded = false;
      isEditingRemarks = false;
      localRemarks = widget.query.remarks;
      remarksController.text = widget.query.remarks ?? "";
    } else if (!isEditingRemarks &&
        oldWidget.query.remarks != widget.query.remarks) {
      localRemarks = widget.query.remarks;
      remarksController.text = widget.query.remarks ?? "";
    }
  }

  @override
  void dispose() {
    remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = widget.query;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    const scaleFactor = 0.85;
    final submittedDate = _safeDateTimeFromEpoch(query.submittedAt);
    final formattedDate = DateFormat(
      "dd MMM yyyy, h:mm a",
    ).format(submittedDate);

    final isClient = widget.userRole?.toLowerCase() == "client";

    DateTime timestamp;
    if (isClient &&
        query.status.toLowerCase() == "resolved" &&
        query.resolvedAt != null &&
        query.resolvedAt! > 0) {
      timestamp = _safeDateTimeFromEpoch(query.resolvedAt!);
    } else {
      timestamp = submittedDate;
    }

    // Calculate day label safely across month/year boundaries
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final tsDay = DateTime(timestamp.year, timestamp.month, timestamp.day);
    String dayLabel;
    if (tsDay == today) {
      dayLabel = "Today";
    } else if (tsDay == yesterday) {
      dayLabel = "Yesterday";
    } else {
      dayLabel =
          "${timestamp.day.toString().padLeft(2, '0')}-"
          "${timestamp.month.toString().padLeft(2, '0')}-"
          "${timestamp.year}";
    }

    // Format 12-hour time with AM/PM
    final hour12 = timestamp.hour % 12 == 0 ? 12 : timestamp.hour % 12;
    final minute = timestamp.minute.toString().padLeft(2, '0');
    final amPm = timestamp.hour >= 12 ? "PM" : "AM";
    final timeText = "$hour12:$minute $amPm";

    // Combine into final timestamp text
    final timestampText = isClient && query.status.toLowerCase() == "resolved"
        ? "Last Update · $dayLabel, $timeText"
        : "Submitted · $dayLabel, $timeText";
    const int previewLimit = 80;
    final queryText = isClient ? query.clientDisplayText : query.query;
    final isLongText = queryText.length > previewLimit;
    final displayedText = _isExpanded || !isLongText
        ? queryText
        : "${queryText.substring(0, previewLimit)}...";

    final isDarkTheme =
        widget.isDark || Theme.of(context).brightness == Brightness.dark;
    final p = HomePalette(isDarkTheme);

    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: screenHeight * 0.01 * scaleFactor),
      decoration: p.card(radius: 16),
      padding: EdgeInsets.all(screenWidth * 0.04 * scaleFactor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// --- Top Row: Avatar + Username + Status ---
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (isClient) ...[
                // Dot
                Container(
                  width: screenWidth * 0.026,
                  height: screenWidth * 0.026,
                  decoration: BoxDecoration(
                    color: query.status == "resolved"
                        ? const Color(0xFF04C527)
                        : const Color(0xFFD94A4A),
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: screenWidth * 0.025 * scaleFactor),
                // Active Query Text
                Expanded(
                  child: Text(
                    query.status == "resolved"
                        ? "Query Resolved"
                        : "Active Query",
                    style: GoogleFonts.outfit(
                      color: p.textPrimary,
                      fontSize: 18 * scaleFactor,
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                    ),
                  ),
                ),
                // Timestamp Top-Right
                Text(
                  timestampText,
                  style: GoogleFonts.outfit(
                    color: p.textMuted,
                    fontSize: 12 * scaleFactor,
                    fontWeight: FontWeight.w400,
                    height: 1.0,
                  ),
                  textAlign: TextAlign.right,
                ),
              ] else ...[
                CircleAvatar(
                  radius: 20 * scaleFactor,
                  backgroundColor: p.pillBg,
                  child: Icon(
                    Icons.person,
                    color: p.accent,
                    size: 22 * scaleFactor,
                  ),
                ),

                SizedBox(width: screenWidth * 0.03 * scaleFactor),

                /// Name + Phone (Expandable)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        query.postedBy,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: screenWidth * 0.04 * scaleFactor,
                          color: p.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      if (query.phone != null && query.phone!.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: screenHeight * 0.003),
                          child: Text(
                            query.phone!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.033 * scaleFactor,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      if (query.primaryAllocAdv != null)
                        Padding(
                          padding: EdgeInsets.only(top: screenHeight * 0.003),
                          child: Text(
                            "Primary Adv: ${(query.primaryAllocAdv!.isEmpty) ? "N/A" : query.primaryAllocAdv}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.034 * scaleFactor,
                              color: p.textMuted,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                SizedBox(width: screenWidth * 0.02 * scaleFactor),

                /// Status Badge
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.03 * scaleFactor,
                    vertical: screenHeight * 0.005 * scaleFactor,
                  ),
                  decoration: BoxDecoration(
                    color: query.status == "pending"
                        ? p.pillBg
                        : const Color(0xFF04C527).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: query.status == "pending"
                          ? p.goldHighlight
                          : const Color(0xFF04C527),
                    ),
                  ),
                  child: Text(
                    query.status.toUpperCase(),
                    style: GoogleFonts.outfit(
                      fontSize: screenWidth * 0.03 * scaleFactor,
                      color: query.status == "pending"
                          ? p.accent
                          : const Color(0xFF04C527),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: screenHeight * 0.015 * scaleFactor),

          /// --- Query Content ---
          Text(
            displayedText,
            style: GoogleFonts.outfit(
              fontSize: screenWidth * 0.044 * scaleFactor,
              color: p.textPrimary,
              fontWeight: FontWeight.w400,
              height: 1.35,
            ),
          ),

          if (isLongText)
            GestureDetector(
              onTap: () => setState(() => _isExpanded = !_isExpanded),
              child: Padding(
                padding: EdgeInsets.only(
                  top: screenHeight * 0.005 * scaleFactor,
                ),
                child: Text(
                  _isExpanded ? "Show less" : "Read more",
                  style: GoogleFonts.outfit(
                    fontSize: screenWidth * 0.035 * scaleFactor,
                    color: p.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

          SizedBox(height: screenHeight * 0.016 * scaleFactor),
          if (isClient) ...[
            if (isClient && query.status.toLowerCase() == "resolved")
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(top: screenHeight * 0.01 * scaleFactor),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border, width: 1),
                ),
                padding: EdgeInsets.all(screenWidth * 0.035 * scaleFactor),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (query.remarks != null && query.remarks!.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8 * scaleFactor,
                            vertical: 4 * scaleFactor,
                          ),
                          margin: EdgeInsets.only(
                            bottom: screenHeight * 0.008 * scaleFactor,
                          ),
                          decoration: BoxDecoration(
                            color: p.pillBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            "Expert Remark",
                            style: GoogleFonts.outfit(
                              color: p.accent,
                              fontSize: 13 * scaleFactor,
                              fontWeight: FontWeight.w600,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    if (query.remarks != null && query.remarks!.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: screenHeight * 0.008 * scaleFactor,
                        ),
                        child: Text(
                          query.remarks!,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5 * scaleFactor,
                            fontWeight: FontWeight.w500,
                            color: p.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    Text(
                      "Resolved By",
                      style: GoogleFonts.outfit(
                        fontSize: 13 * scaleFactor,
                        fontWeight: FontWeight.w500,
                        color: p.textMuted,
                        height: 1.0,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.005 * scaleFactor),
                    Text(
                      query.resolvedBy?.name ?? "Unknown",
                      style: GoogleFonts.outfit(
                        fontSize: 15 * scaleFactor,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            // --- Resolved By Card ---
            if (query.resolvedBy != null)
              Container(
                margin: EdgeInsets.only(
                  top: screenHeight * 0.012 * scaleFactor,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                padding: EdgeInsets.all(screenWidth * 0.035 * scaleFactor),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Resolved By",
                      style: GoogleFonts.outfit(
                        fontSize: screenWidth * 0.035 * scaleFactor,
                        fontWeight: FontWeight.w600,
                        color: p.textMuted,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.006 * scaleFactor),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            query.resolvedBy?.name ??
                                (query.resolvedBy?.phone ?? 'Unknown'),
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.036 * scaleFactor,
                              fontWeight: FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.03 * scaleFactor,
                            vertical: screenHeight * 0.004 * scaleFactor,
                          ),
                          decoration: BoxDecoration(
                            color: p.pillBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            query.resolvedBy?.role ?? 'Unknown',
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.032 * scaleFactor,
                              color: p.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (query.resolvedBy?.phone != null &&
                        query.resolvedBy!.phone!.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(
                          top: screenHeight * 0.004 * scaleFactor,
                        ),
                        child: Text(
                          query.resolvedBy!.phone!,
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.032 * scaleFactor,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (query.remarks != null)
              // --- Remarks Card ---
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(
                  top: screenHeight * 0.012 * scaleFactor,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                padding: EdgeInsets.all(screenWidth * 0.035 * scaleFactor),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Remarks",
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.035 * scaleFactor,
                            fontWeight: FontWeight.w600,
                            color: p.textMuted,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            isEditingRemarks ? Icons.close : Icons.edit,
                            color: p.textSecondary,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              if (isEditingRemarks) {
                                remarksController.text = query.remarks ?? "";
                              }
                              isEditingRemarks = !isEditingRemarks;
                            });
                          },
                        ),
                      ],
                    ),
                    isEditingRemarks
                        ? Column(
                            children: [
                              TextField(
                                controller: remarksController,
                                maxLines: 4,
                                textInputAction: TextInputAction.done,
                                style: GoogleFonts.outfit(
                                  color: p.textPrimary,
                                  fontSize: screenWidth * 0.034 * scaleFactor,
                                ),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: p.surface,
                                  hintText: "Edit remarks...",
                                  hintStyle: GoogleFonts.outfit(
                                    color: p.textMuted,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: p.goldHighlight,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        remarksController.text =
                                            query.remarks ?? "";
                                        isEditingRemarks = false;
                                      });
                                    },
                                    child: Text(
                                      "Cancel",
                                      style: GoogleFonts.outfit(
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: isSavingRemarks
                                        ? null
                                        : () async {
                                            final newRemarks = remarksController
                                                .text
                                                .trim();

                                            if (newRemarks.isEmpty) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    "Remarks cannot be empty",
                                                  ),
                                                ),
                                              );
                                              return;
                                            }

                                            if (newRemarks ==
                                                (localRemarks ?? "")) {
                                              setState(() {
                                                isEditingRemarks = false;
                                              });
                                              return;
                                            }
                                            setState(() {
                                              isSavingRemarks = true;
                                            });
                                            try {
                                              final fetchedRole =
                                                  await getUserRole();
                                              final role =
                                                  (fetchedRole ?? '')
                                                      .trim()
                                                      .isNotEmpty
                                                  ? fetchedRole!.trim()
                                                  : (widget.userRole ?? '');
                                              final success =
                                                  await remarksProvider
                                                      .updateRemarks(
                                                        queryId: query.id,
                                                        parentDocId:
                                                            query.parentDocId,
                                                        remarks: newRemarks,
                                                        operatorRole: role,
                                                      );
                                              if (!context.mounted) return;
                                              if (success) {
                                                setState(() {
                                                  localRemarks = newRemarks;
                                                  isEditingRemarks = false;
                                                });

                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      "Remarks updated successfully",
                                                    ),
                                                  ),
                                                );
                                              } else {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      remarksProvider
                                                              .errorMessage ??
                                                          "Failed to update remarks",
                                                    ),
                                                  ),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() {
                                                  isSavingRemarks = false;
                                                });
                                              } else {
                                                isSavingRemarks = false;
                                              }
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: p.primaryButtonBg,
                                      foregroundColor: p.primaryButtonInk,
                                      elevation: 0,
                                    ),
                                    child: isSavingRemarks
                                        ? SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: p.primaryButtonInk,
                                            ),
                                          )
                                        : Text(
                                            "Save",
                                            style: GoogleFonts.outfit(
                                              color: p.primaryButtonInk,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Text(
                            localRemarks ?? "",
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.035 * scaleFactor,
                              color: p.textSecondary,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                  ],
                ),
              ),
          ],

          SizedBox(height: screenHeight * 0.016 * scaleFactor),

          /// --- Bottom Row: Date + Solve Button ---
          if (!isClient) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formattedDate,
                  style: GoogleFonts.outfit(
                    fontSize: screenWidth * 0.032 * scaleFactor,
                    color: p.textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),

                if (query.status == "pending" && widget.userRole != null)
                  if (widget.userRole?.toLowerCase() == "admin" ||
                      widget.userRole?.toLowerCase() == "advocate")
                    GestureDetector(
                      onTap: _isOpeningResolveSheet
                          ? null
                          : () async {
                              _isOpeningResolveSheet = true;
                              try {
                                await openResolveQueryBottomSheet(
                                  context,
                                  query,
                                );
                              } finally {
                                _isOpeningResolveSheet = false;
                              }
                            },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.05 * scaleFactor,
                          vertical: screenHeight * 0.01 * scaleFactor,
                        ),
                        decoration: BoxDecoration(
                          color: p.primaryButtonBg,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Text(
                          "Solve Query",
                          style: GoogleFonts.outfit(
                            color: p.primaryButtonInk,
                            fontWeight: FontWeight.w600,
                            fontSize: screenWidth * 0.035 * scaleFactor,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// Gradient Border Container for BottomSheet
class GradientBorderContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double borderWidth;
  final Gradient gradient;

  const GradientBorderContainer({
    super.key,
    required this.child,
    this.borderRadius = 25,
    this.borderWidth = 2,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    const scaleFactor = 0.85;
    return CustomPaint(
      painter: _GradientBorderPainter(
        radius: borderRadius * scaleFactor,
        width: borderWidth * scaleFactor,
        gradient: gradient,
      ),
      child: Container(
        padding: EdgeInsets.all(borderWidth),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius - borderWidth),
          child: child,
        ),
      ),
    );
  }
}

class _GradientBorderPainter extends CustomPainter {
  final double radius;
  final double width;
  final Gradient gradient;

  _GradientBorderPainter({
    required this.radius,
    required this.width,
    required this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
