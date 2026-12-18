import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart'
    show LocalStorageHelper;
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/notification_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class NotificationProvider with ChangeNotifier {
  final ApiService _apiService;

  NotificationProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSending = false;
  bool get isSending => _isSending;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  int? _lastOpenedNotificationTime;
  int? get lastOpenedNotificationTime => _lastOpenedNotificationTime;

  final List<NotificationModel> _notifications = [];
  List<NotificationModel> get notifications => _notifications;
  bool _hasFetchedLastSeen = false;
  String? _lastDocId;
  final int _limit = 10;
  bool _hasMore = true;
  bool get hasMore => _hasMore;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> fetchLastOpenedNotificationTime({required String phone}) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await _apiService.post(Endpoints.lastSeenNotification, {
        'phone': trimmed,
      });

      if (ApiService.isSuccessStatus(response.statusCode)) {
        final data = ApiService.tryDecodeJsonMap(response.body);
        if (data?['success'] == true) {
          _lastOpenedNotificationTime = ModelParsers.asNullableInt(
            data?['lastOpenedNotificationTime'],
          );
          _hasFetchedLastSeen = true;
          _safeNotify();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to fetch last opened time: $e');
      }
    }
  }

  Future<void> updateLastOpenedNotificationTime({required String phone}) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await _apiService.post(Endpoints.markNotificationSeen, {
        'phone': trimmed,
      });
      if (ApiService.isSuccessStatus(response.statusCode)) {
        _lastOpenedNotificationTime =
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
        _safeNotify();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to update last opened time: $e');
      }
    }
  }

  /// Send notification to specific topic or role. Returns `true` on success.
  Future<bool> sendNotification({
    required BuildContext context,
    required String userId,
    required String topic,
    required String title,
    required String body,
    List<String>? topics,
    bool sendWeekly = false,
  }) async {
    if (_isSending || _isLoading) return false;
    _isSending = true;
    _isLoading = true;
    _safeNotify();

    try {
      final response = await _apiService
          .post(Endpoints.sendTopicNotifications, {
            'user_id': userId,
            'topic': topic.isEmpty ? topics : topic,
            'n_title': title,
            'n_body': body,
            if (sendWeekly) 'send_weekly': true,
          });

      final data = ApiService.tryDecodeJsonMap(response.body);
      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true) {
        if (context.mounted) {
          showCustomMessage(
            context,
            (data?['message'] ?? 'Notification sent!').toString(),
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
              fallback: 'Failed to send notification',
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
          ApiService.friendlyError(e, fallback: 'Failed to send notification.'),
          true,
        );
      }
      return false;
    } finally {
      _isSending = false;
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Fetch notifications with proper pagination, URL encoding, and error state.
  Future<void> fetchNotifications({
    required BuildContext context,
    required String role,
    bool loadMore = false,
  }) async {
    if (_isLoading) return;
    if (loadMore && !_hasMore) return;

    _isLoading = true;
    _errorMessage = null;
    if (!loadMore) {
      _lastDocId = null;
      _notifications.clear();
      _hasMore = true;
    }
    _safeNotify();

    try {
      final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
          .trim();

      if (!_hasFetchedLastSeen && phone.isNotEmpty) {
        await fetchLastOpenedNotificationTime(phone: phone);
        _hasFetchedLastSeen = true;
      }

      final queryParams = <String, String>{
        'limit': _limit.toString(),
        if (phone.isNotEmpty) 'phone': phone,
        if (_lastDocId != null && _lastDocId!.isNotEmpty)
          'lastDocId': _lastDocId!,
      };
      final url =
          '${Endpoints.getNotifications(role)}?${Uri(queryParameters: queryParams).query}';

      final response = await _apiService.get(url);

      if (ApiService.isSuccessStatus(response.statusCode)) {
        final data = ApiService.tryDecodeJsonMap(response.body);
        if (data?['success'] == true) {
          final newNotifications = ModelParsers.asMapList(
            data?['data'],
          ).map(NotificationModel.fromMap).toList();

          _lastDocId = ModelParsers.asNullableString(data?['lastDocId']);
          _hasMore = ModelParsers.asBool(data?['hasMore']);

          final existingIds = _notifications.map((n) => n.id).toSet();
          final uniqueNew = newNotifications
              .where((n) => !existingIds.contains(n.id))
              .toList();

          _notifications.addAll(uniqueNew);
        } else {
          final msg = ApiService.extractErrorMessage(
            response,
            fallback: 'No notifications found',
          );
          _errorMessage = msg;
          _hasMore = false;
          if (context.mounted) {
            showCustomMessage(context, msg, true);
          }
        }
      } else {
        final msg = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load notifications.',
        );
        _errorMessage = msg;
        if (context.mounted) {
          showCustomMessage(context, msg, true);
        }
      }
    } catch (e) {
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to load notifications.',
      );
      _errorMessage = msg;
      if (context.mounted) {
        showCustomMessage(context, msg, true);
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  bool get hasUnreadNotifications {
    if (_notifications.isEmpty) return false;
    if (_lastOpenedNotificationTime == null) return true;

    final lastOpenedSec = _lastOpenedNotificationTime! > 1000000000000
        ? _lastOpenedNotificationTime! ~/ 1000
        : _lastOpenedNotificationTime!;
    return _notifications.any((n) {
      final notifSec = n.timestamp > 1000000000000
          ? n.timestamp ~/ 1000
          : n.timestamp;
      return notifSec > lastOpenedSec;
    });
  }

  void clearNotifications() {
    _notifications.clear();
    _hasMore = true;
    _lastDocId = null;
    _isLoading = false;
    _errorMessage = null;
    _hasFetchedLastSeen = false;
    _lastOpenedNotificationTime = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
