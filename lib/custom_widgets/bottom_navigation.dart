import 'dart:io';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class CustomBottomNav extends StatefulWidget {
  final bool isLight;
  const CustomBottomNav({super.key, this.isLight = false});

  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _NavItem {
  final String label;
  final String activeIcon;
  final String inactiveIcon;

  const _NavItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
  });
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  static const List<_NavItem> _allItems = [
    _NavItem(
      label: "Home",
      activeIcon: 'assets/icons/home_active.png',
      inactiveIcon: 'assets/icons/home_inactive.png',
    ),
    _NavItem(
      label: "Services",
      activeIcon: 'assets/icons/services_active.png',
      inactiveIcon: 'assets/icons/services_inactive.png',
    ),
    _NavItem(
      label: "AMA",
      activeIcon: 'assets/icons/ama_active.png',
      inactiveIcon: 'assets/icons/ama_inactive.png',
    ),
    _NavItem(
      label: "Casedesk",
      activeIcon: 'assets/icons/casedesk_active.png',
      inactiveIcon: 'assets/icons/casedesk_inactive.png',
    ),
  ];

  int _indexFromLocation(String location, String? role, List<_NavItem> items) {
    final roleLower = role?.toLowerCase();
    String targetLabel = "home";

    if (location.startsWith(AppPathsForScreen.userHomePath)) {
      targetLabel = "home";
    } else if (location.startsWith(AppPathsForScreen.amaServicesPath)) {
      targetLabel = "services";
    } else if (location.startsWith(AppPathsForScreen.amaPath)) {
      targetLabel = "ama";
    } else if (roleLower == "admin" || roleLower == "advocate") {
      if (location.startsWith(AppPathsForScreen.caseDeskPath)) {
        targetLabel = "casedesk";
      }
    } else if (roleLower == "client") {
      if (location.startsWith(AppPathsForScreen.overviewCaseDeskPath)) {
        targetLabel = "casedesk";
      }
    }

    final idx = items.indexWhere(
      (item) => item.label.toLowerCase() == targetLabel,
    );
    return idx == -1 ? 0 : idx;
  }

  void _navigateToIndex(int index, List<_NavItem> items, String? role) {
    final label = items[index].label.toLowerCase();
    final roleLower = role?.toLowerCase();

    if (label == "home") {
      AppNavigation.openTab(context, AppPathsForScreen.userHomePath);
    } else if (label == "services") {
      AppNavigation.openTab(context, AppPathsForScreen.amaServicesPath);
    } else if (label == "ama") {
      AppNavigation.openTab(context, AppPathsForScreen.amaPath);
    } else if (label == "casedesk") {
      if (roleLower == "admin" || roleLower == "advocate") {
        AppNavigation.openTab(context, AppPathsForScreen.caseDeskPath);
      } else {
        AppNavigation.openTab(context, AppPathsForScreen.overviewCaseDeskPath);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userRole = context.watch<RealTimeRoleProvider>().role;
    final roleLower = userRole?.toLowerCase() ?? '';
    final isDarkMode = context.watch<ThemeProvider>().isDarkMode;

    final isUser =
        roleLower == 'user' ||
        roleLower == 'users' ||
        roleLower == 'guest' ||
        roleLower.isEmpty;
    final isLegalExpert = roleLower == 'legal_expert';
    final isAdvocate = roleLower == 'advocate';
    final isAdmin = roleLower == 'admin';

    final filteredItems = _allItems.where((item) {
      final key = item.label.toLowerCase();
      if ((isUser || isLegalExpert) && key == 'casedesk') return false;
      if ((isAdvocate || isLegalExpert || isAdmin) && key == 'services') {
        return false;
      }
      return true;
    }).toList();

    final mq = MediaQuery.of(context);
    final screenWidth = mq.size.width;
    final bottomInset = mq.padding.bottom;

    final navHeight = (screenWidth * 0.15).clamp(56.0, 74.0);
    final bottomSpacing = Platform.isIOS
        ? (bottomInset > 0 ? bottomInset * 0.4 + 6.0 : 10.0)
        : (bottomInset > 0 ? bottomInset + 10.0 : 20.0);

    // Espresso Refined (light) vs Night Desk (dark) floating capsule
    final navBg = isDarkMode
        ? const Color(0xFF1A1D22)
        : const Color(0xFF2D2319);
    final navBorder = isDarkMode
        ? const Color(0xFF323740)
        : const Color.fromRGBO(242, 206, 99, 0.28);
    const activeColor = Color(0xFFF2CE63);
    final inactiveColor = isDarkMode
        ? const Color(0xFF8B8881)
        : const Color.fromRGBO(255, 251, 241, 0.65);

    final navCornerRadius = BorderRadius.circular(20);

    final location = GoRouter.maybeOf(context)?.state.uri.toString() ?? '';
    final activeIndex = _indexFromLocation(
      location,
      userRole,
      filteredItems,
    ).clamp(0, filteredItems.length - 1);

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpacing),
        child: Container(
          height: navHeight,
          decoration: BoxDecoration(
            color: navBg,
            borderRadius: navCornerRadius,
            border: Border.all(color: navBorder, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.22),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(filteredItems.length, (index) {
              final item = filteredItems[index];
              final isActive = activeIndex == index;
              final iconSize = (navHeight * 0.32).clamp(20.0, 24.0);
              final labelSize = (navHeight * 0.18).clamp(10.5, 12.5);

              return Expanded(
                child: InkWell(
                  borderRadius: navCornerRadius,
                  onTap: () {
                    if (!isActive) {
                      _navigateToIndex(index, filteredItems, userRole);
                    }
                  },
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: navHeight * 0.08),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          isActive ? item.activeIcon : item.inactiveIcon,
                          width: iconSize,
                          height: iconSize,
                          color: isActive ? activeColor : inactiveColor,
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.circle_outlined,
                            size: iconSize,
                            color: isActive ? activeColor : inactiveColor,
                          ),
                        ),
                        SizedBox(height: navHeight * 0.05),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontWeight: isActive
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: labelSize,
                            color: isActive ? activeColor : inactiveColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Gradient border painter (retained for backwards compatibility if referenced).
class GradientBoxBorder extends BoxBorder {
  final Gradient gradient;
  final double width;

  const GradientBoxBorder({required this.gradient, this.width = 1.0});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  bool get isUniform => true;

  Paint _createPaint(Rect rect) {
    return Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    final paint = _createPaint(rect);

    if (shape == BoxShape.rectangle) {
      if (borderRadius != null) {
        final rrect = borderRadius.toRRect(rect).deflate(width / 2);
        canvas.drawRRect(rrect, paint);
      } else {
        canvas.drawRect(rect.deflate(width / 2), paint);
      }
    } else {
      final radius = rect.shortestSide / 2.0;
      canvas.drawCircle(rect.center, radius - (width / 2), paint);
    }
  }

  @override
  BorderSide get top => BorderSide(width: width, color: Colors.transparent);
  @override
  BorderSide get bottom => BorderSide(width: width, color: Colors.transparent);

  @override
  ShapeBorder scale(double t) {
    return GradientBoxBorder(gradient: gradient, width: width * t);
  }
}
