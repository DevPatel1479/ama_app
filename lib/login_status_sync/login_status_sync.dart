import 'dart:async';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';

class LoginStatusSyncService {
  static bool _initialized = false;

  static void reset() {
    _initialized = false;
  }

  static void syncLoginStatusIfNeeded(String phone) {
    final trimmedPhone = phone.trim();
    if (_initialized || trimmedPhone.isEmpty) return;
    _initialized = true;

    unawaited(_performSync(trimmedPhone));
  }

  static Future<void> _performSync(String phone) async {
    try {
      final isLoggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      if (!isLoggedIn) {
        _initialized = false;
        return;
      }

      final isInserted =
          await LocalStorageHelper.getBool('isLogInStatusInserted') ?? false;
      if (isInserted) return;

      final synced = await updateLoginStatus(phone: phone, logout: false);
      if (synced) {
        await LocalStorageHelper.saveBool('isLogInStatusInserted', true);
      } else {
        _initialized = false;
      }
    } catch (_) {
      _initialized = false;
    }
  }

  static Future<bool> updateLoginStatus({
    required String phone,
    required bool logout,
  }) async {
    final trimmedPhone = phone.trim();
    if (trimmedPhone.isEmpty || Endpoints.baseUrl.isEmpty) return false;
    try {
      final response = await ApiService().post(Endpoints.loginStatus, {
        'phone': trimmedPhone,
        'logout': logout,
      });
      return ApiService.isSuccessStatus(response.statusCode);
    } catch (_) {
      return false;
    }
  }
}
