import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/casedesk/case_status_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LiveCaseStatusHelper extends StatelessWidget {
  const LiveCaseStatusHelper({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    return CaseStatusHistoryScreen(isDark: isDark);
  }
}
