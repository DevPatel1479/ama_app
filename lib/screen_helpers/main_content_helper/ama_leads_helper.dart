import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_ama_leads_screen.dart';
import 'package:ama_legal_solutions/screens/features/light_theme/light_ama_leads_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AmaLeadsScreenHelper {
  static Widget getScreen(BuildContext context, String name) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => theme.isDarkMode
          ? DarkAmaLeadsScreen(name: name, key: const ValueKey('dark'))
          : LightAmaLeadsScreen(name: name, key: const ValueKey('light')),
    );
  }
}
