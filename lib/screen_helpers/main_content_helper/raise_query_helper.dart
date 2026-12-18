import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/dark_theme/dark_raise_query_screen.dart';
import 'package:ama_legal_solutions/screens/features/light_theme/light_raise_query_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class RaiseQueryScreenHelper {
  static Widget getScreen(
    BuildContext context,
    bool questionPosting,
    bool isFilingDispute, [
    String? initialService,
  ]) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => theme.isDarkMode
          ? DarkRaiseQueryScreen(
              isQuestionPosting: questionPosting,
              isFilingDispute: isFilingDispute,
              initialService: initialService,
            )
          : LightRaiseQueryScreen(
              isQuestionPosting: questionPosting,
              isFilingDispute: isFilingDispute,
              initialService: initialService,
            ),
    );
  }
}
