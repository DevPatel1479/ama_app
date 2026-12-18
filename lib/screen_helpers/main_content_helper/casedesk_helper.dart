import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_casedesk_screen.dart';
import 'package:ama_legal_solutions/screens/features/light_theme/light_casedesk_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class CaseDeskScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => theme.isDarkMode
          ? const DarkCasedeskScreen()
          : const LightMyCasedeskScreen(),
    );
  }
}
