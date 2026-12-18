import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/features/payment/payment_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PaymentViewHelper extends StatelessWidget {
  const PaymentViewHelper({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    return PaymentDetailsScreen(isDark: isDark);
  }
}
