import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/delete_account_request/delete_account_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class DeleteAccountRequestScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) =>
          DeleteAccountRequestScreen(isDark: theme.isDarkMode),
    );
  }
}
