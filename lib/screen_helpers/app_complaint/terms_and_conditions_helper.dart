import 'package:ama_legal_solutions/app_complaint_details/dark_theme/dark_terms_and_conditions.dart';
import 'package:ama_legal_solutions/app_complaint_details/light_theme/light_terms_and_conditions.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class TermsAndConditionsScreenHelper {
  static Widget getScreen(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (_, theme, __) => theme.isDarkMode
          ? const DarkTermsAndConditions()
          : const LightTermsAndConditions(),
    );
  }
}
