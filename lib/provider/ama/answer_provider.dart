import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/answer_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:flutter/material.dart';

class AnswerProvider with ChangeNotifier {
  final ApiService _apiService;

  AnswerProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  AnswerModel? _answer;
  AnswerModel? get answer => _answer;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Add or update answer. Clears stale [_answer] before request and returns
  /// `true` only when the backend confirms success.
  Future<bool> addOrUpdateAnswer({
    required BuildContext context,
    required String questionId,
    required String content,
    required String answeredBy,
    required String role,
    required String questionOwnerPhone,
  }) async {
    if (_isLoading) return false;
    _isLoading = true;
    _answer = null;
    _safeNotify();

    try {
      final response = await _apiService.post(Endpoints.addAnswer(questionId), {
        'content': content.trim(),
        'answeredBy': answeredBy,
        'role': role,
        'questionOwnerPhone': questionOwnerPhone,
      });

      final data = ApiService.tryDecodeJsonMap(response.body);
      final answerMap = ModelParsers.asMap(data?['answer']);
      if (ApiService.isSuccessStatus(response.statusCode) &&
          answerMap != null) {
        _answer = AnswerModel.fromJson(answerMap);
        if (context.mounted) {
          showCustomMessage(
            context,
            (data?['message'] ?? 'Answer added successfully').toString(),
            false,
          );
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to add answer',
            ),
            true,
          );
        }
        return false;
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(e, fallback: 'Failed to add answer.'),
          true,
        );
      }
      return false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Clear stored answer
  void clearAnswer() {
    _answer = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
