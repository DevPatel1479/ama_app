import 'dart:async';
import 'dart:math' as math;

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/shimmer_widget.dart'
    show ShimmerBankCard;
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/raise_query_popup.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_casedesk_screen.dart'
    show QueryCard, attachScopedQueriesListener;
import 'package:cloud_firestore/cloud_firestore.dart' show QuerySnapshot;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class DarkAskLaywerScreen extends StatefulWidget {
  final bool autoOpenQueryPopup;
  final VoidCallback? onAutoOpenConsumed;

  const DarkAskLaywerScreen({
    super.key,
    this.autoOpenQueryPopup = false,
    this.onAutoOpenConsumed,
  });

  @override
  State<DarkAskLaywerScreen> createState() => _DarkAskLaywerScreenState();
}

class _DarkAskLaywerScreenState extends State<DarkAskLaywerScreen> {
  bool isPendingActive = true;
  late ScrollController _scrollController;
  bool _userScrolled = false;
  String? userRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _queriesSubscription;
  String? _role;
  String? _phone;
  String? _lastRole;
  bool _hasTriggeredAutoPopup = false;

  Future<void> _openRaiseQueryPopup() async {
    if (!mounted) return;
    final result = await showRaiseQueryPopup(context, isDark: true);
    if (result == true && mounted) {
      if (!isPendingActive) {
        setState(() => isPendingActive = true);
      }
      final provider = Provider.of<QueryProvider>(context, listen: false);
      final role = await LocalStorageHelper.getString("userRole");
      final phone = await LocalStorageHelper.getString("userPhone");
      if (!mounted) return;
      if (role != null && phone != null) {
        await provider.fetchQueries(
          context: context,
          role: role,
          phone: phone,
          status: 'pending',
          reset: true,
        );
      }
    }
  }

  void _scheduleAutoOpenQueryPopup() {
    if (!widget.autoOpenQueryPopup || _hasTriggeredAutoPopup) return;
    _hasTriggeredAutoPopup = true;
    widget.onAutoOpenConsumed?.call();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;
      final liveRole = context.read<RealTimeRoleProvider>().role;
      final storedRole = await LocalStorageHelper.getString("userRole");
      if (!mounted) return;
      final role = (liveRole ?? _role ?? storedRole ?? '').toLowerCase();
      if (role == 'admin' || role == 'advocate') return;
      await _openRaiseQueryPopup();
    });
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_scrollListener);
    fetchUserRole();
    _scheduleAutoOpenQueryPopup();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newRole = context.watch<RealTimeRoleProvider>().role;
    _lastRole ??= newRole;

    if (newRole != null && newRole != _lastRole) {
      _lastRole = newRole;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onRoleChanged(newRole);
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
    _attachFirestoreListener(context, newRole, phone);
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
      _attachFirestoreListener(context, _role!, _phone!);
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
      isActive: () => mounted,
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = size.width;
    final screenHeight = size.height;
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

    final topContentHeight =
        size.width * 0.90 * 0.65 + 16 + screenHeight * 0.04 + 50;
    final listHeight = math.max(
      260.0,
      screenHeight - topContentHeight - MediaQuery.of(context).padding.bottom,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        extendBody: true,
        backgroundColor: const Color(0xFF121417),

        body: Stack(
          children: [
            /// ============================
            /// NIGHT DESK CANVAS
            /// ============================
            Container(color: const Color(0xFF121417)),

            /// ============================
            /// CONTENT
            /// ============================
            SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 80,
                  bottom: 40,
                ),
                child: SizedBox(
                  width: double.infinity, // 🔥 THIS FIXES EVERYTHING
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      /// ============================
                      /// ASK LAWYER IMAGE
                      /// ============================
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            children: [
                              // The Image
                              Image.asset(
                                AppAssets.askLawyerImg,
                                width: size.width * 0.90,
                                fit: BoxFit.contain,
                              ),

                              // Text overlay
                              Positioned(
                                left:
                                    size.width *
                                    0.05, // horizontal padding from left
                                top:
                                    size.height *
                                    0.04, // vertical padding from top
                                child: SizedBox(
                                  width: size.width * 0.8, // prevent overflow
                                  child: RichText(
                                    text: TextSpan(
                                      children: [
                                        TextSpan(
                                          text: "Trusted\n",
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF2D2319),
                                            fontSize: 30,
                                            fontWeight: FontWeight.w400,
                                            height: 1.0,
                                          ),
                                        ),
                                        TextSpan(
                                          text: "answers,\n",
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF2D2319),
                                            fontSize: 30,
                                            fontWeight: FontWeight.w400,
                                            height: 1.0,
                                          ),
                                        ),
                                        TextSpan(
                                          text: "anytime",
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF9A7408),
                                            fontSize: 30,
                                            fontWeight: FontWeight.w500,
                                            height: 1.0,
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
                      ),

                      SizedBox(height: screenHeight * 0.04),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: size.width * 0.05,
                        ), // align with your image
                        child: Column(
                          children: [
                            /// ============================
                            /// TAB TEXT ROW
                            /// ============================
                            Row(
                              children: [
                                /// Pending
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (isPendingActive) {
                                        return; // already active
                                      }
                                      setState(() => isPendingActive = true);

                                      // reset scroll to top and pagination flags
                                      if (_scrollController.hasClients) {
                                        _scrollController.jumpTo(0);
                                      } else {
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              if (_scrollController
                                                  .hasClients) {
                                                _scrollController.jumpTo(0);
                                              }
                                            });
                                      }
                                      _userScrolled = false;

                                      final provider =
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
                                        await provider.fetchQueries(
                                          context: context,
                                          role: role,
                                          phone: phone,
                                          status: 'pending',
                                        );
                                      }
                                    },

                                    child: Center(
                                      child: Text(
                                        "Pending",
                                        style: GoogleFonts.outfit(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: isPendingActive
                                              ? const Color(0xFFF2CE63)
                                              : const Color(0xFF9A968F),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                /// Resolved
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (!isPendingActive) {
                                        return; // already resolved
                                      }
                                      setState(() => isPendingActive = false);

                                      // reset scroll to top and pagination flags
                                      if (_scrollController.hasClients) {
                                        _scrollController.jumpTo(0);
                                      } else {
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              if (_scrollController
                                                  .hasClients) {
                                                _scrollController.jumpTo(0);
                                              }
                                            });
                                      }
                                      _userScrolled = false;

                                      final provider =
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
                                        await provider.fetchQueries(
                                          context: context,
                                          role: role,
                                          phone: phone,
                                          status: 'resolved',
                                        );
                                      }
                                    },
                                    child: Center(
                                      child: Text(
                                        "Resolved",
                                        style: GoogleFonts.outfit(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: !isPendingActive
                                              ? const Color(0xFFF2CE63)
                                              : const Color(0xFF9A968F),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(
                              height: 6,
                            ), // spacing between text and line
                            /// ============================
                            /// UNDERLINE INDICATOR
                            /// ============================
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 3,
                                    color: isPendingActive
                                        ? const Color(0xFFF2CE63)
                                        : const Color(0xFF2A2E35),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 3,
                                    color: !isPendingActive
                                        ? const Color(0xFFF2CE63)
                                        : const Color(0xFF2A2E35),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: listHeight,
                        child: Consumer<QueryProvider>(
                          builder: (context, provider, _) {
                            if (provider.isLoading) {
                              return ListView.builder(
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.04 * scaleFactor,
                                  vertical: screenHeight * 0.015 * scaleFactor,
                                ).copyWith(bottom: contentBottomPadding),
                                itemCount: 3,
                                itemBuilder: (context, index) => Padding(
                                  padding: EdgeInsets.only(
                                    bottom: screenHeight * 0.02 * scaleFactor,
                                  ),
                                  child: const ShimmerBankCard(),
                                ),
                              );
                            }

                            final activeQueries =
                                List<QueryModel>.from(provider.queries)..sort(
                                  (a, b) =>
                                      b.submittedAt.compareTo(a.submittedAt),
                                );

                            if (activeQueries.isEmpty) {
                              return RefreshIndicator(
                                color: const Color(0xFFF2CE63),
                                backgroundColor: const Color(0xFF1B1E23),
                                onRefresh: () => _refreshQueries(provider),
                                child: ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.only(
                                    top: 48,
                                    left: 24,
                                    right: 24,
                                    bottom: contentBottomPadding,
                                  ),
                                  children: [
                                    Center(
                                      child: Column(
                                        children: [
                                          Text(
                                            provider.errorMessage ??
                                                "No queries found",
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.outfit(
                                              fontSize:
                                                  screenWidth *
                                                  0.045 *
                                                  scaleFactor,
                                              color: const Color(0xFF9A968F),
                                            ),
                                          ),
                                          if (provider.errorMessage !=
                                              null) ...[
                                            const SizedBox(height: 12),
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  _refreshQueries(provider),
                                              icon: const Icon(Icons.refresh),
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
                            final hasMoreData = provider.nextPageCursor != null;
                            return RefreshIndicator(
                              color: const Color(0xFFF2CE63),
                              backgroundColor: const Color(0xFF1B1E23),
                              onRefresh: () => _refreshQueries(provider),
                              child: ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                controller: _scrollController,
                                padding: EdgeInsets.symmetric(
                                  horizontal: screenWidth * 0.04 * scaleFactor,
                                  vertical: screenHeight * 0.015 * scaleFactor,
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
                                            screenHeight * 0.02 * scaleFactor,
                                      ),
                                      child: QueryCard(
                                        key: ValueKey(query.id),
                                        query: query,
                                        userRole: effectiveRole,
                                        isDark: true,
                                      ),
                                    );
                                  } else {
                                    return provider.isFetchingMore
                                        ? Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical:
                                                  screenHeight *
                                                  0.02 *
                                                  scaleFactor,
                                            ),
                                            child: const Center(
                                              child: CircularProgressIndicator(
                                                color: Color(0xFFF2CE63),
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink();
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            /// ============================
            /// GLASS APPBAR
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF121417).withValues(alpha: 0.92),
                  border: const Border(
                    bottom: BorderSide(color: Color(0xFF292D34), width: 1),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: MediaQuery.of(context).size.width * 0.03,
                      bottom: 4,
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
                        Expanded(
                          child: Text(
                            "Ask your Lawyer",
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFECE7DF),
                            ),
                          ),
                        ),
                        if (!isStaffRole)
                          GestureDetector(
                            onTap: _openRaiseQueryPopup,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2CE63),
                                borderRadius: BorderRadius.circular(41),
                              ),
                              child: Text(
                                "Ask Query",
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF121417),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
