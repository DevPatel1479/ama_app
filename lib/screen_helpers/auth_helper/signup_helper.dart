import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/auth/auth_signup_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class SignupScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => AuthSignupScreen(isDark: theme.isDarkMode),
    );
  }
}
