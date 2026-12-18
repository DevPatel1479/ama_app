import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_admin_ama_leads_screen.dart';
import 'package:ama_legal_solutions/screens/features/light_theme/light_admin_ama_leads_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AdminAmaLeadsHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => theme.isDarkMode
          ? const DarkAdminAmaLeadsScreen(key: ValueKey('dark'))
          : const LightAdminAmaLeadsScreen(key: ValueKey('light')),
    );
  }
}
