import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
// import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
// import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
// import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
// import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
// import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

Widget buildDoubtItem({
  required String mode,
  required BuildContext context,
  required double screenWidth,
  required double screenHeight,
  required String userName,
  required String askedTime,
  required String fromTag,
  required String description,
  String? profileUrl,
}) {
  final p = HomePalette(mode == "dark");
  return Container(
    width: double.infinity,
    margin: EdgeInsets.only(bottom: screenHeight * 0.02),
    padding: EdgeInsets.all(screenWidth * 0.04),
    decoration: p.card(radius: 15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Row with user info and "From User" badge
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: screenWidth * 0.06,
              backgroundColor: p.surfaceAlt,
              backgroundImage: (profileUrl != null && profileUrl.isNotEmpty)
                  ? NetworkImage(
                      "$profileUrl?v=${DateTime.now().millisecondsSinceEpoch}",
                    )
                  : AssetImage(AppAssets.userIcon) as ImageProvider,
            ),
            SizedBox(width: screenWidth * 0.04),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    userName,
                    style: GoogleFonts.outfit(
                      fontSize: screenWidth * 0.035,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.005),
                  Text(
                    askedTime,
                    style: GoogleFonts.outfit(
                      fontSize: screenWidth * 0.025,
                      fontWeight: FontWeight.w400,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: screenHeight * 0.025,
              padding: EdgeInsets.symmetric(
                vertical: screenHeight * 0.003,
                horizontal: screenWidth * 0.04,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: p.pillBg,
                border: Border.all(color: p.goldHighlight, width: 1),
              ),
              alignment: Alignment.center,
              child: Text(
                fromTag,
                style: GoogleFonts.outfit(
                  fontSize: screenWidth * 0.03,
                  fontWeight: FontWeight.w500,
                  color: p.accent,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: screenHeight * 0.015),
        // Description text
        Text(
          description,
          style: GoogleFonts.outfit(
            fontSize: screenWidth * 0.03,
            fontWeight: FontWeight.w400,
            color: p.textSecondary,
            height: 1.5,
          ),
        ),
        SizedBox(height: screenHeight * 0.015),
      ],
    ),
  );
}

String formatTimestamp(int timestamp) {
  final dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal();
  return DateFormat("MMM d, yyyy • h:mm a").format(dateTime);
}

// void _showAddCommentDialog(
//   BuildContext context,
//   CommentProvider provider,
//   String mode,
//   String questionId,
//   String? userName,
//   String? userRole,
//   String? userPhone,
//   String? profileImgUrl,
// ) {
//   final TextEditingController _controller = TextEditingController();
//   bool isLoading = false;

//   showDialog(
//     context: context,
//     builder: (context) {
//       final screenWidth = MediaQuery.of(context).size.width;
//       final screenHeight = MediaQuery.of(context).size.height;
//       final isSmallScreen = screenWidth < 360;

//       return StatefulBuilder(
//         builder: (context, setState) {
//           bool isSending = false;
//           Future<void> _sendComment() async {
//             final text = provider.commentController.text.trim();
//             if (text.isEmpty) return;

//             setState(() => isSending = true);

//             final success = await provider.postComment(
//               context: context,
//               questionId: questionId,
//               content: text,
//               commentedBy: userName ?? "",
//               userRole: userRole ?? "",
//               phone: userPhone ?? "",
//               profileImgUrl: profileImgUrl ?? "",
//             );

//             if (success) {
//               provider.commentController.clear();
//             }

//             setState(() => isSending = false);
//           }

//           return Container(
//             padding: EdgeInsets.only(
//               left: screenWidth * 0.03,
//               right: screenWidth * 0.03,
//               top: screenHeight * 0.01,
//               bottom:
//                   MediaQuery.of(context).viewInsets.bottom +
//                   screenHeight * 0.01,
//             ),
//             decoration: BoxDecoration(
//               color: Color(0xFF323232),
//               borderRadius: BorderRadius.circular(33),
//               boxShadow: [
//                 BoxShadow(
//                   color: Colors.black.withOpacity(0.25),
//                   blurRadius: 22.8,
//                   offset: Offset(0, 4),
//                 ),
//               ],
//             ),
//             margin: EdgeInsets.symmetric(
//               horizontal: screenWidth * 0.05,
//               vertical: screenHeight * 0.01,
//             ),
//             child: Row(
//               children: [
//                 Expanded(
//                   child: TextField(
//                     controller: provider.commentController,
//                     style: TextStyle(
//                       color: Colors.white,
//                       fontSize: screenWidth * 0.04,
//                     ),
//                     decoration: InputDecoration(
//                       border: InputBorder.none,
//                       hintText: "Your Comment",
//                       hintStyle: TextStyle(
//                         color: Colors.white,
//                         fontSize: screenWidth * 0.04,
//                       ),
//                     ),
//                     textInputAction: TextInputAction.send,
//                     onSubmitted: (_) => _sendComment(),
//                   ),
//                 ),
//                 SizedBox(width: screenWidth * 0.02),
//                 GestureDetector(
//                   onTap: isSending ? null : _sendComment,
//                   child: isSending
//                       ? SizedBox(
//                           width: screenWidth * 0.06,
//                           height: screenWidth * 0.06,
//                           child: CircularProgressIndicator(
//                             strokeWidth: 2,
//                             color: Colors.white,
//                           ),
//                         )
//                       : Icon(
//                           Icons.send,
//                           color: Colors.white,
//                           size: screenWidth * 0.06,
//                         ),
//                 ),
//               ],
//             ),
//           );
//         },
//       );
//     },
//   );
// }

String _formatTimestamp(int? timestampMs) {
  if (timestampMs == null) return '';
  try {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  } catch (_) {
    return '';
  }
}

void showAskDoubtBottomSheet(
  BuildContext context,
  CommentProvider provider,
  String mode,
  String questionId,
  String? userName,
  String? userRole,
  String? userPhone,
  String? profileImgUrl,
  dynamic question,
) {
  // Reset comments and fetch first page
  provider.clearExistingComments();
  provider.fetchComments(questionId, reset: true);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AskDoubtBottomSheet(
      provider: provider,
      mode: mode,
      questionId: questionId,
      userName: userName,
      userRole: userRole,
      userPhone: userPhone,
      profileImgUrl: profileImgUrl,
      question: question,
    ),
  );
}

class _AskDoubtBottomSheet extends StatefulWidget {
  const _AskDoubtBottomSheet({
    required this.provider,
    required this.mode,
    required this.questionId,
    required this.userName,
    required this.userRole,
    required this.userPhone,
    required this.profileImgUrl,
    required this.question,
  });

  final CommentProvider provider;
  final String mode;
  final String questionId;
  final String? userName;
  final String? userRole;
  final String? userPhone;
  final String? profileImgUrl;
  final dynamic question;

  @override
  State<_AskDoubtBottomSheet> createState() => _AskDoubtBottomSheetState();
}

class _AskDoubtBottomSheetState extends State<_AskDoubtBottomSheet> {
  final FocusNode _commentFocusNode = FocusNode();
  late final String _createdAtTime;

  @override
  void initState() {
    super.initState();
    _createdAtTime = _formatTimestamp(widget.question.timestamp as int?);
  }

  @override
  void dispose() {
    _commentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _sendComment(CommentProvider provider) async {
    final String text = provider.commentController.text.trim();
    if (text.isEmpty) return;

    final success = await provider.postComment(
      context: context,
      questionId: widget.questionId,
      content: text,
      commentedBy: widget.userName ?? "",
      userRole: widget.userRole ?? "",
      phone: widget.userPhone ?? "",
      profileImgUrl: widget.profileImgUrl ?? "",
    );

    if (!mounted) return;
    if (success) {
      _commentFocusNode.unfocus();
      provider.commentController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final p = HomePalette(widget.mode == "dark");
    final question = widget.question;

    // AnimatedPadding makes the sheet move up when keyboard opens.
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // dismiss keyboard when tapping outside input
          FocusManager.instance.primaryFocus?.unfocus();
        },
        child: Container(
          constraints: BoxConstraints(maxHeight: screenHeight * 0.95),
          decoration: BoxDecoration(
            color: p.canvas,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(25),
              topRight: Radius.circular(25),
            ),
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.02,
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                      child: Image.asset(
                        AppAssets.backArrowIcon,
                        width: screenWidth * 0.05,
                        height: screenWidth * 0.05,
                        color: p.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          "Comments",
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.05,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.05),
                  ],
                ),
              ),

              // Question card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: p.card(radius: 16),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: p.surfaceAlt,
                          backgroundImage:
                              (question.profileImgUrl != null &&
                                  (question.profileImgUrl as String).isNotEmpty)
                              ? NetworkImage(
                                  "${question.profileImgUrl}?v=${DateTime.now().millisecondsSinceEpoch}",
                                )
                              : AssetImage(AppAssets.userIcon) as ImageProvider,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                question.userName ?? '',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                _createdAtTime,
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: p.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      question.content ?? '',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (question.answer != null)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          vertical: screenHeight * 0.012,
                          horizontal: screenWidth * 0.03,
                        ),
                        decoration: BoxDecoration(
                          color: p.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.asset(
                                    AppAssets.appIcon,
                                    width: screenWidth * 0.05,
                                    height: screenWidth * 0.05,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.pillBg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      "from ${question.answer!.role ?? ''}",
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: p.accent,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              question.answer!.content ?? '',
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w400,
                                fontSize: screenWidth * 0.033,
                                height: 1.35,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Comments list
              Expanded(
                child: Consumer<CommentProvider>(
                  builder: (context, commentProvider, _) {
                    if (commentProvider.isLoading &&
                        commentProvider.comments.isEmpty) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: p.goldHighlight,
                        ),
                      );
                    }

                    if (commentProvider.comments.isEmpty) {
                      return Center(
                        child: Text(
                          "No comments yet",
                          style: GoogleFonts.outfit(color: p.textMuted),
                        ),
                      );
                    }

                    return NotificationListener<ScrollNotification>(
                      onNotification: (scrollNotification) {
                        if (scrollNotification.metrics.pixels >=
                                scrollNotification.metrics.maxScrollExtent -
                                    100 &&
                            !commentProvider.isLoading &&
                            commentProvider.hasMore) {
                          commentProvider.fetchComments(widget.questionId);
                        }
                        return false;
                      },
                      child: ListView.builder(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                        ),
                        itemCount: commentProvider.hasMore
                            ? commentProvider.comments.length + 1
                            : commentProvider.comments.length,
                        itemBuilder: (context, index) {
                          if (index == commentProvider.comments.length) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: p.goldHighlight,
                                ),
                              ),
                            );
                          }

                          final comment = commentProvider.comments[index];

                          return buildDoubtItem(
                            mode: widget.mode,
                            context: context,
                            screenWidth: screenWidth,
                            screenHeight: screenHeight,
                            userName: comment.commentedBy.isNotEmpty
                                ? comment.commentedBy
                                : "Unknown",
                            askedTime: comment.timestamp > 0
                                ? formatTimestamp(comment.timestamp)
                                : "Asked just now",
                            fromTag: (comment.userRole ?? '').isNotEmpty
                                ? "from ${comment.userRole}"
                                : "From User",
                            description: comment.content,
                            profileUrl: comment.profileImgUrl,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),

              // Input bar (pinned)
              Consumer<CommentProvider>(
                builder: (context, provider, _) {
                  if (widget.userRole?.toLowerCase() == "guest") {
                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.03,
                        vertical: 8,
                      ),
                      child: SafeArea(
                        top: false,
                        child: GestureDetector(
                          onTap: () {
                            final isDark = Provider.of<ThemeProvider>(
                              context,
                              listen: false,
                            ).isDarkMode;

                            showDialog<void>(
                              context: context,
                              builder: (dialogCtx) => LoginRequiredDialog(
                                isDarkTheme: isDark,
                                onLoginPressed: () {
                                  if (Navigator.of(dialogCtx).canPop()) {
                                    Navigator.of(dialogCtx).pop();
                                  }
                                  if (mounted) {
                                    this.context.pushNamed(
                                      AppScreenNames.logIn,
                                    );
                                  }
                                },
                              ),
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.03,
                            ),
                            height: 50,
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(33),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "Login to comment",
                                  style: GoogleFonts.outfit(color: p.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return Padding(
                    padding: EdgeInsets.only(
                      left: screenWidth * 0.03,
                      right: screenWidth * 0.03,
                      top: 8,
                      bottom: 8,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.03,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(33),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: provider.commentController,
                                focusNode: _commentFocusNode,
                                style: GoogleFonts.outfit(color: p.textPrimary),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: "Your Comment",
                                  hintStyle: GoogleFonts.outfit(
                                    color: p.textMuted,
                                  ),
                                ),
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) async {
                                  await _sendComment(provider);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: provider.isSending
                                  ? null
                                  : () async {
                                      FocusManager.instance.primaryFocus
                                          ?.unfocus();
                                      await _sendComment(provider);
                                    },
                              child: provider.isSending
                                  ? SizedBox(
                                      width: screenWidth * 0.06,
                                      height: screenWidth * 0.06,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: p.goldHighlight,
                                      ),
                                    )
                                  : Icon(
                                      Icons.send,
                                      color: p.accent,
                                      size: screenWidth * 0.06,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
