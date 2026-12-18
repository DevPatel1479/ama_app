import 'dart:async';

import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/firebase/fcm/firebase_messaging_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class RealTimeRoleProvider with ChangeNotifier {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  int _listenerGeneration = 0;
  bool _disposed = false;

  String? _role;
  String? _debugOverrideRole;

  /// Effective role used by UI. In debug builds, returns [_debugOverrideRole]
  /// when set via [setDebugPreviewRole] without touching Firestore or storage.
  String? get role =>
      (kDebugMode && _debugOverrideRole != null) ? _debugOverrideRole : _role;

  /// The actual signed-in role (ignoring any debug UI preview override).
  String? get actualRole => _role;

  /// True only in debug builds when previewing another role's UI.
  bool get isDebugRoleOverridden => kDebugMode && _debugOverrideRole != null;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Debug-only in-memory role switch for previewing UI across roles on mobile.
  /// Never writes to Firestore, local storage, or FCM topics, and is a no-op
  /// in release builds.
  void setDebugPreviewRole(String? previewRole) {
    if (!kDebugMode) return;
    final normalized = previewRole?.trim().toLowerCase();
    _debugOverrideRole = (normalized == null || normalized.isEmpty)
        ? null
        : normalized;
    _safeNotify();
  }

  /// Start real-time listener on user document (docId = phone number)
  void startRoleListener(String userPhone) {
    final trimmedPhone = userPhone.trim();
    if (trimmedPhone.isEmpty) return;

    final int generation = ++_listenerGeneration;
    unawaited(_startRoleListenerAsync(trimmedPhone, generation));
  }

  Future<void> _startRoleListenerAsync(String userPhone, int generation) async {
    await _subscription?.cancel();
    _subscription = null;

    final savedRole = (await LocalStorageHelper.getString('userRole'))?.trim();
    if (_disposed || generation != _listenerGeneration) return;

    if (savedRole != null && savedRole.isNotEmpty && _role != savedRole) {
      _role = savedRole;
      _safeNotify();
    }

    _subscription = FirebaseFirestore.instance
        .collection('login_users')
        .doc(userPhone)
        .snapshots()
        .listen(
          (snapshot) async {
            if (_disposed || generation != _listenerGeneration) return;
            if (!snapshot.exists) return;

            final data = snapshot.data();
            final rawRole = data?['role']?.toString().trim();
            if (rawRole == null || rawRole.isEmpty) return;

            if (_role != null &&
                _role!.toLowerCase() == rawRole.toLowerCase()) {
              return;
            }

            if (_role != null) {
              final oldWeekTopic = await LocalStorageHelper.getString(
                'userWeekTopic',
              );
              await FirebaseMessagingService.instance.unsubscribeFromTopicFor(
                weekTopicValue: oldWeekTopic,
              );
            }

            if (_disposed || generation != _listenerGeneration) return;

            _role = rawRole;
            await LocalStorageHelper.saveString('userRole', rawRole);

            final weekTopic =
                (data?['week_topic']?.toString().trim() ??
                await LocalStorageHelper.getString('userWeekTopic') ??
                '');
            await FirebaseMessagingService.instance.subscribeToTopicFor(
              weekEnabled: weekTopic.isNotEmpty,
              weekEnabledValue: weekTopic,
            );

            _safeNotify();
          },
          onError: (Object error) {
            if (kDebugMode) {
              debugPrint('RealTimeRoleProvider listener error: $error');
            }
          },
        );
  }

  void setGuestRole() {
    _listenerGeneration++;
    unawaited(_subscription?.cancel());
    _subscription = null;

    _role = 'guest';
    unawaited(LocalStorageHelper.saveString('userRole', 'guest'));
    _safeNotify();
  }

  /// Activates the local store-reviewer test role without opening a Firestore
  /// listener.
  void setTesterRole() {
    _listenerGeneration++;
    unawaited(_subscription?.cancel());
    _subscription = null;

    _role = 'client';
    _safeNotify();
  }

  /// Stop listener (call on logout)
  void stop() {
    _listenerGeneration++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _role = null;
    _debugOverrideRole = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _listenerGeneration++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }
}
