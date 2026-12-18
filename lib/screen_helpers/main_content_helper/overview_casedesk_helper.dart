import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/client_case_desk_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class OverviewCasedeskHelper extends StatelessWidget {
  const OverviewCasedeskHelper({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    return ClientCaseDeskScreen(isDark: isDark);
  }
}
