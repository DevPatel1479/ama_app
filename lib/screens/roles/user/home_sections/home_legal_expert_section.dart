import 'package:ama_legal_solutions/models/question_model.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

/// Focused Home workspace for the Legal Expert role, styled with the existing
/// AMA Connect palette (Espresso Refined / Night Desk).
class HomeLegalExpertSection extends StatefulWidget {
  final HomePalette palette;

  const HomeLegalExpertSection({super.key, required this.palette});

  @override
  State<HomeLegalExpertSection> createState() => _HomeLegalExpertSectionState();
}

class _HomeLegalExpertSectionState extends State<HomeLegalExpertSection> {
  bool _initialLoading = false;
  bool _requestedFetch = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedFetch) {
      _requestedFetch = true;
      final qp = context.read<QuestionProvider>();
      if (qp.questions.isEmpty && !qp.isLoading) {
        _initialLoading = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await context.read<QuestionProvider>().fetchQuestionsSilently(
            context,
          );
          if (mounted) {
            setState(() => _initialLoading = false);
          }
        });
      }
    }
  }

  String _relativeTime(int timestamp) {
    if (timestamp <= 0) return "Recent";
    final millis = timestamp > 1000000000000 ? timestamp : timestamp * 1000;
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(millis),
    );
    if (diff.isNegative || diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${diff.inDays}d ago";
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final qp = context.watch<QuestionProvider>();
    final unanswered = qp.questions
        .where((q) => q.answer == null || q.answer!.content.trim().isEmpty)
        .toList();
    final isLoading = (_initialLoading || qp.isLoading) && qp.questions.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  "Open AMA questions",
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    AppNavigation.openTab(context, AppPathsForScreen.amaPath),
                style: TextButton.styleFrom(
                  foregroundColor: p.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(44, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  "See all",
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isLoading)
          Column(
            children: [
              for (int i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _skeletonCard(p),
              ],
            ],
          )
        else if (qp.errorMessage != null && qp.questions.isEmpty)
          _errorState(context, p, qp.errorMessage!)
        else if (unanswered.isEmpty)
          _emptyState(context, p)
        else
          Column(
            children: [
              for (int i = 0; i < unanswered.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _OpenQuestionCard(
                  palette: p,
                  question: unanswered[i],
                  timeLabel: _relativeTime(unanswered[i].timestamp),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _skeletonCard(HomePalette p) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: Container(
        height: 104,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  Widget _errorState(BuildContext context, HomePalette p, String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: p.caption.copyWith(fontSize: 13)),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: () {
              context.read<QuestionProvider>().fetchQuestionsSilently(
                context,
                reset: true,
              );
            },
            child: Text(
              "Retry",
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, HomePalette p) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => AppNavigation.openTab(context, AppPathsForScreen.amaPath),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: p.isDark ? p.surface : p.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "All questions answered",
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Pull down to check for new questions or open the AMA feed.",
                      style: p.caption.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                "Open AMA",
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenQuestionCard extends StatelessWidget {
  final HomePalette palette;
  final Question question;
  final String timeLabel;

  const _OpenQuestionCard({
    required this.palette,
    required this.question,
    required this.timeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final asker = question.userName.trim().isNotEmpty
        ? question.userName.trim()
        : "AMA User";

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => AppNavigation.openTab(
          context,
          Uri(
            path: AppPathsForScreen.amaPath,
            queryParameters: {"questionId": question.id},
          ).toString(),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.isDark ? p.surface : p.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                question.content.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: p.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "$asker · $timeLabel",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    "Answer",
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
