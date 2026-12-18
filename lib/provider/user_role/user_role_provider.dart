import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:flutter/foundation.dart';

class UserProvider with ChangeNotifier {
  bool _disposed = false;
  String? _role;

  String? get role => _role;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> loadUserRole() async {
    final storedRole = await LocalStorageHelper.getString('userRole');
    _role = storedRole?.trim().toLowerCase();
    _safeNotify();
  }

  void setRole(String role) {
    _role = role.trim().toLowerCase();
    _safeNotify();
  }

  void clearRole() {
    _role = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
