import 'package:ama_legal_solutions/screens/features/ama/ama_screen.dart';
import 'package:flutter/material.dart';

class AmaScreenHelper {
  /// Returns the unified Editorial Legal Journal AMA screen (reacts live to
  /// ThemeProvider and RealTimeRoleProvider changes across all 6 roles).
  static Widget getScreen(
    BuildContext context, {
    String? tappedQuestionId,
    String? tappedCommentId,
  }) {
    return AmaScreen(
      tappedQuestionId: tappedQuestionId,
      tappedCommentId: tappedCommentId,
    );
  }
}
