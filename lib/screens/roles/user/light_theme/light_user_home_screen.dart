import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/quick_contact_button.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_header.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_sections.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class LightHomeScreen extends StatefulWidget {
  const LightHomeScreen({super.key});

  @override
  State<LightHomeScreen> createState() => _LightHomeScreenState();
}

class _LightHomeScreenState extends State<LightHomeScreen> {
  final ValueNotifier<bool> _isScrolled = ValueNotifier(false);

  String? userName;
  String? userRole;
  String? userEmail;
  String? userPhone;

  @override
  void initState() {
    super.initState();
    fetchUserNameAndRole();
    _initNotifications();
  }

  @override
  void dispose() {
    _isScrolled.dispose();
    super.dispose();
  }

  void _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return;
    _isScrolled.value = notification.metrics.pixels > 4;
  }

  Future<void> fetchUserNameAndRole() async {
    final fetchedName = await getUserName();
    final fetchedRole = await getUserRole();
    final fetchedEmail = await getUserEmail();
    final fetchedPhone = await getUserPhone();

    if (!mounted) return;

    setState(() {
      userName = fetchedName;
      userRole = fetchedRole;
      userEmail = fetchedEmail;
      userPhone = fetchedPhone;
    });
    // Reopen the feature a guest was trying to use before signing in.
    openPendingPostAuthRedirect(context, fetchedRole);
    final provider = Provider.of<ProfileProvider>(context, listen: false);
    final effectiveRole = (fetchedRole ?? '').trim();
    final effectivePhone = (fetchedPhone ?? '').trim();
    if (effectiveRole.isNotEmpty &&
        effectiveRole.toLowerCase() != "guest" &&
        effectivePhone.isNotEmpty) {
      provider.fetchProfilePhoto(
        context,
        phone: effectivePhone,
        role: effectiveRole,
      );
    }
  }

  Future<void> _initNotifications() async {
    final isLoggedIn =
        await LocalStorageHelper.getBool("isUserLoggedIn") ?? false;
    if (!isLoggedIn) return;

    final role = await LocalStorageHelper.getString("userRole") ?? "guest";
    if (role.toLowerCase() == "guest") return;
    if (!mounted) return;

    final provider = Provider.of<RealtimeNotificationProvider>(
      context,
      listen: false,
    );
    await provider.restoreUnreadState();
    provider.startListening(role);
  }

  @override
  Widget build(BuildContext context) {
    const p = HomePalette(false);
    final topInset = MediaQuery.of(context).padding.top;
    final contentBottomPadding = bottomNavClearance(context);
    const double headerHeight = 56;

    final effectiveRole =
        context.watch<RealTimeRoleProvider>().role ?? userRole;

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      backgroundColor: p.canvas,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(headerHeight),
        child: ValueListenableBuilder<bool>(
          valueListenable: _isScrolled,
          builder: (context, scrolled, _) => AppBar(
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: p.canvas,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            systemOverlayStyle: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 1,
                color: scrolled ? p.headerBorder : Colors.transparent,
              ),
            ),
            titleSpacing: 0,
            toolbarHeight: headerHeight,
            title: HomeHeaderBar(
              isDark: false,
              userName: userName,
              userEmail: userEmail,
              userPhone: userPhone,
              userRole: effectiveRole,
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _handleScroll(n);
                return false;
              },
              child: RefreshIndicator(
                color: p.primaryButtonBg,
                backgroundColor: p.surface,
                edgeOffset: topInset + headerHeight + 8,
                onRefresh: () => refreshHomeData(context, fetchUserNameAndRole),
                child: SingleChildScrollView(
                  key: const PageStorageKey("home_scroll"),
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    HomeSpace.side,
                    topInset + headerHeight + 14,
                    HomeSpace.side,
                    contentBottomPadding,
                  ),
                  child: HomeSections(isDark: false, userName: userName),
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
      ),
    );
  }
}
