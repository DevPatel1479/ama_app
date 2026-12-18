import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/auth/auth_login_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LoginScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => AuthLoginScreen(isDark: theme.isDarkMode),
    );
  }
}
