import 'dart:async';

import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class RealtimeNotificationProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  StreamSubscription<QuerySnapshot>? _subscription;
  bool _disposed = false;

  bool _hasUnread = false;
  bool get hasUnread => _hasUnread;

  bool _listenerStarted = false;
  String? _role;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Restore unread flag from local storage
  Future<void> restoreUnreadState() async {
    try {
      final stored =
          await LocalStorageHelper.getBool('has_unread_notification') ?? false;
      if (_hasUnread != stored) {
        _hasUnread = stored;
        _safeNotify();
      }
    } catch (_) {}
  }

  void onRoleChanged(String? role) {
    final normalized = role?.trim().toLowerCase();

    if (normalized == null || normalized.isEmpty || normalized == 'guest') {
      stopListening();
      unawaited(clearUnread());
      return;
    }

    startListening(normalized);
  }

  /// Start listening to Firestore for new notifications
  void startListening(String role) {
    final normalized = role.trim().toLowerCase();
    if (normalized.isEmpty || normalized == 'guest' || normalized == 'admin') {
      stopListening();
      return;
    }

    if (_role == normalized && _subscription != null) return;

    stopListening();
    _role = normalized;
    _listenerStarted = false;

    final path = _firestore
        .collection('notifications')
        .doc(normalized)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(1);

    _subscription = path.snapshots().listen(
      (snapshot) async {
        if (_disposed) return;

        if (!_listenerStarted) {
          _listenerStarted = true;
          return;
        }

        final addedDocs = snapshot.docChanges.where(
          (change) => change.type == DocumentChangeType.added,
        );

        if (addedDocs.isNotEmpty) {
          _hasUnread = true;
          _safeNotify();
          try {
            await LocalStorageHelper.saveBool('has_unread_notification', true);
          } catch (_) {}
        }
      },
      onError: (Object e) {
        if (kDebugMode) {
          debugPrint('RealtimeNotificationProvider listener error: $e');
        }
      },
    );
  }

  /// Clear unread flag
  Future<void> clearUnread() async {
    _hasUnread = false;
    _safeNotify();
    try {
      await LocalStorageHelper.saveBool('has_unread_notification', false);
    } catch (_) {}
  }

  /// Stop listening
  void stopListening() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _role = null;
    _listenerStarted = false;
  }

  @override
  void dispose() {
    _disposed = true;
    stopListening();
    super.dispose();
  }
}
