import 'dart:async';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/golden_light_theme_layout.dart';
import 'package:ama_legal_solutions/custom_widgets/shimmer_widget.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_casedesk_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class LightMyCasedeskScreen extends StatefulWidget {
  const LightMyCasedeskScreen({super.key});

  @override
  State<LightMyCasedeskScreen> createState() => _LightMyCasedeskScreenState();
}

class _LightMyCasedeskScreenState extends State<LightMyCasedeskScreen> {
  bool isMyCaseActive = true;
  bool isPendingActive = true; // secondary toggle
  late ScrollController _scrollController;
  bool _userScrolled = false;
  String? userRole;
  String? _role;
  String? _phone;
  bool isExpanded = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _queriesSubscription;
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
                color: Color(0xFFE2BC42),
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
                        color: Colors.black,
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
                      color: Colors.black,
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
    const scaleFactor = 0.85;
    final screenWidth = MediaQuery.of(context).size.width * scaleFactor;
    final screenHeight = MediaQuery.of(context).size.height * scaleFactor;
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
        height: 12,
        child: LinearProgressIndicator(
          minHeight: 8,
          color: Color(0xFFE2BC42),
          backgroundColor: Color(0xFFF3EBDD),
        ),
      );
    } else if (remarksProv.errorMessage != null) {
      liveStatusContent = Text(
        "Error",
        style: GoogleFonts.outfit(
          fontSize: MediaQuery.of(context).size.width * 0.042,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF2D2319),
        ),
      );
    } else if (remarksProv.remarks.isEmpty) {
      liveStatusContent = Text(
        "Pending",
        style: GoogleFonts.outfit(
          fontSize: MediaQuery.of(context).size.width * 0.042,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF2D2319),
        ),
      );
    } else {
      final latest = remarksProv.remarks.first;
      liveStatusContent = Text(
        latest.remarks,
        style: GoogleFonts.outfit(
          fontSize: MediaQuery.of(context).size.width * 0.042,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF2D2319),
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        extendBody: true,
        resizeToAvoidBottomInset: false,
        extendBodyBehindAppBar: true,
        backgroundColor: const Color(0xFFFBF7EE),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color(0xFFFBF7EE),
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: const Color(0xFFEAE0CD)),
          ),

          titleSpacing: 0,
          toolbarHeight: kToolbarHeight,

          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: screenHeight * 0.015 * scaleFactor,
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
                        color: const Color(0xFF2D2319),
                      ),
                      onPressed: () => AppNavigation.goBack(context),
                      splashRadius: 24,
                    ),

                    Text(
                      "My Casedesk",
                      style: GoogleFonts.outfit(
                        fontSize: screenWidth * 0.062,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2D2319),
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
                              final queryProv = Provider.of<QueryProvider>(
                                context,
                                listen: false,
                              );
                              final role = await LocalStorageHelper.getString(
                                "userRole",
                              );
                              final phone = await LocalStorageHelper.getString(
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
                            backgroundColor: const Color(0xFF2D2319),
                            foregroundColor: const Color(0xFFFFFBF1),
                            elevation: 0,
                          ),
                          child: Text(
                            "Ask Query",
                            style: GoogleFonts.outfit(
                              fontSize: 14 * scaleFactor,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFFFFBF1),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        body: Consumer<UserInfoProvider>(
          builder: (context, provider, _) {
            return Stack(
              children: [
                Positioned.fill(
                  child: SafeArea(
                    bottom: false,
                    child: GradientTopLayout(
                      keepExpanded: false,
                      screenName: "home",
                      fixedPositionWidget: Column(
                        children: [
                          if (!isStaffRole)
                            SizedBox(height: screenHeight * 0.03),

                          if (!isStaffRole)
                            Center(
                              child: Container(
                                width: screenWidth * 0.8,
                                height: screenHeight * 0.06,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(25),
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFFE9DFCC),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _onToggleMyCase(true),
                                        child: Container(
                                          margin: EdgeInsets.all(
                                            screenWidth * 0.01,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isMyCaseActive
                                                ? const Color(0xFF2D2319)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            "My Case",
                                            style: GoogleFonts.outfit(
                                              fontSize: screenWidth * 0.04,
                                              fontWeight: FontWeight.w500,
                                              color: isMyCaseActive
                                                  ? const Color(0xFFFFFBF1)
                                                  : const Color(0xFF5F5347),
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
                                            screenWidth * 0.01,
                                          ),
                                          decoration: BoxDecoration(
                                            color: !isMyCaseActive
                                                ? const Color(0xFF2D2319)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            "Bank Details",
                                            style: GoogleFonts.outfit(
                                              fontSize: screenWidth * 0.04,
                                              fontWeight: FontWeight.w500,
                                              color: !isMyCaseActive
                                                  ? const Color(0xFFFFFBF1)
                                                  : const Color(0xFF5F5347),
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
                            SizedBox(
                              height: screenHeight * 0.025 * scaleFactor,
                            ),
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
                                  color: Colors.white,
                                  border: Border.symmetric(
                                    horizontal: BorderSide(
                                      color: Color(0xFFE9DFCC),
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
                                              fontSize:
                                                  MediaQuery.of(
                                                    context,
                                                  ).size.width *
                                                  0.042,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF9A7408),
                                            ),
                                          ),
                                          Expanded(child: liveStatusContent),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      duration: const Duration(
                                        milliseconds: 250,
                                      ),
                                      turns: isExpanded ? 0.5 : 0,
                                      child: const Icon(
                                        Icons.keyboard_arrow_down,
                                        color: Color(0xFF2D2319),
                                        size: 26,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          SizedBox(height: screenHeight * 0.025),

                          // Secondary toggle row (Pending / Resolved) only for My Case
                          if (isMyCaseActive)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.15,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                                  _scrollController
                                                      .hasClients) {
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
                                            left: screenWidth * 0.02,
                                          ),
                                          child: Text(
                                            "Pending",
                                            style: GoogleFonts.outfit(
                                              fontSize: screenWidth * 0.04,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Padding(
                                          padding: EdgeInsets.only(
                                            left: screenWidth * 0.03,
                                          ),
                                          child: Container(
                                            width: screenWidth * 0.15,
                                            height: 2,
                                            color: isPendingActive
                                                ? Colors.black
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
                                                  _scrollController
                                                      .hasClients) {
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Padding(
                                          padding: EdgeInsets.only(
                                            right: screenWidth * 0.02,
                                          ),
                                          child: Text(
                                            "Resolved",
                                            style: GoogleFonts.outfit(
                                              fontSize: screenWidth * 0.04,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Padding(
                                          padding: EdgeInsets.only(
                                            right: screenWidth * 0.01,
                                          ),
                                          child: Container(
                                            width: screenWidth * 0.15,
                                            height: 2,
                                            color: !isPendingActive
                                                ? Colors.black
                                                : Colors.transparent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          SizedBox(height: screenHeight * 0.03),
                        ],
                      ),

                      child: isMyCaseActive
                          ? Consumer<QueryProvider>(
                              builder: (context, queryProv, _) {
                                if (queryProv.isLoading) {
                                  return ListView.builder(
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          screenWidth * 0.04 * scaleFactor,
                                      vertical:
                                          screenHeight * 0.015 * scaleFactor,
                                    ).copyWith(bottom: contentBottomPadding),
                                    itemCount: 3,
                                    itemBuilder: (context, index) => Padding(
                                      padding: EdgeInsets.only(
                                        bottom:
                                            screenHeight * 0.02 * scaleFactor,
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
                                    color: const Color(0xFFE2BC42),
                                    backgroundColor: Colors.white,
                                    onRefresh: () => _refreshQueries(queryProv),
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
                                                  color: Colors.black,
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
                                                  label: const Text("Retry"),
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
                                  color: const Color(0xFFE2BC42),
                                  backgroundColor: Colors.white,
                                  onRefresh: () => _refreshQueries(queryProv),
                                  child: ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    controller: _scrollController,
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          screenWidth * 0.04 * scaleFactor,
                                      vertical:
                                          screenHeight * 0.015 * scaleFactor,
                                    ).copyWith(bottom: contentBottomPadding),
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
                                            isDark: false,
                                          ),
                                        );
                                      } else {
                                        return queryProv.isFetchingMore
                                            ? Padding(
                                                padding: EdgeInsets.symmetric(
                                                  vertical:
                                                      screenHeight *
                                                      0.02 *
                                                      scaleFactor,
                                                ),
                                                child: const Center(
                                                  child:
                                                      CircularProgressIndicator(
                                                        color: Color(
                                                          0xFFE2BC42,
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
                                      padding: EdgeInsets.symmetric(
                                        horizontal:
                                            screenWidth * 0.04 * scaleFactor,
                                        vertical:
                                            screenHeight * 0.015 * scaleFactor,
                                      ).copyWith(bottom: contentBottomPadding),
                                      itemCount: 3,
                                      itemBuilder: (context, index) => Padding(
                                        padding: EdgeInsets.only(
                                          bottom:
                                              screenHeight * 0.02 * scaleFactor,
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
                                        SizedBox(height: screenHeight * 0.25),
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
                                                  await provider.fetchUserInfo(
                                                    context,
                                                    true,
                                                  );
                                                },
                                                icon: const Icon(Icons.refresh),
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
                                                bottom: contentBottomPadding,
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
                                                    ? const Color(0xFF337EFF)
                                                    : const Color(0xFF008C38),
                                                amount: bank.loanAmount,
                                                amountColor: const Color(
                                                  0xFFD94A4A,
                                                ),
                                                settled: bank.settled,
                                                isLight: true,
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                            ),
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
