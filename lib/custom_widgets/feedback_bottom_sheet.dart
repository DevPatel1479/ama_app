import 'package:ama_legal_solutions/provider/feedback/feedback_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

void showFeedbackBottomSheet(BuildContext context, String userId) {
  final isDark = context.read<ThemeProvider>().isDarkMode;
  final p = HomePalette(isDark);

  showModalBottomSheet(
    context: context,
    backgroundColor: p.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    isScrollControlled: true,
    builder: (context) {
      return ChangeNotifierProvider(
        create: (_) => FeedbackProvider(),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              left: 20,
              right: 20,
              top: 14,
            ),
            child: Consumer<FeedbackProvider>(
              builder: (context, provider, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.textMuted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        "Rate AMA Legal Solutions",
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: RatingBar.builder(
                        initialRating: provider.rating,
                        minRating: 1,
                        direction: Axis.horizontal,
                        allowHalfRating: true,
                        itemCount: 5,
                        unratedColor: p.border,
                        itemBuilder: (context, _) =>
                            Icon(Icons.star_rounded, color: p.goldHighlight),
                        onRatingUpdate: provider.setRating,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      style: GoogleFonts.outfit(
                        color: p.textPrimary,
                        fontSize: 14,
                      ),
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: "Write your feedback...",
                        hintStyle: GoogleFonts.outfit(color: p.textMuted),
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: p.accent, width: 1.4),
                        ),
                      ),
                      maxLines: 3,
                      onChanged: provider.setComment,
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.primaryButtonBg,
                          foregroundColor: p.primaryButtonInk,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: provider.isLoading
                            ? null
                            : () async {
                                FocusManager.instance.primaryFocus?.unfocus();
                                final messenger = ScaffoldMessenger.maybeOf(
                                  context,
                                );
                                if (provider.rating <= 0 &&
                                    provider.comment.trim().isEmpty) {
                                  messenger?.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        "Please add a rating or write your feedback first.",
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                final success = await provider.submitFeedback(
                                  userId,
                                );
                                if (!context.mounted) return;
                                final route = ModalRoute.of(context);
                                if (route != null &&
                                    route.isCurrent &&
                                    Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                }
                                messenger?.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      success
                                          ? "Feedback submitted successfully"
                                          : "Failed to submit feedback. Please try again.",
                                    ),
                                  ),
                                );
                              },
                        child: provider.isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: p.primaryButtonInk,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                "Submit Feedback",
                                style: GoogleFonts.outfit(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
