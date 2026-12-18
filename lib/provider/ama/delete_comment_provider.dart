import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/delete_comment_response.dart';
import 'package:flutter/foundation.dart';

class DeleteCommentProvider extends ChangeNotifier {
  final ApiService _apiService;

  DeleteCommentProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isDeleting = false;
  bool get isDeleting => _isDeleting;

  String? _deletingCommentId;
  String? get deletingCommentId => _deletingCommentId;

  String? _error;
  String? get error => _error;

  DeleteCommentResponse? _response;
  DeleteCommentResponse? get response => _response;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool isDeletingComment(String commentId) =>
      _isDeleting && _deletingCommentId == commentId;

  /// DELETE COMMENT
  Future<bool> deleteComment({
    required String questionId,
    required String commentId,
    required String role,
  }) async {
    if (_isDeleting) return false;
    _isDeleting = true;
    _deletingCommentId = commentId;
    _error = null;
    _safeNotify();

    try {
      final body = {
        'questionId': questionId,
        'commentId': commentId,
        'role': role,
      };

      final res = await _apiService.delete(Endpoints.deleteComment, body);
      final data = ApiService.tryDecodeJsonMap(res.body);

      if (data != null) {
        _response = DeleteCommentResponse.fromJson(data);
      }

      if (ApiService.isSuccessStatus(res.statusCode)) {
        return true;
      } else {
        _error = ApiService.extractErrorMessage(res, fallback: 'Delete failed');
        return false;
      }
    } catch (e) {
      _error = ApiService.friendlyError(e, fallback: 'Delete failed');
      return false;
    } finally {
      _isDeleting = false;
      _deletingCommentId = null;
      _safeNotify();
    }
  }

  void clear() {
    _response = null;
    _error = null;
    _deletingCommentId = null;
    _isDeleting = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
