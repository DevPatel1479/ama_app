import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/delete_question_response.dart';
import 'package:flutter/foundation.dart';

class DeleteQuestionProvider extends ChangeNotifier {
  final ApiService _apiService;

  DeleteQuestionProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isDeleting = false;
  bool get isDeleting => _isDeleting;

  String? _deletingQuestionId;
  String? get deletingQuestionId => _deletingQuestionId;

  String? _error;
  String? get error => _error;

  DeleteQuestionResponse? _response;
  DeleteQuestionResponse? get response => _response;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool isDeletingQuestion(String questionId) =>
      _isDeleting && _deletingQuestionId == questionId;

  /// DELETE QUESTION
  Future<bool> deleteQuestion({
    required String questionId,
    required String role,
  }) async {
    if (_isDeleting) return false;
    _isDeleting = true;
    _deletingQuestionId = questionId;
    _error = null;
    _safeNotify();

    try {
      final body = {'questionId': questionId, 'role': role};
      final res = await _apiService.delete(Endpoints.deleteQuestion, body);
      final data = ApiService.tryDecodeJsonMap(res.body);

      if (data != null) {
        _response = DeleteQuestionResponse.fromJson(data);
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
      _deletingQuestionId = null;
      _safeNotify();
    }
  }

  void clear() {
    _response = null;
    _error = null;
    _deletingQuestionId = null;
    _isDeleting = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
