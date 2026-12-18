import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart'
    show AppPathsForScreen;
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show WidgetsBinding;

bool get isRouterReady {
  if (!isAppRouterInitialized) return false;
  final ctx = appRouter.routerDelegate.navigatorKey.currentContext;
  return ctx != null && ctx.mounted;
}

String? pendingDeepLink;

class NotificationNavigation {
  static String? buildUriFromData(Map<String, dynamic> data) {
    final type = data['type']?.toString().trim();
    final questionId = data['questionId']?.toString().trim();
    final commentId = data['commentId']?.toString().trim();

    if (type == 'ama_comment' &&
        questionId != null &&
        questionId.isNotEmpty &&
        commentId != null &&
        commentId.isNotEmpty) {
      return Uri(
        path: AppPathsForScreen.amaPath,
        queryParameters: {'questionId': questionId, 'commentId': commentId},
      ).toString();
    }

    if (type == 'ama_answer' && questionId != null && questionId.isNotEmpty) {
      return Uri(
        path: AppPathsForScreen.amaPath,
        queryParameters: {'questionId': questionId},
      ).toString();
    }

    if (type == 'query_resolved' || type == 'query_update') {
      return AppPathsForScreen.notificationPath;
    }

    return null;
  }

  static void handle(Map<String, dynamic> data) {
    final uri = buildUriFromData(data);
    if (uri == null) {
      if (kDebugMode) {
        debugPrint('NotificationNavigation: unhandled type ${data['type']}');
      }
      return;
    }

    if (!isRouterReady) {
      pendingDeepLink = uri;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isRouterReady) {
          AppNavigation.openDeepLink(uri);
        } else {
          pendingDeepLink = uri;
        }
      });
    }
  }
}
