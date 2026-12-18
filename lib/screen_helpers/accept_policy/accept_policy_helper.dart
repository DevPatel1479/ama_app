import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/accept_policy/accept_policies_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AcceptPolicyScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => AcceptPoliciesScreen(isDark: theme.isDarkMode),
    );
  }
}
