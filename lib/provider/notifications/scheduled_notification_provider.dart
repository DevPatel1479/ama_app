import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:flutter/foundation.dart';

enum ApiStatus { idle, loading, success, error }

class ScheduledNotificationProvider extends ChangeNotifier {
  final ApiService _apiService;

  ScheduledNotificationProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  ApiStatus _status = ApiStatus.idle;
  String? _errorMessage;
  String? _createdNotificationId;

  ApiStatus get status => _status;
  String? get errorMessage => _errorMessage;
  String? get createdNotificationId => _createdNotificationId;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Reset state (important for reuse)
  void reset() {
    _status = ApiStatus.idle;
    _errorMessage = null;
    _createdNotificationId = null;
    _safeNotify();
  }

  /// CREATE scheduled notification
  Future<bool> createScheduledNotification({
    required String userId,
    required List<String> topics,
    required String title,
    required String body,
    required String scheduledAtUtc,
    bool sendWeekly = false,
  }) async {
    if (_status == ApiStatus.loading) return false;
    _status = ApiStatus.loading;
    _errorMessage = null;
    _createdNotificationId = null;
    _safeNotify();

    try {
      final payload = {
        'user_id': userId,
        'topic': topics,
        'n_title': title,
        'n_body': body,
        'send_weekly': sendWeekly,
        'scheduled_at_utc': scheduledAtUtc,
      };

      final response = await _apiService.post(
        Endpoints.scheduleNotification,
        payload,
      );

      final decoded = ApiService.tryDecodeJsonMap(response.body);
      if (ApiService.isSuccessStatus(response.statusCode) &&
          decoded?['success'] == true) {
        _status = ApiStatus.success;
        _createdNotificationId = ModelParsers.asNullableString(decoded?['id']);
        _safeNotify();
        return true;
      } else {
        _status = ApiStatus.error;
        _errorMessage = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to schedule notification',
        );
        _safeNotify();
        return false;
      }
    } catch (e) {
      _status = ApiStatus.error;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to schedule notification.',
      );
      _safeNotify();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
