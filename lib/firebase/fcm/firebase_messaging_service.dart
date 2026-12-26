import 'dart:async';
import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/firebase/firebase_options.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:ama_legal_solutions/utils/notification_navigation_helper.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color, WidgetsFlutterBinding;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const String kAmaNotificationChannelId = 'ama_legal_solutions_channel';
const String kAmaNotificationChannelName = 'AMA Legal Solutions';
const String kAmaNotificationChannelDescription =
    'Notifications for AMA Legal Solutions app';

/// AMA gold; keep in sync with `ama_notification_color` in Android colors.xml.
const Color kAmaNotificationColor = Color(0xFFD19F2A);

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      try {
        if (!dotenv.isInitialized) {
          await dotenv.load(fileName: 'app.env');
        }
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } catch (_) {
        await Firebase.initializeApp();
      }
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('FCM background Firebase init warning: $e');
    }
  }

  try {
    await LocalStorageHelper.saveBool('has_unread_notification', true);
    await LocalStorageHelper.saveBool('has_new_notification', true);
  } catch (e) {
    if (kDebugMode) {
      debugPrint('FCM background state save warning: $e');
    }
  }
}

class FirebaseMessagingService {
  static FirebaseMessagingService? _instance;
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;

  FirebaseMessagingService._();

  static FirebaseMessagingService get instance {
    _instance ??= FirebaseMessagingService._();
    return _instance!;
  }

  /// Update FCM token when refreshed.
  Future<void> updateFcmTokenOnServer(String newToken) async {
    if (newToken.trim().isEmpty || Endpoints.baseUrl.isEmpty) return;
    try {
      final isLoggedIn =
          await LocalStorageHelper.getBool('isUserLoggedIn') ?? false;
      if (!isLoggedIn) return;

      final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
          .trim();
      final userRole = (await LocalStorageHelper.getString('userRole') ?? '')
          .trim()
          .toLowerCase();

      if (phone.isEmpty || userRole.isEmpty || userRole == 'guest') {
        return;
      }

      final response = await ApiService().put(Endpoints.updateFcmToken, {
        'user_id': '${userRole}_$phone',
        'fcm_token': newToken,
      });

      if (ApiService.isSuccessStatus(response.statusCode)) {
        await LocalStorageHelper.saveString('fcmToken', newToken);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating refreshed FCM token: $e');
      }
    }
  }

  /// Initialize Firebase messaging and request permissions (idempotent).
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _initializeLocalNotifications();

      final bool permissionGranted = await _requestNotificationPermission();

      // Always register foreground/open listeners & initial message handling
      // even if foreground notification permission is later toggled in settings.
      if (permissionGranted) {
        await _firebaseMessaging.setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = _firebaseMessaging.onTokenRefresh.listen(
        (newToken) async {
          await updateFcmTokenOnServer(newToken);
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('FCM onTokenRefresh error: $error');
          }
        },
      );

      await _onMessageSub?.cancel();
      _onMessageSub = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('FCM onMessage error: $error');
          }
        },
      );

      await _onMessageOpenedAppSub?.cancel();
      _onMessageOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleBackgroundMessage,
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('FCM onMessageOpenedApp error: $error');
          }
        },
      );

      _initialized = true;

      final RemoteMessage? initialMessage = await _firebaseMessaging
          .getInitialMessage();
      if (initialMessage != null) {
        _handleInitialMessage(initialMessage);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing Firebase Messaging: $e');
      }
    }
  }

  Future<String?> getCurrentFcmToken() async {
    try {
      return await _firebaseMessaging.getToken();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error getting FCM token: $e');
      }
      return null;
    }
  }

  Future<bool> _requestNotificationPermission() async {
    try {
      final NotificationSettings settings = await _firebaseMessaging
          .requestPermission(
            alert: true,
            announcement: false,
            badge: true,
            carPlay: false,
            criticalAlert: false,
            provisional: false,
            sound: true,
          );

      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error requesting notification permission: $e');
      }
      return false;
    }
  }

  Future<bool> isNotificationPermissionGranted() async {
    try {
      final NotificationSettings settings = await _firebaseMessaging
          .getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    return _requestNotificationPermission();
  }

  Future<AuthorizationStatus> getNotificationPermissionStatus() async {
    try {
      final NotificationSettings settings = await _firebaseMessaging
          .getNotificationSettings();
      return settings.authorizationStatus;
    } catch (_) {
      return AuthorizationStatus.denied;
    }
  }

  Future<void> _initializeLocalNotifications() async {
    try {
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@drawable/ic_stat_ama_notification');

      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      const InitializationSettings initializationSettings =
          InitializationSettings(
            android: initializationSettingsAndroid,
            iOS: initializationSettingsIOS,
          );

      await _localNotifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        kAmaNotificationChannelId,
        kAmaNotificationChannelName,
        description: kAmaNotificationChannelDescription,
        importance: Importance.max,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error initializing local notifications: $e');
      }
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    unawaited(notificationReadStateProvider.setNewNotification(true));
    unawaited(LocalStorageHelper.saveBool('has_unread_notification', true));
    unawaited(_showLocalNotification(message));
  }

  void _handleBackgroundMessage(RemoteMessage message) {
    unawaited(notificationReadStateProvider.setNewNotification(true));
    NotificationNavigation.handle(message.data);
  }

  void _handleInitialMessage(RemoteMessage message) {
    unawaited(notificationReadStateProvider.setNewNotification(true));
    NotificationNavigation.handle(message.data);
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    try {
      final title =
          (message.data['title']?.toString().trim().isNotEmpty == true
              ? message.data['title'].toString()
              : null) ??
          message.notification?.title ??
          'AMA Connect';
      final body =
          (message.data['body']?.toString().trim().isNotEmpty == true
              ? message.data['body'].toString()
              : null) ??
          message.notification?.body ??
          'New notification';

      final AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            kAmaNotificationChannelId,
            kAmaNotificationChannelName,
            channelDescription: kAmaNotificationChannelDescription,
            importance: Importance.max,
            priority: Priority.high,
            showWhen: true,
            icon: '@drawable/ic_stat_ama_notification',
            color: kAmaNotificationColor,
            styleInformation: BigTextStyleInformation(body),
          );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          );

      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      final notificationId =
          (message.messageId?.hashCode ??
              DateTime.now().millisecondsSinceEpoch) &
          0x7fffffff;

      await _localNotifications.show(
        notificationId,
        title,
        body,
        platformChannelSpecifics,
        payload: jsonEncode(message.data),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error showing local notification: $e');
      }
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        NotificationNavigation.handle(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Notification payload decode failed: $e');
      }
    }
  }

  String? _topicForRole(String role) {
    switch (role.trim().toLowerCase()) {
      case 'client':
        return 'all_clients';
      case 'advocate':
        return 'all_advocates';
      case 'user':
        return 'all_users';
      case 'legal_expert':
        return 'all_legal_experts';
      case 'admin':
        return 'all_admins';
      default:
        return null;
    }
  }

  Future<void> subscribeToTopicFor({
    bool weekEnabled = false,
    String weekEnabledValue = '',
  }) async {
    try {
      final userRole = await LocalStorageHelper.getString('userRole');
      if (userRole == null || userRole.trim().isEmpty) return;

      final topic = _topicForRole(userRole);
      if (topic == null) return;

      final trimmedWeek = weekEnabledValue.trim();
      if (weekEnabled && trimmedWeek.isNotEmpty) {
        await _firebaseMessaging.subscribeToTopic(trimmedWeek);
      }
      await _firebaseMessaging.subscribeToTopic(topic);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error subscribing to FCM topic: $e');
      }
    }
  }

  Future<void> unsubscribeFromTopicFor({String? weekTopicValue}) async {
    try {
      final userRole = await LocalStorageHelper.getString('userRole');
      if (userRole == null || userRole.trim().isEmpty) return;

      final topic = _topicForRole(userRole);
      final trimmedWeek =
          (weekTopicValue ??
                  await LocalStorageHelper.getString('userWeekTopic') ??
                  '')
              .trim();

      if (trimmedWeek.isNotEmpty) {
        await _firebaseMessaging.unsubscribeFromTopic(trimmedWeek);
      }
      if (topic != null) {
        await _firebaseMessaging.unsubscribeFromTopic(topic);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error unsubscribing from FCM topic: $e');
      }
    }
  }

  Future<String?> generateFcmToken() async {
    try {
      final String? token = await _firebaseMessaging.getToken();
      if (token == null || token.isEmpty) return null;
      await LocalStorageHelper.saveString('fcmToken', token);
      return token;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error generating FCM token: $e');
      }
      return null;
    }
  }
}
