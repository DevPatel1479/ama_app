import 'package:ama_legal_solutions/screens/features/profile/my_profile_screen.dart';
import 'package:flutter/material.dart';

class PortfolioSreenHelper {
  /// Returns the unified [MyProfileScreen] supporting both Light and Dark themes.
  static Widget getScreen(BuildContext context, String userRole) {
    return MyProfileScreen(userRole: userRole);
  }
}
