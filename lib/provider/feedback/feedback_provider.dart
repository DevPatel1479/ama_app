import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:flutter/foundation.dart';

class FeedbackProvider extends ChangeNotifier {
  final ApiService _apiServices;

  FeedbackProvider({ApiService? apiService})
    : _apiServices = apiService ?? ApiService();

  bool _disposed = false;
  bool isLoading = false;
  double rating = 0.0;
  String comment = '';

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void setRating(double value) {
    rating = value;
    _safeNotify();
  }

  void setComment(String value) {
    comment = value;
    _safeNotify();
  }

  Future<bool> submitFeedback(String userId) async {
    if (isLoading) return false;
    isLoading = true;
    _safeNotify();

    try {
      final response = await _apiServices.post(Endpoints.submitFeedback, {
        'user_id': userId,
        'rate': rating,
        'feedback': comment.trim(),
      });
      final data = ApiService.tryDecodeJsonMap(response.body);
      return ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true;
    } catch (_) {
      return false;
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
