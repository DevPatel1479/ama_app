import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/comments_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:flutter/material.dart';

class CommentProvider extends ChangeNotifier {
  final ApiService apiService;
  bool _disposed = false;
  bool _isSending = false;
  bool get isSending => _isSending;
  int _fetchRequestToken = 0;

  CommentProvider({required this.apiService});

  TextEditingController commentController = TextEditingController();
  final List<Comment> _comments = [];
  List<Comment> get comments => _comments;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasMore = true;
  bool get hasMore => _hasMore;

  String? _lastVisible;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  int _commentsCount = 0;
  int get commentsCount => _commentsCount;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void clearExistingComments() {
    _comments.clear();
    _lastVisible = null;
    _hasMore = true;
    _errorMessage = null;
    _safeNotify();
  }

  /// Fetch comments for a question (supports pagination & safe question switching)
  Future<void> fetchComments(
    String questionId, {
    int limit = 10,
    bool reset = false,
  }) async {
    if (!reset && (_isLoading || !_hasMore)) return;

    final int requestToken = ++_fetchRequestToken;
    _isLoading = true;
    _errorMessage = null;

    if (reset) {
      _comments.clear();
      _lastVisible = null;
      _hasMore = true;
    }
    _safeNotify();

    try {
      final body = <String, dynamic>{
        'questionId': questionId,
        'limit': limit,
        if (_lastVisible != null && _lastVisible!.isNotEmpty)
          'lastVisible': _lastVisible,
      };

      final response = await apiService.post(Endpoints.getComments, body);
      if (requestToken != _fetchRequestToken) return;

      final data = ApiService.tryDecodeJsonMap(response.body);
      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final fetchedComments = ModelParsers.asMapList(
          data['comments'],
        ).map(Comment.fromMap).toList();

        if (fetchedComments.isNotEmpty) {
          _lastVisible = ModelParsers.asNullableString(data['lastVisible']);
          final existingIds = _comments.map((c) => c.id).toSet();
          _comments.addAll(
            fetchedComments.where((c) => !existingIds.contains(c.id)),
          );
        }

        if (fetchedComments.length < limit ||
            _lastVisible == null ||
            _lastVisible!.isEmpty) {
          _hasMore = false;
        }
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load comments.',
        );
        _hasMore = false;
      }
    } catch (e) {
      if (requestToken != _fetchRequestToken) return;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load comments.',
      );
      _hasMore = false;
    } finally {
      if (requestToken == _fetchRequestToken) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  /// Add a comment using ApiService
  Future<bool> postComment({
    required BuildContext context,
    required String questionId,
    required String content,
    required String commentedBy,
    String? profileImgUrl,
    String? userRole,
    String? phone,
  }) async {
    if (content.trim().isEmpty) {
      if (context.mounted) {
        showCustomMessage(context, 'Comment cannot be empty', true);
      }
      return false;
    }

    if (_isSending) return false;

    _isSending = true;
    _safeNotify();

    try {
      final body = {
        'content': content.trim(),
        'commentedBy': commentedBy,
        'profileImgUrl': profileImgUrl,
        'userRole': userRole,
        'phone': phone,
        'questionId': questionId,
      };

      final response = await apiService.post(Endpoints.addComments, body);
      final data =
          ApiService.tryDecodeJsonMap(response.body) ?? <String, dynamic>{};

      if (ApiService.isSuccessStatus(response.statusCode)) {
        _comments.insert(0, Comment.fromMap(data));
        _commentsCount++;
        _safeNotify();
        if (context.mounted) {
          showCustomMessage(context, 'Comment posted successfully', false);
        }
        return true;
      } else {
        final serverMsg = (data['error'] ?? data['message'] ?? '')
            .toString()
            .trim();
        final message = response.statusCode == 429
            ? (serverMsg.isNotEmpty
                  ? serverMsg
                  : 'Comment limit reached. Try again after 4 hours.')
            : (serverMsg.isNotEmpty ? serverMsg : 'Failed to post comment');
        if (context.mounted) {
          showCustomMessage(context, message, true);
        }
        return false;
      }
    } catch (_) {
      if (context.mounted) {
        showCustomMessage(
          context,
          'Could not post comment. Please check your connection and try again.',
          true,
        );
      }
      return false;
    } finally {
      _isSending = false;
      _safeNotify();
    }
  }

  /// Fetch the total comments count for a question
  Future<void> fetchCommentsCount(String questionId) async {
    try {
      final url = Endpoints.getCommentsCount(questionId);
      final response = await apiService.get(url);
      if (ApiService.isSuccessStatus(response.statusCode)) {
        final data = ApiService.tryDecodeJsonMap(response.body);
        if (data != null) {
          _commentsCount = ModelParsers.asInt(data['commentsCount']);
          _safeNotify();
        }
      }
    } catch (_) {}
  }

  void clear() {
    _fetchRequestToken++;
    _comments.clear();
    commentController.clear();
    _lastVisible = null;
    _hasMore = true;
    _commentsCount = 0;
    _errorMessage = null;
    _isLoading = false;
    _isSending = false;
    _safeNotify();
  }

  void removeCommentLocally(String commentId) {
    final before = _comments.length;
    _comments.removeWhere((c) => c.id == commentId);
    if (_comments.length != before) {
      _commentsCount = _commentsCount > 0 ? _commentsCount - 1 : 0;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    commentController.dispose();
    super.dispose();
  }
}
