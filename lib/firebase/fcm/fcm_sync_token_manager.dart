import 'dart:async';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/firebase/fcm/firebase_messaging_service.dart';
import 'package:flutter/foundation.dart';

class FcmSyncTokenManager {
  static final FcmSyncTokenManager _instance = FcmSyncTokenManager._internal();

  factory FcmSyncTokenManager() => _instance;

  FcmSyncTokenManager._internal();

  bool _isSyncing = false;

  /// Fire-and-forget startup sync
  void start() {
    if (_isSyncing) return;
    unawaited(_syncInitialToken());
  }

  /// ---------------------------
  /// INITIAL TOKEN SYNC
  /// ---------------------------
  Future<void> _syncInitialToken() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      final isLoggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      if (!isLoggedIn) return;

      final role = (await LocalStorageHelper.getString('userRole') ?? 'guest')
          .trim()
          .toLowerCase();
      if (role.isEmpty || role == 'guest') return;

      final storedToken = await LocalStorageHelper.getString('fcmToken');
      final currentToken = await FirebaseMessagingService.instance
          .getCurrentFcmToken();

      if (currentToken == null || currentToken.isEmpty) {
        return;
      }

      if (storedToken == currentToken) {
        return;
      }

      final synced = await _sendTokenToBackend(currentToken, role);
      if (synced) {
        await LocalStorageHelper.saveString('fcmToken', currentToken);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM initial sync failed: $e');
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<bool> _sendTokenToBackend(String token, String role) async {
    final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
        .trim();
    if (phone.isEmpty || Endpoints.baseUrl.isEmpty) return false;

    final userId = '${role}_$phone';
    try {
      final response = await ApiService().post(Endpoints.storeFcmToken, {
        'user_id': userId,
        'fcm_token': token,
      });
      return ApiService.isSuccessStatus(response.statusCode);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM token store failed: $e');
      }
      return false;
    }
  }
}
