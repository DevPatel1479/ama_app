import 'dart:async';

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/quick_contact_button.dart'
    show bottomNavClearance;
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/question_model.dart';
import 'package:ama_legal_solutions/provider/ama/answer_provider.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_question_provider.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/images/realtime_image_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart' show routeObserver;
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

/// Background-isolate search helper (retained for backwards compatibility).
List<Map<String, dynamic>> filterQuestionsCompute(Map<String, dynamic> params) {
  final List raw = params['raw'] as List;
  final String q = (params['q'] as String).toLowerCase();

  final List<Map<String, dynamic>> results = [];
  for (final item in raw) {
    final content = (item['content'] ?? '').toString().toLowerCase();
    if (content.contains(q)) {
      results.add(Map<String, dynamic>.from(item));
    }
  }
  return results;
}

/// Human-friendly relative timestamp formatter (accepts Unix seconds or ms).
String timeAgo(int timestamp) {
  if (timestamp <= 0) return 'Recently';
  final millis = timestamp < 1000000000000 ? timestamp * 1000 : timestamp;
  final now = DateTime.now();
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  final difference = now.difference(date);

  if (difference.isNegative || difference.inSeconds < 60) {
    final seconds = difference.inSeconds <= 0 ? 1 : difference.inSeconds;
    return '$seconds second${seconds == 1 ? '' : 's'} ago';
  } else if (difference.inMinutes < 60) {
    return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
  } else if (difference.inHours < 24) {
    return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
  } else if (difference.inDays < 30) {
    return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
  } else if (difference.inDays < 365) {
    final months = (difference.inDays / 30).floor();
    return '$months month${months == 1 ? '' : 's'} ago';
  } else {
    final years = (difference.inDays / 365).floor();
    return '$years year${years == 1 ? '' : 's'} ago';
  }
}

/// Theme-aware confirmation dialog for destructive Admin moderation actions.
Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
  final p = HomePalette(isDark);
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: p.border),
            ),
            title: Text(
              title,
              style: GoogleFonts.outfit(
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            content: Text(
              message,
              style: GoogleFonts.outfit(color: p.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (Navigator.of(dialogContext).canPop()) {
                    Navigator.of(dialogContext).pop(false);
                  }
                },
                child: Text(
                  'Cancel',
                  style: GoogleFonts.outfit(color: p.textSecondary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD94A4A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  if (Navigator.of(dialogContext).canPop()) {
                    Navigator.of(dialogContext).pop(true);
                  }
                },
                child: Text(
                  'Delete',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ) ??
      false;
}

/// Renders text with tappable URLs and email addresses while safely managing
/// and disposing [TapGestureRecognizer] instances.
Widget buildLinkText(
  String text, {
  TextStyle? normalStyle,
  TextStyle? linkStyle,
}) {
  return _LinkifiedText(
    text: text,
    normalStyle: normalStyle,
    linkStyle: linkStyle,
  );
}

class _LinkifiedText extends StatefulWidget {
  final String text;
  final TextStyle? normalStyle;
  final TextStyle? linkStyle;

  const _LinkifiedText({required this.text, this.normalStyle, this.linkStyle});

  @override
  State<_LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<_LinkifiedText> {
  static final RegExp _combinedRegex = RegExp(
    r'(https?:\/\/[^\s]+|www\.[^\s]+|\b[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}\b)',
    caseSensitive: false,
  );
  static final RegExp _trailingPunctuation = RegExp(r'[.,;:!?)\]]+$');

  final List<TapGestureRecognizer> _recognizers = [];
  List<TextSpan> _spans = const [];

  @override
  void initState() {
    super.initState();
    _rebuildSpans();
  }

  @override
  void didUpdateWidget(covariant _LinkifiedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.normalStyle != widget.normalStyle ||
        oldWidget.linkStyle != widget.linkStyle) {
      _rebuildSpans();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _rebuildSpans() {
    _disposeRecognizers();
    final spans = <TextSpan>[];
    final text = widget.text;
    final matches = _combinedRegex.allMatches(text);
    int lastIndex = 0;

    for (final match in matches) {
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: text.substring(lastIndex, match.start),
            style: widget.normalStyle,
          ),
        );
      }

      final rawMatch = match.group(0) ?? '';
      final cleaned = rawMatch.replaceFirst(_trailingPunctuation, '');
      final trailing = rawMatch.substring(cleaned.length);

      if (cleaned.isNotEmpty) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            if (!mounted) return;
            if (cleaned.contains('@') && !cleaned.contains('://')) {
              FirmContact.email(context, to: cleaned);
            } else {
              FirmContact.openUrl(context, cleaned);
            }
          };
        _recognizers.add(recognizer);

        spans.add(
          TextSpan(
            text: cleaned,
            style:
                widget.linkStyle ??
                widget.normalStyle?.copyWith(
                  color: const Color(0xFFF2CE63),
                  decoration: TextDecoration.underline,
                ),
            recognizer: recognizer,
          ),
        );
      }

      if (trailing.isNotEmpty) {
        spans.add(TextSpan(text: trailing, style: widget.normalStyle));
      }

      lastIndex = match.end;
    }

    if (lastIndex < text.length) {
      spans.add(
        TextSpan(text: text.substring(lastIndex), style: widget.normalStyle),
      );
    }

    _spans = spans;
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(TextSpan(children: _spans));
  }
}

/// Flicker-free cached avatar with burnished gold hairline ring and initials fallback.
Widget buildAvatar(
  String? name,
  String? imageUrl,
  double size, {
  bool isLight = false,
  bool usingInComment = false,
}) {
  final p = HomePalette(!isLight);
  final diameter = size * 2;

  String initials = 'A';
  if (name != null && name.trim().isNotEmpty) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length == 1) {
      initials = parts[0].length >= 2
          ? parts[0].substring(0, 2).toUpperCase()
          : parts[0][0].toUpperCase();
    } else if (parts.length >= 2) {
      initials = '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
  }

  Widget initialsCircle() => Container(
    width: diameter,
    height: diameter,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: p.goldHighlight, width: 1.2),
      color: p.pillBg,
    ),
    child: Text(
      initials,
      style: GoogleFonts.outfit(
        color: p.accent,
        fontSize: (size * 0.72).clamp(10.0, 16.0),
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  final trimmedUrl = imageUrl?.trim();
  if (trimmedUrl == null || trimmedUrl.isEmpty) {
    return initialsCircle();
  }

  return Container(
    width: diameter,
    height: diameter,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: p.goldHighlight.withValues(alpha: 0.7),
        width: 1.1,
      ),
    ),
    child: ClipOval(
      child: CachedNetworkImage(
        imageUrl: trimmedUrl,
        fit: BoxFit.cover,
        width: diameter,
        height: diameter,
        placeholder: (_, __) => initialsCircle(),
        errorWidget: (_, __, ___) => initialsCircle(),
      ),
    ),
  );
}

/// Derives a concise editorial topic label 100% client-side using the question's
/// existing `selectedService` (when present) or light keyword matching.
String inferEditorialTopic(Question question) {
  final service = question.selectedService?.trim();
  if (service != null && service.isNotEmpty) {
    return service;
  }
  final text = question.content.toLowerCase();
  if (text.contains('pay day') ||
      text.contains('payday') ||
      text.contains('loan app') ||
      text.contains('instant loan')) {
    return 'Payday Loans';
  }
  if (text.contains('harass') ||
      text.contains('harras') ||
      text.contains('recovery agent') ||
      text.contains('agent call') ||
      text.contains('calling') ||
      text.contains('threat')) {
    return 'Harassment Relief';
  }
  if (text.contains('settle') ||
      text.contains('ots') ||
      text.contains('debt') ||
      text.contains('lender') ||
      text.contains('nbfc') ||
      text.contains('emi') ||
      text.contains('loan')) {
    return 'Loan Settlement';
  }
  if (text.contains('credit card') || text.contains('card overdue')) {
    return 'Credit Card Debt';
  }
  if (text.contains('cheque') ||
      text.contains('check bounce') ||
      text.contains('138')) {
    return 'Cheque Bounce';
  }
  if (text.contains('cyber') ||
      text.contains('fraud') ||
      text.contains('scam') ||
      text.contains('upi')) {
    return 'IT & Cyber Law';
  }
  if (text.contains('property') ||
      text.contains('land') ||
      text.contains('rent') ||
      text.contains('tenant') ||
      text.contains('builder')) {
    return 'Real Estate';
  }
  if (text.contains('divorce') ||
      text.contains('marriage') ||
      text.contains('custody') ||
      text.contains('alimony')) {
    return 'Family Law';
  }
  if (text.contains('arbitration') || text.contains('notice')) {
    return 'Legal Notice';
  }
  if (text.contains('company') ||
      text.contains('gst') ||
      text.contains('trademark') ||
      text.contains('copyright')) {
    return 'Corporate & IPR';
  }
  return 'Legal Advice';
}

String _formatRoleDisplay(String? role) {
  switch ((role ?? '').trim().toLowerCase()) {
    case 'legal_expert':
      return 'Legal Expert';
    case 'advocate':
      return 'Advocate';
    case 'admin':
      return 'AMA Legal Team';
    case 'client':
      return 'Client';
    case 'user':
    case 'users':
      return 'Member';
    default:
      return 'Legal Expert';
  }
}

/// Unified Ask AMA screen styled in the "Editorial Legal Journal" design for
/// all 6 roles (Guest, User, Client, Advocate, Legal Expert, Admin) across
/// both Night Desk (dark) and Espresso Refined (light) themes.
///
/// 100% client-side UI/UX — zero database schema or security rule changes.
class AmaScreen extends StatefulWidget {
  final String? tappedQuestionId;
  final String? tappedCommentId;

  const AmaScreen({super.key, this.tappedQuestionId, this.tappedCommentId});

  @override
  State<AmaScreen> createState() => _AmaScreenState();
}

class _AmaScreenState extends State<AmaScreen> {
  static const int _maxScrollRetries = 10;

  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _questionKeys = {};

  String _activeFilter = 'all';
  String? _openedCommentQuestionId;
  String? _highlightedQuestionId;
  Timer? _highlightTimer;
  Timer? _deepLinkRetryTimer;

  bool _initialFetchDone = false;
  bool _isInitialLoading = true;

  String? _userName;
  String? _localRole;
  String? _userPhone;
  String? _profileImgUrl;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _questionsSubscription;
  QuestionProvider? _providerRef;

  @override
  void initState() {
    super.initState();
    _loadLocalUser();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<QuestionProvider>();
      _providerRef = provider;
      if (!_initialFetchDone) {
        _initialFetchDone = true;
        if (provider.questions.isEmpty) {
          _loadInitialQuestions();
        } else {
          setState(() => _isInitialLoading = false);
          provider.fetchQuestionsSilently(context, reset: false);
        }
      }
      _attachQuestionsListener();

      final phone = await LocalStorageHelper.getString('userPhone');
      final role = await LocalStorageHelper.getString('userRole');
      if (!mounted) return;
      if (phone != null &&
          phone.trim().isNotEmpty &&
          role != null &&
          role.trim().isNotEmpty) {
        final profileProv = context.read<ProfileProvider>();
        if (!profileProv.hasProfilePhoto) {
          profileProv.fetchProfilePhoto(context, phone: phone, role: role);
        }
      }
    });

    _scrollController.addListener(() {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.pixels <= 0 || position.maxScrollExtent <= 0) return;
      final provider = context.read<QuestionProvider>();
      final hasVisibleItems = _applyFilter(
        _dedupeQuestions(provider.questions),
        _activeFilter,
      ).isNotEmpty;
      if (!hasVisibleItems) return;
      if (position.pixels >= position.maxScrollExtent - 220) {
        if (provider.hasMore && !provider.isLoading) {
          provider.fetchQuestions(context);
        }
      }
    });

    if (widget.tappedQuestionId != null) {
      _deepLinkRetryTimer = Timer(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        if (widget.tappedCommentId != null) {
          _openCommentsAndScrollToQuestion(widget.tappedQuestionId!);
        } else {
          _scrollToAndHighlightQuestion(widget.tappedQuestionId!);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant AmaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tappedQuestionId != null &&
        (widget.tappedQuestionId != oldWidget.tappedQuestionId ||
            widget.tappedCommentId != oldWidget.tappedCommentId)) {
      _deepLinkRetryTimer?.cancel();
      if (widget.tappedCommentId != null) {
        _openCommentsAndScrollToQuestion(widget.tappedQuestionId!);
      } else {
        _scrollToAndHighlightQuestion(widget.tappedQuestionId!);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _highlightTimer?.cancel();
    _deepLinkRetryTimer?.cancel();
    _detachQuestionsListener();
    super.dispose();
  }

  Future<void> _loadLocalUser() async {
    final name = await LocalStorageHelper.getString('userName');
    final role = await LocalStorageHelper.getString('userRole');
    final phone = await LocalStorageHelper.getString('userPhone');
    final profile = await LocalStorageHelper.getString('profile_photo_url');
    if (!mounted) return;
    setState(() {
      _userName = name;
      _localRole = role;
      _userPhone = phone;
      _profileImgUrl = profile;
    });
  }

  Future<void> _loadInitialQuestions() async {
    if (!mounted) return;
    final provider = _providerRef ?? context.read<QuestionProvider>();
    _providerRef = provider;
    setState(() => _isInitialLoading = true);
    await provider.fetchQuestions(context, reset: true);
    if (!mounted) return;
    setState(() => _isInitialLoading = false);
  }

  void _attachQuestionsListener() {
    if (_questionsSubscription != null) return;

    final query = FirebaseFirestore.instance
        .collection('questions')
        .orderBy('timestamp', descending: true)
        .limit(10);

    _questionsSubscription = query.snapshots().listen((snapshot) {
      if (!mounted) return;
      final provider = _providerRef;
      if (provider == null) return;
      for (final change in snapshot.docChanges) {
        try {
          final doc = change.doc;
          final data = doc.data() ?? <String, dynamic>{};
          final map = <String, dynamic>{
            'id': doc.id,
            'userId': data['userId'],
            'userName': data['userName'],
            'userRole': data['userRole'],
            'phone': data['phone'],
            'profileImgUrl': data['profileImgUrl'],
            'selected_service': data['selected_service'],
            'content': data['content'],
            'timestamp': _normalizeTimestamp(data['timestamp']),
            'answer': data['answer'],
            'commentsCount': data['commentsCount'] ?? 0,
          };
          final qObj = Question.fromJson(map);
          if (change.type == DocumentChangeType.removed) {
            provider.removeQuestionById(qObj.id);
          } else {
            provider.upsertQuestion(qObj);
          }
        } catch (_) {
          // Ignore malformed realtime docs safely.
        }
      }
    }, onError: (_) {});
  }

  Future<void> _detachQuestionsListener() async {
    await _questionsSubscription?.cancel();
    _questionsSubscription = null;
  }

  int _normalizeTimestamp(dynamic ts) {
    if (ts == null) return 0;
    if (ts is int) return ts < 1000000000000 ? ts * 1000 : ts;
    try {
      final date = (ts as dynamic).toDate() as DateTime;
      return date.millisecondsSinceEpoch;
    } catch (_) {
      try {
        final d = (ts as num).toInt();
        return d < 1000000000000 ? d * 1000 : d;
      } catch (_) {
        return 0;
      }
    }
  }

  // ---- Role helpers (all 6 roles) ----

  String _effectiveRole(String? liveRole) {
    final r = (liveRole ?? _localRole ?? 'guest').trim().toLowerCase();
    return r.isEmpty ? 'guest' : r;
  }

  bool _isGuest(String role) => role == 'guest' || role.isEmpty;

  bool _isStaff(String role) =>
      role == 'admin' || role == 'advocate' || role == 'legal_expert';

  bool _isAdmin(String role) => role == 'admin';

  bool _hasAnswer(Question q) =>
      q.answer != null && q.answer!.content.trim().isNotEmpty;

  List<({String key, String label})> _tabsForRole(String role) {
    if (_isGuest(role)) {
      return const [
        (key: 'all', label: 'All'),
        (key: 'answered', label: 'Answered'),
        (key: 'unanswered', label: 'Unanswered'),
      ];
    }
    if (_isStaff(role)) {
      return const [
        (key: 'all', label: 'All'),
        (key: 'unanswered', label: 'Needs Answer'),
        (key: 'answered_by_me', label: 'Answered by me'),
        (key: 'answered', label: 'Answered'),
      ];
    }
    // User & Client
    return const [
      (key: 'all', label: 'All'),
      (key: 'unanswered', label: 'Unanswered'),
      (key: 'posted_by_me', label: 'My Questions'),
      (key: 'answered', label: 'Answered'),
    ];
  }

  // ---- Actions ----

  void _openLoginDialog(bool isDark, {String? title, String? message}) {
    final router = GoRouter.of(context);
    showDialog(
      context: context,
      builder: (dialogContext) => LoginRequiredDialog(
        isDarkTheme: isDark,
        title: title ?? 'Join AMA Legal Community',
        message:
            message ??
            'Sign in to ask verified legal experts and join discussions on Ask AMA.',
        redirectPath: AppPathsForScreen.amaPath,
        onLoginPressed: () {
          if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
            Navigator.of(dialogContext).pop();
          }
          router.pushNamed(AppScreenNames.logIn);
        },
      ),
    );
  }

  void _handlePrimaryAction(String role, bool isDark) {
    if (_isGuest(role)) {
      _openLoginDialog(isDark);
      return;
    }
    if (_isStaff(role)) {
      setState(() => _activeFilter = 'unanswered');
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    _showAskQuestionDialog(role: role, isDark: isDark);
  }

  void _showAskQuestionDialog({required String role, required bool isDark}) {
    final profileProv = context.read<ProfileProvider>();
    final displayAvatarUrl = profileProv.hasProfilePhoto
        ? profileProv.profilePhotoUrl
        : _profileImgUrl;
    final displayName = (_userName?.trim().isNotEmpty ?? false)
        ? _userName!.trim()
        : _formatRoleDisplay(role);

    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AskQuestionDialog(
        role: role,
        isDark: isDark,
        displayName: displayName,
        displayAvatarUrl: displayAvatarUrl,
        fallbackPhone: _userPhone,
        fallbackName: _userName,
        onLoginRequired: () {
          if (mounted) _openLoginDialog(isDark);
        },
        onPosted: () {
          if (!mounted) return;
          if (_activeFilter == 'answered') {
            setState(() => _activeFilter = 'all');
          }
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
            );
          }
        },
      ),
    );
  }

  void _toggleComments(String questionId) {
    final commentProvider = context.read<CommentProvider>();
    if (_openedCommentQuestionId == questionId) {
      setState(() => _openedCommentQuestionId = null);
      return;
    }
    commentProvider.clearExistingComments();
    commentProvider.fetchComments(questionId, reset: true);
    setState(() => _openedCommentQuestionId = questionId);
    _scrollToQuestion(questionId);
  }

  void _scrollToQuestion(String questionId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentCtx = _questionKeys[questionId]?.currentContext;
      if (currentCtx == null || !currentCtx.mounted) return;
      Scrollable.ensureVisible(
        currentCtx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        alignment: 0.18,
      );
    });
  }

  void _openCommentsAndScrollToQuestion(String questionId, {int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _questionKeys[questionId]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOut,
          alignment: 0.18,
        );
        final commentProvider = context.read<CommentProvider>();
        commentProvider.clearExistingComments();
        commentProvider.fetchComments(questionId, reset: true);
        setState(() => _openedCommentQuestionId = questionId);
      } else if (attempt < _maxScrollRetries) {
        _deepLinkRetryTimer?.cancel();
        _deepLinkRetryTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) {
            _openCommentsAndScrollToQuestion(questionId, attempt: attempt + 1);
          }
        });
      }
    });
  }

  void _scrollToAndHighlightQuestion(String questionId, {int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _questionKeys[questionId]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOut,
          alignment: 0.2,
        );
        setState(() => _highlightedQuestionId = questionId);
        _highlightTimer?.cancel();
        _highlightTimer = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _highlightedQuestionId = null);
        });
      } else if (attempt < _maxScrollRetries) {
        _deepLinkRetryTimer?.cancel();
        _deepLinkRetryTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) {
            _scrollToAndHighlightQuestion(questionId, attempt: attempt + 1);
          }
        });
      }
    });
  }

  void _showAnswerDialog({
    required Question question,
    required String role,
    required bool isDark,
    bool isEditing = false,
  }) {
    final answeredBy = (_userName?.trim().isNotEmpty ?? false)
        ? _userName!.trim()
        : _formatRoleDisplay(role);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AnswerQuestionDialog(
        question: question,
        role: role,
        answeredBy: answeredBy,
        isDark: isDark,
        isEditing: isEditing,
        onSaved: (Answer savedAnswer) {
          if (!mounted) return;
          (_providerRef ?? context.read<QuestionProvider>()).upsertQuestion(
            question.copyWith(answer: savedAnswer),
          );
        },
      ),
    );
  }

  // ---- UI Builders ----

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDark);
    final liveRole = context.watch<RealTimeRoleProvider>().role;
    final role = _effectiveRole(liveRole);
    final tabs = _tabsForRole(role);

    // Ensure active filter always belongs to current role (important on live role switches)
    final validKeys = tabs.map((t) => t.key).toSet();
    final effectiveFilter = validKeys.contains(_activeFilter)
        ? _activeFilter
        : 'all';

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final bottomPadding = bottomNavClearance(context) + keyboardHeight + 16;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        extendBody: true,
        backgroundColor: p.canvas,
        body: Stack(
          children: [
            Column(
              children: [
                // Sticky Editorial Header + Underline Tabs
                _buildStickyHeader(
                  p: p,
                  tabs: tabs,
                  activeFilter: effectiveFilter,
                ),

                // Scrollable Feed
                Expanded(
                  child: Consumer<QuestionProvider>(
                    builder: (context, provider, _) {
                      final uniqueQuestions = _dedupeQuestions(
                        provider.questions,
                      );
                      final activeIds = uniqueQuestions
                          .map((q) => q.id)
                          .toSet();
                      _questionKeys.removeWhere(
                        (id, _) => !activeIds.contains(id),
                      );

                      final openCount = uniqueQuestions
                          .where((q) => !_hasAnswer(q))
                          .length;
                      final filtered = _applyFilter(
                        uniqueQuestions,
                        effectiveFilter,
                      );

                      if (_isInitialLoading && uniqueQuestions.isEmpty) {
                        return _buildLoadingFeed(
                          p: p,
                          isDark: isDark,
                          role: role,
                          openCount: openCount,
                          bottomPadding: bottomPadding,
                        );
                      }

                      final bool showPaginationLoader =
                          provider.hasMore && provider.isLoading;

                      // Index 0 = Editorial Framed Banner Header
                      // Index 1 = Quick-Ask Composer Card
                      // Index 2..N = Filtered questions (or empty/error state at index 2)
                      // Optional trailing index = pagination loader
                      final int bodyCount = filtered.isEmpty
                          ? 1
                          : filtered.length;
                      final int totalItems =
                          2 + bodyCount + (showPaginationLoader ? 1 : 0);

                      return RefreshIndicator(
                        color: p.accent,
                        backgroundColor: p.surface,
                        onRefresh: () async {
                          await provider.fetchQuestionsSilently(
                            context,
                            reset: true,
                          );
                        },
                        child: ListView.builder(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            16,
                            14,
                            16,
                            bottomPadding,
                          ),
                          itemCount: totalItems,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _EditorialAmaBanner(
                                  palette: p,
                                  isDark: isDark,
                                  isStaff: _isStaff(role),
                                  openCount: openCount,
                                  onTap: () =>
                                      _handlePrimaryAction(role, isDark),
                                ),
                              );
                            }

                            if (index == 1) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _buildQuickAskCard(
                                  p: p,
                                  isDark: isDark,
                                  role: role,
                                  activeFilter: effectiveFilter,
                                  openCount: openCount,
                                ),
                              );
                            }

                            final int qIndex = index - 2;

                            if (showPaginationLoader && qIndex == bodyCount) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 22,
                                ),
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: p.goldHighlight,
                                    ),
                                  ),
                                ),
                              );
                            }

                            if (filtered.isEmpty) {
                              if (qIndex != 0) return const SizedBox.shrink();
                              return _buildEmptyState(
                                p: p,
                                isDark: isDark,
                                role: role,
                                activeFilter: effectiveFilter,
                                errorMessage: uniqueQuestions.isEmpty
                                    ? provider.errorMessage
                                    : null,
                                canLoadMore:
                                    uniqueQuestions.isNotEmpty &&
                                    provider.hasMore &&
                                    !provider.isLoading,
                                onRetry: _loadInitialQuestions,
                                onLoadMore: () =>
                                    provider.fetchQuestions(context),
                              );
                            }

                            if (qIndex < 0 || qIndex >= filtered.length) {
                              return const SizedBox.shrink();
                            }

                            final question = filtered[qIndex];
                            _questionKeys.putIfAbsent(
                              question.id,
                              () => GlobalKey(),
                            );

                            return _buildEditorialCard(
                              question: question,
                              p: p,
                              isDark: isDark,
                              role: role,
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // Floating Espresso / Night Desk Bottom Navigation
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: CustomBottomNav(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Question> _dedupeQuestions(List<Question> items) {
    final seen = <String>{};
    final result = <Question>[];
    for (final q in items) {
      if (q.id.isEmpty || seen.contains(q.id)) continue;
      seen.add(q.id);
      result.add(q);
    }
    return result;
  }

  List<Question> _applyFilter(List<Question> items, String filterKey) {
    final list = List<Question>.from(items)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    switch (filterKey) {
      case 'unanswered':
        return list.where((q) => !_hasAnswer(q)).toList();
      case 'answered':
        return list.where(_hasAnswer).toList();
      case 'posted_by_me':
        final myPhone = _userPhone?.trim() ?? '';
        if (myPhone.isEmpty) return <Question>[];
        return list.where((q) => q.phone.trim() == myPhone).toList();
      case 'answered_by_me':
        final myName = (_userName ?? '').trim().toLowerCase();
        if (myName.isEmpty) return <Question>[];
        return list
            .where(
              (q) =>
                  _hasAnswer(q) &&
                  q.answer!.answeredBy.trim().toLowerCase() == myName,
            )
            .toList();
      case 'all':
      default:
        return list;
    }
  }

  Widget _buildStickyHeader({
    required HomePalette p,
    required List<({String key, String label})> tabs,
    required String activeFilter,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(bottom: BorderSide(color: p.headerBorder, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top bar: Back + "AMA Q&A"
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => AppNavigation.goBack(context),
                    splashRadius: 22,
                    tooltip: 'Back',
                    icon: Image.asset(
                      AppAssets.backArrowIcon,
                      width: 22,
                      height: 22,
                      fit: BoxFit.contain,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    'AMA Q&A',
                    style: GoogleFonts.outfit(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),

            // Editorial Underline Filter Tabs
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 22),
                itemBuilder: (context, index) {
                  final tab = tabs[index];
                  final selected = activeFilter == tab.key;

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _activeFilter = tab.key),
                    child: IntrinsicWidth(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: GoogleFonts.outfit(
                              fontSize: 14.5,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: selected ? p.textPrimary : p.textMuted,
                              height: 1.1,
                            ),
                            child: Text(tab.label, textAlign: TextAlign.center),
                          ),
                          const SizedBox(height: 8),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 200),
                            opacity: selected ? 1.0 : 0.0,
                            child: Container(
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: p.goldHighlight,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorialCard({
    required Question question,
    required HomePalette p,
    required bool isDark,
    required String role,
  }) {
    final bool hasAns = _hasAnswer(question);
    final bool isHighlighted = _highlightedQuestionId == question.id;
    final bool isCommentsOpen = _openedCommentQuestionId == question.id;
    final bool canAnswer = _isStaff(role);
    final bool isAdmin = _isAdmin(role);
    final String topic = inferEditorialTopic(question);

    // Status pill colors matching Editorial Legal Journal
    final Color statusBg = hasAns
        ? (isDark
              ? const Color.fromRGBO(16, 185, 129, 0.14)
              : const Color.fromRGBO(4, 160, 64, 0.10))
        : (isDark
              ? const Color.fromRGBO(242, 206, 99, 0.14)
              : const Color.fromRGBO(242, 206, 99, 0.24));
    final Color statusInk = hasAns
        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF0D7A38))
        : (isDark ? const Color(0xFFF2CE63) : const Color(0xFF9A7408));

    return RepaintBoundary(
      child: AnimatedContainer(
        key: _questionKeys[question.id],
        duration: const Duration(milliseconds: 350),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isHighlighted ? p.surfaceAlt : p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHighlighted ? p.goldHighlight : p.border,
            width: isHighlighted ? 1.5 : 1,
          ),
          boxShadow: isDark
              ? null
              : const [
                  BoxShadow(
                    color: Color.fromRGBO(45, 35, 25, 0.05),
                    blurRadius: 12,
                    offset: Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header Row: Avatar + Name & Topic Pill + Status Pill + Admin Delete
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildAvatar(
                  question.userName.isNotEmpty ? question.userName : 'AMA User',
                  question.profileImgUrl,
                  19,
                  isLight: !isDark,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        question.userName.trim().isNotEmpty
                            ? question.userName.trim()
                            : 'AMA Member',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: p.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: p.surfaceAlt,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          topic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: p.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        hasAns ? 'Answered' : 'Awaiting',
                        style: GoogleFonts.outfit(
                          color: statusInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 6),
                      _buildAdminDeleteQuestionButton(question, p, role),
                    ],
                  ],
                ),
              ],
            ),

            const SizedBox(height: 12),

            // 2. Question Body
            buildLinkText(
              question.content.trim(),
              normalStyle: GoogleFonts.outfit(
                color: p.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                height: 1.45,
              ),
              linkStyle: GoogleFonts.outfit(
                color: p.accent,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                decoration: TextDecoration.underline,
                height: 1.45,
              ),
            ),

            // 3. Verified Expert Remark — Editorial Legal Memo Box
            if (hasAns) ...[
              const SizedBox(height: 13),
              _buildEditorialAnswerMemo(
                question: question,
                p: p,
                isDark: isDark,
                role: role,
                canEdit: canAnswer,
              ),
            ],

            const SizedBox(height: 13),
            Container(height: 1, color: p.border),
            const SizedBox(height: 10),

            // 4. Footer Row: Dedicated Comment Pill + Optional Answer Pill + Relative Time
            Row(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => _toggleComments(question.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isCommentsOpen ? p.pillBg : p.surfaceAlt,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: isCommentsOpen ? p.goldHighlight : p.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 15,
                            color: p.accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${question.commentsCount}',
                            style: GoogleFonts.outfit(
                              color: p.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isCommentsOpen ? 'Open' : 'Comment',
                            style: GoogleFonts.outfit(
                              color: isCommentsOpen ? p.accent : p.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (canAnswer && !hasAns) ...[
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: () => _showAnswerDialog(
                        question: question,
                        role: role,
                        isDark: isDark,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: p.primaryButtonBg,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Answer',
                          style: GoogleFonts.outfit(
                            color: p.primaryButtonInk,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                const Spacer(),

                Text(
                  timeAgo(question.timestamp),
                  style: GoogleFonts.outfit(
                    color: p.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),

            // 5. Inline Threaded Comments Drawer
            if (isCommentsOpen)
              InlineCommentsSection(
                questionId: question.id,
                userName: _userName,
                userRole: role,
                // Pass logged-in commenter's phone so backend notifies the question owner properly
                userPhone: _userPhone,
                profileImgUrl: _profileImgUrl,
                tappedCommentId: widget.tappedCommentId,
                isLight: !isDark,
                onLoginRequested: () => _openLoginDialog(
                  isDark,
                  title: 'Sign in to join the discussion',
                  message:
                      'Create a free account or log in to post comments and get notified when experts reply.',
                ),
                onCommentCountDelta: (delta) {
                  if (!mounted) return;
                  final nextCount = (question.commentsCount + delta).clamp(
                    0,
                    999999,
                  );
                  (_providerRef ?? context.read<QuestionProvider>())
                      .upsertQuestion(
                        question.copyWith(commentsCount: nextCount),
                      );
                },
                onClose: () => setState(() => _openedCommentQuestionId = null),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorialAnswerMemo({
    required Question question,
    required HomePalette p,
    required bool isDark,
    required String role,
    required bool canEdit,
  }) {
    final answer = question.answer!;
    final roleLabel = _formatRoleDisplay(answer.role);
    final answeredBy = answer.answeredBy.trim().isNotEmpty
        ? answer.answeredBy.trim()
        : 'AMA Legal Team';

    return Container(
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: p.goldHighlight, width: 3.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Memo Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.pillBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_rounded, size: 13, color: p.accent),
                        const SizedBox(width: 4),
                        Text(
                          'Verified Expert Remark',
                          style: GoogleFonts.outfit(
                            color: p.accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (answer.timestamp > 0)
                    Text(
                      timeAgo(answer.timestamp),
                      style: GoogleFonts.outfit(
                        color: p.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  if (canEdit) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _showAnswerDialog(
                        question: question,
                        role: role,
                        isDark: isDark,
                        isEditing: true,
                      ),
                      child: Text(
                        'Edit',
                        style: GoogleFonts.outfit(
                          color: p.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 10),

              // Memo Body
              buildLinkText(
                answer.content.trim(),
                normalStyle: GoogleFonts.outfit(
                  color: p.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.44,
                ),
                linkStyle: GoogleFonts.outfit(
                  color: p.accent,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  height: 1.44,
                ),
              ),

              const SizedBox(height: 10),

              // Attribution Footer (firm icon + expert name + role)
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.asset(
                      AppAssets.appIcon,
                      width: 22,
                      height: 22,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$answeredBy · $roleLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: p.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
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

  Widget _buildAdminDeleteQuestionButton(
    Question question,
    HomePalette p,
    String role,
  ) {
    return Consumer<DeleteQuestionProvider>(
      builder: (_, deleteProvider, __) {
        final isDeleting = deleteProvider.isDeletingQuestion(question.id);

        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isDeleting
              ? null
              : () async {
                  final confirm = await showDeleteConfirmDialog(
                    context,
                    title: 'Delete Question?',
                    message:
                        'This question and its discussion will be permanently removed.',
                  );
                  if (!confirm || !mounted) return;

                  final success = await deleteProvider.deleteQuestion(
                    questionId: question.id,
                    role: role,
                  );
                  if (!mounted) return;
                  if (success) {
                    (_providerRef ?? context.read<QuestionProvider>())
                        .removeQuestionById(question.id);
                    if (_openedCommentQuestionId == question.id) {
                      setState(() => _openedCommentQuestionId = null);
                    }
                  } else if (deleteProvider.error != null) {
                    showCustomMessage(context, deleteProvider.error!, true);
                  }
                },
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: isDeleting
                ? SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.accent,
                    ),
                  )
                : const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFD94A4A),
                    size: 19,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState({
    required HomePalette p,
    required bool isDark,
    required String role,
    required String activeFilter,
    String? errorMessage,
    bool canLoadMore = false,
    VoidCallback? onRetry,
    VoidCallback? onLoadMore,
  }) {
    String title = 'No questions found';
    String subtitle = 'Pull down to refresh or browse another tab.';
    String? ctaLabel;
    VoidCallback? onCta;

    if (errorMessage != null && errorMessage.trim().isNotEmpty) {
      title = 'Unable to load questions';
      subtitle = errorMessage.trim();
      ctaLabel = 'Retry';
      onCta = onRetry;
    } else if (activeFilter == 'unanswered') {
      title = _isStaff(role)
          ? 'All open questions answered'
          : 'No unanswered questions';
      subtitle = _isStaff(role)
          ? 'Great work! Pull down to check for new client and user questions.'
          : 'Every recent question has received an expert reply.';
      ctaLabel = 'View All Questions';
      onCta = () => setState(() => _activeFilter = 'all');
    } else if (activeFilter == 'posted_by_me') {
      title = 'You haven’t asked a question yet';
      subtitle =
          'Ask anything about your legal issue — verified AMA experts usually reply within 45 minutes.';
      ctaLabel = 'Ask AMA Now';
      onCta = () => _handlePrimaryAction(role, isDark);
    } else if (activeFilter == 'answered_by_me') {
      title = 'No answers published by you yet';
      subtitle =
          'Switch to Needs Answer to help users waiting for legal guidance.';
      ctaLabel = 'Open Queue';
      onCta = () => setState(() => _activeFilter = 'unanswered');
    } else if (activeFilter == 'answered') {
      title = 'No answered questions loaded yet';
      subtitle = 'Switch to All or pull down to refresh the feed.';
      ctaLabel = 'View All';
      onCta = () => setState(() => _activeFilter = 'all');
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: p.card(radius: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.pillBg, shape: BoxShape.circle),
            child: Icon(
              errorMessage != null
                  ? Icons.cloud_off_rounded
                  : Icons.forum_outlined,
              size: 26,
              color: p.accent,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              color: p.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              color: p.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (ctaLabel != null && onCta != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onCta,
              style: ElevatedButton.styleFrom(
                backgroundColor: p.primaryButtonBg,
                foregroundColor: p.primaryButtonInk,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              child: Text(
                ctaLabel,
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (errorMessage == null &&
              canLoadMore &&
              onLoadMore != null &&
              activeFilter != 'all') ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onLoadMore,
              style: TextButton.styleFrom(foregroundColor: p.accent),
              child: Text(
                'Load More Questions',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickAskCard({
    required HomePalette p,
    required bool isDark,
    required String role,
    required String activeFilter,
    required int openCount,
  }) {
    final bool isStaff = _isStaff(role);
    final bool isGuest = _isGuest(role);

    // Fallback initials matching role when userName is empty (e.g. "CL", "AD", "GU")
    final String fallbackLabel = isGuest
        ? 'Guest'
        : role == 'client'
        ? 'Client'
        : role == 'advocate'
        ? 'Advocate'
        : role == 'legal_expert'
        ? 'Legal Expert'
        : role == 'admin'
        ? 'Admin'
        : 'User';
    final String avatarName =
        (!isGuest && (_userName?.trim().isNotEmpty ?? false))
        ? _userName!.trim()
        : fallbackLabel;

    final String promptText = isStaff
        ? 'Jump straight into open questions to reply...'
        : 'Have a legal doubt? Ask AMA verified experts...';

    final String primaryLabel = isStaff
        ? (openCount > 0 ? 'Needs Answer ($openCount)' : 'Needs Answer')
        : (isGuest ? 'Sign in to Ask' : 'Ask a Question');

    final String secondaryLabel = isStaff ? 'Answered by me' : 'Expert Answers';
    final String secondaryFilterKey = isStaff ? 'answered_by_me' : 'answered';
    final bool secondaryActive = activeFilter == secondaryFilterKey;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: p.card(radius: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top prompt row (tappable -> opens Ask a Question popup / Login / Open Queue)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _handlePrimaryAction(role, isDark),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Consumer<ProfileProvider>(
                    builder: (_, profileProv, __) {
                      final String? avatarUrl =
                          (!isGuest && profileProv.hasProfilePhoto)
                          ? profileProv.profilePhotoUrl
                          : (!isGuest ? _profileImgUrl : null);
                      return buildAvatar(
                        avatarName,
                        avatarUrl,
                        19,
                        isLight: !isDark,
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      promptText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: p.textMuted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Dual action buttons matching screenshot
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _handlePrimaryAction(role, isDark),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.primaryButtonBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        primaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: p.primaryButtonInk,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(
                      () => _activeFilter = secondaryActive
                          ? 'all'
                          : secondaryFilterKey,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: secondaryActive ? p.pillBg : p.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: secondaryActive ? p.goldHighlight : p.border,
                        ),
                      ),
                      child: Text(
                        secondaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: secondaryActive ? p.accent : p.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingFeed({
    required HomePalette p,
    required bool isDark,
    required String role,
    required int openCount,
    required double bottomPadding,
  }) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPadding),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _EditorialAmaBanner(
            palette: p,
            isDark: isDark,
            isStaff: _isStaff(role),
            openCount: openCount,
            onTap: () => _handlePrimaryAction(role, isDark),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _buildQuickAskCard(
            p: p,
            isDark: isDark,
            role: role,
            activeFilter: 'all',
            openCount: openCount,
          ),
        ),
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Shimmer.fromColors(
              baseColor: p.shimmerBase,
              highlightColor: p.shimmerHighlight,
              child: Container(
                height: 148,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Editorial Legal Journal framed banner card:
/// Displays the live Firestore `ama` banner carousel on top, framed with the
/// flush burnished-gold / espresso trust footer strip, and centered carousel
/// indicators underneath. Tapping anywhere triggers the role's primary action.
class _EditorialAmaBanner extends StatefulWidget {
  final HomePalette palette;
  final bool isDark;
  final bool isStaff;
  final int openCount;
  final VoidCallback onTap;

  const _EditorialAmaBanner({
    required this.palette,
    required this.isDark,
    required this.isStaff,
    required this.openCount,
    required this.onTap,
  });

  @override
  State<_EditorialAmaBanner> createState() => _EditorialAmaBannerState();
}

class _EditorialAmaBannerState extends State<_EditorialAmaBanner>
    with RouteAware {
  late final PageController _controller;
  Timer? _timer;
  int _current = 0;
  final Map<String, double> _aspectRatios = {};
  final Map<String, (ImageStream, ImageStreamListener)> _resolvingStreams = {};
  ModalRoute<dynamic>? _subscribedRoute;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 1.0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<RealtimeImageProvider>().listenImages('ama');
      _startAutoSlide();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      routeObserver.unsubscribe(this);
      _subscribedRoute = route;
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _timer?.cancel();
  }

  @override
  void didPopNext() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<RealtimeImageProvider>();
      provider.listenImages('ama');
      setState(() => _current = 0);
      if (_controller.hasClients) _controller.jumpToPage(0);
      _startAutoSlide();
    });
  }

  void _startAutoSlide() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_controller.hasClients) return;
      if (!(_subscribedRoute?.isCurrent ?? true)) return;
      final provider = context.read<RealtimeImageProvider>();
      final images = provider.imagesByType['ama'] ?? const [];
      if (images.length <= 1) return;
      final nextPage = (_current + 1) % images.length;
      _controller.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOut,
      );
    });
  }

  void _ensureAspectRatio(String url) {
    if (_aspectRatios.containsKey(url) || _resolvingStreams.containsKey(url)) {
      return;
    }
    final stream = CachedNetworkImageProvider(
      url,
    ).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (w > 0 && h > 0) {
          final ratio = w / h;
          if (synchronousCall) {
            _aspectRatios[url] = ratio;
          } else if (mounted && _aspectRatios[url] != ratio) {
            setState(() => _aspectRatios[url] = ratio);
          }
        }
        Future.microtask(() {
          stream.removeListener(listener);
          _resolvingStreams.remove(url);
        });
      },
      onError: (_, __) {
        Future.microtask(() {
          stream.removeListener(listener);
          _resolvingStreams.remove(url);
        });
      },
    );
    _resolvingStreams[url] = (stream, listener);
    stream.addListener(listener);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    for (final entry in _resolvingStreams.values) {
      entry.$1.removeListener(entry.$2);
    }
    _resolvingStreams.clear();
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final leftLabel = widget.isStaff
        ? (widget.openCount > 0
              ? '${widget.openCount} Open Question${widget.openCount == 1 ? '' : 's'}'
              : 'All Questions Answered')
        : 'Verified Legal Experts Online';
    final rightLabel = widget.isStaff ? 'Tap to answer →' : 'Avg reply ~45m';

    final double screenWidth = MediaQuery.sizeOf(context).width;

    return LayoutBuilder(
      builder: (_, constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : screenWidth - 32;
        final double fallbackHeight = (width / 2.22).clamp(130.0, 210.0);

        return Consumer<RealtimeImageProvider>(
          builder: (_, provider, __) {
            final images = provider.imagesByType['ama'] ?? const [];

            if (provider.isLoadingFor('ama') && images.isEmpty) {
              return Shimmer.fromColors(
                baseColor: p.shimmerBase,
                highlightColor: p.shimmerHighlight,
                child: Container(
                  width: width,
                  height: fallbackHeight + 36,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              );
            }

            if (images.isEmpty) {
              // Graceful fallback strip if banner images fail or are empty
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: widget.onTap,
                child: _buildTrustBar(
                  p: p,
                  leftLabel: leftLabel,
                  rightLabel: rightLabel,
                  roundedAll: true,
                ),
              );
            }

            for (final img in images) {
              _ensureAspectRatio(img.url);
            }

            final safeIndex = _current.clamp(0, images.length - 1);
            final currentRatio = _aspectRatios[images[safeIndex].url];
            final double bannerHeight = currentRatio != null
                ? (width / currentRatio).clamp(115.0, 240.0)
                : fallbackHeight;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Framed Editorial Banner Card
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border, width: 1),
                    boxShadow: widget.isDark
                        ? null
                        : const [
                            BoxShadow(
                              color: Color.fromRGBO(45, 35, 25, 0.08),
                              blurRadius: 14,
                              offset: Offset(0, 4),
                            ),
                          ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          height: bannerHeight,
                          width: double.infinity,
                          child: PageView.builder(
                            controller: _controller,
                            itemCount: images.length,
                            onPageChanged: (idx) {
                              setState(() => _current = idx);
                              _startAutoSlide();
                            },
                            itemBuilder: (_, idx) {
                              final img = images[idx];
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: widget.onTap,
                                  child: CachedNetworkImage(
                                    imageUrl: img.url,
                                    width: double.infinity,
                                    height: bannerHeight,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Shimmer.fromColors(
                                      baseColor: p.shimmerBase,
                                      highlightColor: p.shimmerHighlight,
                                      child: Container(color: p.surface),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      color: p.surfaceAlt,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.gavel_rounded,
                                        color: p.accent,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        // Flush Editorial Trust Bar
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: widget.onTap,
                            child: _buildTrustBar(
                              p: p,
                              leftLabel: leftLabel,
                              rightLabel: rightLabel,
                              roundedAll: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Centered Carousel Dots below the framed banner card
                if (images.length > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(images.length, (i) {
                      final active = safeIndex == i;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 20 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: active
                              ? p.textPrimary
                              : p.textPrimary.withValues(alpha: 0.24),
                        ),
                      );
                    }),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTrustBar({
    required HomePalette p,
    required String leftLabel,
    required String rightLabel,
    required bool roundedAll,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8.5),
      decoration: BoxDecoration(
        color: p.primaryButtonBg,
        borderRadius: roundedAll ? BorderRadius.circular(14) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 7.5,
            height: 7.5,
            decoration: const BoxDecoration(
              color: Color(0xFF34D399),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              leftLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                color: p.primaryButtonInk,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            rightLabel,
            style: GoogleFonts.outfit(
              color: p.primaryButtonInk.withValues(alpha: 0.86),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Editorial Legal Journal threaded inline comments drawer.
/// Shared across both Dark and Light modes and exported for backwards compatibility.
class InlineCommentsSection extends StatefulWidget {
  final String questionId;
  final String? userName;
  final String? userRole;
  final String? userPhone;
  final String? profileImgUrl;
  final VoidCallback onClose;
  final bool isLight;
  final String? tappedCommentId;
  final VoidCallback? onLoginRequested;
  final void Function(int delta)? onCommentCountDelta;

  const InlineCommentsSection({
    super.key,
    required this.questionId,
    required this.onClose,
    this.userName,
    this.userRole,
    this.userPhone,
    this.profileImgUrl,
    this.isLight = false,
    this.tappedCommentId,
    this.onLoginRequested,
    this.onCommentCountDelta,
  });

  @override
  State<InlineCommentsSection> createState() => _InlineCommentsSectionState();
}

class _InlineCommentsSectionState extends State<InlineCommentsSection> {
  static const int _maxCommentScrollRetries = 10;

  final Map<String, GlobalKey> _commentKeys = {};
  final FocusNode _composerFocusNode = FocusNode();
  String? _highlightedCommentId;
  Timer? _highlightTimer;
  Timer? _deepLinkTimer;
  Timer? _revealTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _revealTimer = Timer(const Duration(milliseconds: 220), () {
        if (!mounted) return;
        final renderBox = context.findRenderObject() as RenderBox?;
        if (renderBox == null) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
          alignment: 0.35,
        );
      });

      if (widget.tappedCommentId != null) {
        _deepLinkTimer = Timer(const Duration(milliseconds: 600), () {
          if (mounted) _scrollToAndHighlightComment(widget.tappedCommentId!);
        });
      }
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _deepLinkTimer?.cancel();
    _revealTimer?.cancel();
    _composerFocusNode.dispose();
    super.dispose();
  }

  String _extractInitials(String? name) {
    if (name == null || name.trim().isEmpty) return 'A';
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length == 1) {
      return parts[0].length >= 2
          ? parts[0].substring(0, 2).toUpperCase()
          : parts[0][0].toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Rounded-square initials/photo pill matching the expressive comment card header.
  Widget _buildCommentAvatarPill(
    HomePalette p, {
    required String name,
    required String? imageUrl,
    required bool isExpert,
  }) {
    const double size = 26;
    final initials = _extractInitials(name);

    Widget initialsBox() => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isExpert ? p.pillBg : p.surfaceAlt,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Text(
        initials,
        style: GoogleFonts.outfit(
          color: isExpert ? p.accent : p.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final trimmedUrl = imageUrl?.trim();
    if (trimmedUrl == null || trimmedUrl.isEmpty) {
      return initialsBox();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: p.border, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: CachedNetworkImage(
          imageUrl: trimmedUrl,
          fit: BoxFit.cover,
          width: size,
          height: size,
          placeholder: (_, __) => initialsBox(),
          errorWidget: (_, __, ___) => initialsBox(),
        ),
      ),
    );
  }

  void _scrollToAndHighlightComment(String commentId, {int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _commentKeys[commentId]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeInOut,
          alignment: 0.3,
        );
        setState(() => _highlightedCommentId = commentId);
        _highlightTimer?.cancel();
        _highlightTimer = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _highlightedCommentId = null);
        });
      } else if (attempt < _maxCommentScrollRetries) {
        _deepLinkTimer?.cancel();
        _deepLinkTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) {
            _scrollToAndHighlightComment(commentId, attempt: attempt + 1);
          }
        });
      }
    });
  }

  Future<void> _submitComment(CommentProvider provider) async {
    if (provider.isSending) return;
    final content = provider.commentController.text.trim();
    if (content.isEmpty) return;

    final success = await provider.postComment(
      context: context,
      questionId: widget.questionId,
      content: content,
      commentedBy: (widget.userName?.trim().isNotEmpty ?? false)
          ? widget.userName!.trim()
          : _formatRoleDisplay(widget.userRole),
      userRole: widget.userRole ?? '',
      phone: widget.userPhone ?? '',
      profileImgUrl: widget.profileImgUrl ?? '',
    );
    if (success) {
      provider.commentController.clear();
      if (mounted) {
        widget.onCommentCountDelta?.call(1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(!widget.isLight);
    final roleLower = (widget.userRole ?? '').trim().toLowerCase();
    final bool isGuest = roleLower.isEmpty || roleLower == 'guest';
    final bool isAdmin = roleLower == 'admin';

    return Consumer<CommentProvider>(
      builder: (context, provider, _) {
        final activeCommentIds = provider.comments.map((c) => c.id).toSet();
        _commentKeys.removeWhere((id, _) => !activeCommentIds.contains(id));

        final Color drawerBg = widget.isLight
            ? const Color(0xFFF8F3E8)
            : p.surfaceAlt;

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: drawerBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Expressive Pill Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: p.accent,
                          size: 13.5,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${provider.comments.length} Comment${provider.comments.length == 1 ? '' : 's'}',
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: widget.onClose,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Hide',
                              style: GoogleFonts.outfit(
                                color: p.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_up_rounded,
                              color: p.textMuted,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Comments List (Full-Width Expressive Soft Cards)
              if (provider.isLoading && provider.comments.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.goldHighlight,
                      ),
                    ),
                  ),
                )
              else if (provider.comments.isEmpty &&
                  provider.errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        provider.errorMessage!,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: p.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => provider.fetchComments(
                          widget.questionId,
                          reset: true,
                        ),
                        style: TextButton.styleFrom(foregroundColor: p.accent),
                        child: Text(
                          'Retry',
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (provider.comments.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'No comments yet',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isGuest
                            ? 'Sign in to join the discussion and share your experience.'
                            : 'Share a helpful tip or similar experience below.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          color: p.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      if (!isGuest) ...[
                        const SizedBox(height: 10),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => _composerFocusNode.requestFocus(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: p.pillBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Write the first comment',
                                style: GoogleFonts.outfit(
                                  color: p.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: provider.comments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final c = provider.comments[index];
                    final isHighlighted = _highlightedCommentId == c.id;
                    final cRole = (c.userRole ?? '').trim().toLowerCase();
                    final bool isExpert =
                        cRole == 'advocate' ||
                        cRole == 'legal_expert' ||
                        cRole == 'admin';
                    final String expertLabel = cRole == 'legal_expert'
                        ? 'Legal Expert'
                        : cRole == 'advocate'
                        ? 'Advocate'
                        : 'Expert';

                    _commentKeys.putIfAbsent(c.id, () => GlobalKey());

                    return AnimatedContainer(
                      key: _commentKeys[c.id],
                      duration: const Duration(milliseconds: 350),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHighlighted ? p.pillBg : p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: isHighlighted
                            ? Border.all(color: p.goldHighlight, width: 1.2)
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _buildCommentAvatarPill(
                                p,
                                name: c.commentedBy,
                                imageUrl: c.profileImgUrl,
                                isExpert: isExpert,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        c.commentedBy,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          color: p.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (isExpert) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: p.pillBg,
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          expertLabel,
                                          style: GoogleFonts.outfit(
                                            color: p.accent,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                timeAgo(c.timestamp),
                                style: GoogleFonts.outfit(
                                  color: p.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                              if (isAdmin) ...[
                                const SizedBox(width: 6),
                                Consumer<DeleteCommentProvider>(
                                  builder: (_, deleteProvider, __) {
                                    final isDeleting = deleteProvider
                                        .isDeletingComment(c.id);
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: isDeleting
                                          ? null
                                          : () async {
                                              final confirm =
                                                  await showDeleteConfirmDialog(
                                                    context,
                                                    title: 'Delete Comment?',
                                                    message:
                                                        'This comment will be permanently removed.',
                                                  );
                                              if (!confirm || !mounted) {
                                                return;
                                              }
                                              final ok = await deleteProvider
                                                  .deleteComment(
                                                    questionId:
                                                        widget.questionId,
                                                    commentId: c.id,
                                                    role: widget.userRole ?? '',
                                                  );
                                              if (!mounted ||
                                                  !context.mounted) {
                                                return;
                                              }
                                              if (ok) {
                                                provider.removeCommentLocally(
                                                  c.id,
                                                );
                                                widget.onCommentCountDelta
                                                    ?.call(-1);
                                              } else if (deleteProvider.error !=
                                                  null) {
                                                showCustomMessage(
                                                  context,
                                                  deleteProvider.error!,
                                                  true,
                                                );
                                              }
                                            },
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: isDeleting
                                            ? SizedBox(
                                                width: 15,
                                                height: 15,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: p.accent,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Color(0xFFD94A4A),
                                                size: 17,
                                              ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 7),
                          // Flush-left body text for maximum mobile reading width
                          buildLinkText(
                            c.content,
                            normalStyle: GoogleFonts.outfit(
                              color: p.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              height: 1.42,
                            ),
                            linkStyle: GoogleFonts.outfit(
                              color: p.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.underline,
                              height: 1.42,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

              // Load more comments pagination
              if (provider.hasMore && provider.comments.isNotEmpty) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: provider.isLoading
                        ? null
                        : () => provider.fetchComments(widget.questionId),
                    style: TextButton.styleFrom(
                      foregroundColor: p.accent,
                      minimumSize: const Size(44, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: provider.isLoading
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accent,
                            ),
                          )
                        : Text(
                            'Load more comments',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Bottom Comment Composer (or Guest Sign-In Conversion Bar)
              if (isGuest)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () {
                      if (widget.onLoginRequested != null) {
                        widget.onLoginRequested!();
                      } else {
                        final isDark = Provider.of<ThemeProvider>(
                          context,
                          listen: false,
                        ).isDarkMode;
                        final router = GoRouter.of(context);
                        showDialog(
                          context: context,
                          builder: (dialogContext) => LoginRequiredDialog(
                            isDarkTheme: isDark,
                            redirectPath: AppPathsForScreen.amaPath,
                            onLoginPressed: () {
                              if (dialogContext.mounted &&
                                  Navigator.of(dialogContext).canPop()) {
                                Navigator.of(dialogContext).pop();
                              }
                              router.pushNamed(AppScreenNames.logIn);
                            },
                          ),
                        );
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: p.border, width: 1.2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.login_rounded, size: 16, color: p.accent),
                          const SizedBox(width: 8),
                          Text(
                            'Sign in to join this discussion',
                            style: GoogleFonts.outfit(
                              color: p.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 6,
                    top: 5,
                    bottom: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: p.border, width: 1.4),
                    boxShadow: widget.isLight
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: provider.commentController,
                          focusNode: _composerFocusNode,
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: 13.5,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 8,
                            ),
                            hintText: 'Write a comment...',
                            hintStyle: GoogleFonts.outfit(
                              color: p.textMuted,
                              fontSize: 13.5,
                            ),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitComment(provider),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Material(
                        color: p.goldHighlight,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: provider.isSending
                              ? null
                              : () => _submitComment(provider),
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: Center(
                              child: provider.isSending
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF2D2319),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.send_rounded,
                                      color: Color(0xFF2D2319),
                                      size: 16,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Self-contained Ask a Question popup dialog that owns and safely disposes
/// its [TextEditingController] after the dialog exit animation completes.
class _AskQuestionDialog extends StatefulWidget {
  final String role;
  final bool isDark;
  final String displayName;
  final String? displayAvatarUrl;
  final String? fallbackPhone;
  final String? fallbackName;
  final VoidCallback onLoginRequired;
  final VoidCallback onPosted;

  const _AskQuestionDialog({
    required this.role,
    required this.isDark,
    required this.displayName,
    this.displayAvatarUrl,
    this.fallbackPhone,
    this.fallbackName,
    required this.onLoginRequired,
    required this.onPosted,
  });

  @override
  State<_AskQuestionDialog> createState() => _AskQuestionDialogState();
}

class _AskQuestionDialogState extends State<_AskQuestionDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _safePop(bool result) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  Future<void> _submit(QuestionProvider qProvider) async {
    if (_isSubmitting || qProvider.isLoading) return;
    final content = _controller.text.trim();
    if (content.isEmpty) {
      showCustomMessage(context, 'Please enter your question', true);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final phone =
          (await LocalStorageHelper.getString('userPhone') ??
                  widget.fallbackPhone ??
                  '')
              .trim();
      final storedRole =
          (await LocalStorageHelper.getString('userRole') ?? widget.role)
              .trim();
      final storedName =
          (await LocalStorageHelper.getString('userName') ??
                  widget.fallbackName ??
                  '')
              .trim();
      final photo =
          await LocalStorageHelper.getString('profile_photo_url') ??
          widget.displayAvatarUrl;

      if (!mounted) return;

      if (phone.isEmpty) {
        _safePop(false);
        widget.onLoginRequired();
        return;
      }

      final safeRole = storedRole.isNotEmpty ? storedRole : widget.role;
      final safeName = storedName.isNotEmpty ? storedName : 'AMA Member';
      final userId = '${safeRole}_$phone';

      final posted = await qProvider.createQuestion(
        context,
        userId: userId,
        userName: safeName,
        userRole: safeRole,
        phone: phone,
        content: content,
        profileImgUrl: photo,
      );

      if (posted && mounted) {
        _safePop(true);
        widget.onPosted();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      } else {
        _isSubmitting = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(widget.isDark);

    return Consumer<QuestionProvider>(
      builder: (_, qProvider, __) {
        final busy = _isSubmitting || qProvider.isLoading;
        return PopScope(
          canPop: !busy,
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: p.border),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.28),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Popup Header
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: p.pillBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.forum_outlined,
                              size: 20,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ask a Question',
                                  style: GoogleFonts.outfit(
                                    color: p.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Verified AMA experts usually reply within 45 mins',
                                  style: GoogleFonts.outfit(
                                    color: p.textMuted,
                                    fontSize: 12,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: busy ? null : () => _safePop(false),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            splashRadius: 18,
                            icon: Icon(
                              Icons.close_rounded,
                              color: p.textMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Posting Identity Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: p.canvas,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            buildAvatar(
                              widget.displayName,
                              widget.displayAvatarUrl,
                              13,
                              isLight: !widget.isDark,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Posting as ${widget.displayName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: p.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.pillBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Public AMA',
                                style: GoogleFonts.outfit(
                                  color: p.accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Label + Live Character Counter
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your Legal Question',
                            style: GoogleFonts.outfit(
                              color: p.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _controller,
                            builder: (_, val, __) => Text(
                              '${val.text.length}/500',
                              style: GoogleFonts.outfit(
                                color: p.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Multiline Input Field
                      TextField(
                        controller: _controller,
                        enabled: !busy,
                        autofocus: true,
                        minLines: 4,
                        maxLines: 6,
                        maxLength: 500,
                        buildCounter:
                            (
                              _, {
                              required int currentLength,
                              required bool isFocused,
                              required int? maxLength,
                            }) => null,
                        textInputAction: TextInputAction.newline,
                        style: GoogleFonts.outfit(
                          color: p.textPrimary,
                          fontSize: 14,
                          height: 1.42,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Describe your legal doubt clearly (e.g., loan settlement, agent harassment, legal notice)...',
                          hintStyle: GoogleFonts.outfit(
                            color: p.textMuted,
                            fontSize: 13.5,
                            height: 1.38,
                          ),
                          filled: true,
                          fillColor: p.canvas,
                          contentPadding: const EdgeInsets.all(14),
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
                            borderSide: BorderSide(
                              color: p.goldHighlight,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Safety Tip
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: p.accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Avoid sharing OTPs, bank passwords, or full card numbers.',
                              style: GoogleFonts.outfit(
                                color: p.textMuted,
                                fontSize: 11.5,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: OutlinedButton(
                              onPressed: busy ? null : () => _safePop(false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: p.textSecondary,
                                side: BorderSide(color: p.border),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: ElevatedButton(
                              onPressed: busy ? null : () => _submit(qProvider),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: p.primaryButtonBg,
                                foregroundColor: p.primaryButtonInk,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: busy
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: p.primaryButtonInk,
                                      ),
                                    )
                                  : Text(
                                      'Post Question',
                                      style: GoogleFonts.outfit(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Self-contained Verified Expert Answer dialog that safely owns its
/// [TextEditingController].
class _AnswerQuestionDialog extends StatefulWidget {
  final Question question;
  final String role;
  final String answeredBy;
  final bool isDark;
  final bool isEditing;
  final void Function(Answer savedAnswer) onSaved;

  const _AnswerQuestionDialog({
    required this.question,
    required this.role,
    required this.answeredBy,
    required this.isDark,
    required this.isEditing,
    required this.onSaved,
  });

  @override
  State<_AnswerQuestionDialog> createState() => _AnswerQuestionDialogState();
}

class _AnswerQuestionDialogState extends State<_AnswerQuestionDialog> {
  late final TextEditingController _controller;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.isEditing ? (widget.question.answer?.content ?? '') : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _safePop() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = HomePalette(widget.isDark);

    return Consumer<AnswerProvider>(
      builder: (_, answerProvider, __) {
        final busy = answerProvider.isLoading || _isSubmitting;
        return PopScope(
          canPop: !busy,
          child: AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: p.border),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: p.pillBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.verified_outlined,
                    size: 18,
                    color: p.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isEditing
                            ? 'Edit Expert Remark'
                            : 'Verified Expert Answer',
                        style: GoogleFonts.outfit(
                          color: p.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Posting as ${widget.answeredBy}',
                        style: GoogleFonts.outfit(
                          color: p.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: MediaQuery.sizeOf(context).width * 0.84,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: p.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        widget.question.content,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: p.textSecondary,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                    TextField(
                      controller: _controller,
                      enabled: !busy,
                      maxLines: 6,
                      minLines: 4,
                      textInputAction: TextInputAction.newline,
                      style: GoogleFonts.outfit(
                        color: p.textPrimary,
                        fontSize: 14,
                        height: 1.4,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Write clear, actionable legal guidance...',
                        hintStyle: GoogleFonts.outfit(
                          color: p.textMuted,
                          fontSize: 13.5,
                        ),
                        filled: true,
                        fillColor: p.canvas,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: p.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: p.goldHighlight,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : _safePop,
                child: Text(
                  'Cancel',
                  style: GoogleFonts.outfit(
                    color: p.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final content = _controller.text.trim();
                        if (content.isEmpty) {
                          showCustomMessage(
                            context,
                            'Please enter an answer',
                            true,
                          );
                          return;
                        }
                        setState(() => _isSubmitting = true);
                        try {
                          final ok = await answerProvider.addOrUpdateAnswer(
                            context: context,
                            questionId: widget.question.id,
                            content: content,
                            answeredBy: widget.answeredBy,
                            role: widget.role,
                            questionOwnerPhone: widget.question.phone,
                          );

                          if (!mounted) return;
                          if (ok) {
                            final saved = answerProvider.answer;
                            if (saved != null) {
                              widget.onSaved(
                                Answer(
                                  content: saved.content,
                                  answeredBy: saved.answeredBy,
                                  role: saved.role,
                                  timestamp: saved.timestamp > 0
                                      ? saved.timestamp
                                      : DateTime.now().millisecondsSinceEpoch,
                                ),
                              );
                            }
                            _safePop();
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _isSubmitting = false);
                          } else {
                            _isSubmitting = false;
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.primaryButtonBg,
                  foregroundColor: p.primaryButtonInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                ),
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: p.primaryButtonInk,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        widget.isEditing ? 'Update' : 'Publish',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
