import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;

class NotificationReadStateProvider extends ChangeNotifier {
  static const _key = 'has_new_notification';

  bool _disposed = false;
  bool _hasNewNotification = false;

  bool get hasNewNotification => _hasNewNotification;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> loadNotificationStatus() async {
    _hasNewNotification = await LocalStorageHelper.getBool(_key) ?? false;
    _safeNotify();
  }

  Future<void> setNewNotification(bool value) async {
    _hasNewNotification = value;
    try {
      await LocalStorageHelper.saveBool(_key, value);
    } catch (_) {}
    _safeNotify();
  }

  Future<void> clearNotification() async {
    _hasNewNotification = false;
    try {
      await LocalStorageHelper.saveBool(_key, false);
    } catch (_) {}
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
