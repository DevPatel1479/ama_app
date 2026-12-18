// lib/utils/global_notifiers.dart
import 'package:ama_legal_solutions/provider/notifications/notification_read_state_provider.dart';
import 'package:flutter/foundation.dart';

/// Private notifier (cannot be accessed outside this file)
final ValueNotifier<String?> _userNameNotifier = ValueNotifier(null);

final ValueNotifier<String?> _userEmailNotifier = ValueNotifier(null);

/// Public read-only interface
ValueListenable<String?> get globalUserName => _userNameNotifier;

ValueListenable<String?> get globalEmail => _userEmailNotifier;

/// Safely updates the global user display name
void updateGlobalUserName(String? newName) {
  _userNameNotifier.value = newName;
}

/// Safely updates the global user email
void updateGlobalUserEmail(String? newEmail) {
  _userEmailNotifier.value = newEmail;
}

/// Clear on logout (instantly reflects in UI)
void clearGlobals() {
  _userNameNotifier.value = null;
  _userEmailNotifier.value = null;
}

final NotificationReadStateProvider notificationReadStateProvider =
    NotificationReadStateProvider();
