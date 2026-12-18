import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/notifcation_history_model.dart';
import 'package:flutter/foundation.dart';

class NotificationHistoryProvider extends ChangeNotifier {
  final ApiService _apiService;

  NotificationHistoryProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool isLoading = false;
  bool isPaginating = false;
  bool hasMore = true;
  String? errorMessage;
  List<NotificationHistoryModel> notifications = [];
  int? _adminLastOpenedNotificationTime;

  int? get adminLastOpenedNotificationTime => _adminLastOpenedNotificationTime;

  /// Cursor-based pagination
  String? _lastTimestamp;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Reset before fresh fetch or on logout
  void reset({bool keepLastOpened = true, bool setLoading = false}) {
    notifications.clear();
    hasMore = true;
    _lastTimestamp = null;
    errorMessage = null;
    isLoading = setLoading;
    isPaginating = false;
    if (!keepLastOpened) {
      _adminLastOpenedNotificationTime = null;
    }
    _safeNotify();
  }

  Future<void> adminFetchLastOpenedNotificationTime({
    required String phone,
  }) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await _apiService.post(
        Endpoints.adminLastSeenNotification,
        {'phone': trimmed},
      );
      if (ApiService.isSuccessStatus(response.statusCode)) {
        final data = ApiService.tryDecodeJsonMap(response.body);
        if (data?['success'] == true) {
          _adminLastOpenedNotificationTime = ModelParsers.asNullableInt(
            data?['adminLastOpenedNotificationTime'],
          );
          _safeNotify();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to fetch admin last opened time: $e');
      }
    }
  }

  Future<void> adminUpdateLastOpenedNotificationTime({
    required String phone,
  }) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await _apiService.post(Endpoints.adminMarkNotification, {
        'phone': trimmed,
      });
      if (ApiService.isSuccessStatus(response.statusCode)) {
        _adminLastOpenedNotificationTime =
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
        _safeNotify();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to update admin last opened time: $e');
      }
    }
  }

  /// Fetch User Notification History with cursor pagination & race guards
  Future<void> fetchUserNotificationHistory(
    String userId, {
    bool loadMore = false,
  }) async {
    if (userId.trim().isEmpty) return;
    if (isLoading || isPaginating || (loadMore && !hasMore)) return;

    errorMessage = null;
    if (loadMore) {
      isPaginating = true;
      _safeNotify();
    } else {
      reset(keepLastOpened: true, setLoading: true);
    }

    try {
      const int pageSize = 10;

      final queryParams = <String, String>{
        'pageSize': pageSize.toString(),
        if (_lastTimestamp != null && _lastTimestamp!.isNotEmpty)
          'lastTimestamp': _lastTimestamp!,
      };

      final url =
          '${Endpoints.getNotificationHistory(userId)}?${Uri(queryParameters: queryParams).query}';

      final response = await _apiService.get(url);
      final body = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) &&
          body?['success'] == true) {
        final fetched = ModelParsers.asMapList(
          body?['data'],
        ).map(NotificationHistoryModel.fromJson).toList();

        if (!loadMore) {
          notifications = fetched;
        } else {
          final existingIds = notifications.map((n) => n.id).toSet();
          final newItems = fetched
              .where((n) => !existingIds.contains(n.id))
              .toList();
          notifications.addAll(newItems);
        }

        final nextCursor = ModelParsers.asNullableString(body?['nextCursor']);
        _lastTimestamp = nextCursor;
        hasMore =
            fetched.length == pageSize &&
            nextCursor != null &&
            nextCursor.isNotEmpty;
      } else {
        errorMessage = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load notification history.',
        );
        hasMore = false;
      }
    } catch (e) {
      errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load notification history.',
      );
      hasMore = false;
    } finally {
      isLoading = false;
      isPaginating = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
