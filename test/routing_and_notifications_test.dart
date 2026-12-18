import 'package:ama_legal_solutions/config/constants/form_data.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_router.dart';
import 'package:ama_legal_solutions/screens/features/services/services_catalog_meta.dart';
import 'package:ama_legal_solutions/utils/notification_navigation_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('evaluateAppRedirect route guards', () {
    test('returns null while auth state is not initialized', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.adminAmaLeadsPath,
          isInitialized: false,
          isLoggedIn: false,
        ),
        isNull,
      );
    });

    test('redirects logged-in user away from login screen to home', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.logInPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'client',
        ),
        AppPathsForScreen.userHomePath,
      );
    });

    test('always redirects legacy getStarted route away to login or home', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.getStartedPath,
          isInitialized: true,
          isLoggedIn: false,
          effectiveRole: 'guest',
        ),
        AppPathsForScreen.logInPath,
      );
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.getStartedPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'client',
        ),
        AppPathsForScreen.userHomePath,
      );
    });

    test('allows guest role to navigate to login screen', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.logInPath,
          isInitialized: true,
          isLoggedIn: false,
          effectiveRole: 'guest',
        ),
        isNull,
      );
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.logInPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'guest',
        ),
        isNull,
      );
    });

    test('restricts admin-only paths to admin role', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.adminAmaLeadsPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'user',
        ),
        AppPathsForScreen.userHomePath,
      );
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.adminAmaLeadsPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'admin',
        ),
        isNull,
      );
    });

    test('restricts staff leads path to admin/advocate/legal_expert', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.amaLeadsPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'client',
        ),
        AppPathsForScreen.userHomePath,
      );
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.amaLeadsPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'advocate',
        ),
        isNull,
      );
    });

    test('redirects guests away from authenticated non-guest screens', () {
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.overviewCaseDeskPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'guest',
        ),
        AppPathsForScreen.logInPath,
      );
      expect(
        evaluateAppRedirect(
          location: AppPathsForScreen.overviewCaseDeskPath,
          isInitialized: true,
          isLoggedIn: true,
          effectiveRole: 'client',
        ),
        isNull,
      );
    });
  });

  group('NotificationNavigation.buildUriFromData', () {
    test('handles string and int IDs safely for AMA and query payloads', () {
      expect(
        NotificationNavigation.buildUriFromData({
          'type': 'ama_comment',
          'questionId': 42,
          'commentId': 99,
        }),
        '${AppPathsForScreen.amaPath}?questionId=42&commentId=99',
      );
      expect(
        NotificationNavigation.buildUriFromData({
          'type': 'ama_answer',
          'questionId': 'q_abc',
        }),
        '${AppPathsForScreen.amaPath}?questionId=q_abc',
      );
      expect(
        NotificationNavigation.buildUriFromData({'type': 'query_resolved'}),
        AppPathsForScreen.notificationPath,
      );
      expect(
        NotificationNavigation.buildUriFromData({'type': 'ama_answer'}),
        isNull,
      );
      expect(
        NotificationNavigation.buildUriFromData({'type': 'unknown'}),
        isNull,
      );
    });
  });

  group('ServiceCatalogMeta & FormData regressions', () {
    test('Arbitration and Litigation do not falsely match IT & Cyber Law', () {
      final arbitration = ServiceCatalogMeta.forTitle('Arbitration Law');
      final litigation = ServiceCatalogMeta.forTitle('Litigation');
      final itCyber = ServiceCatalogMeta.forTitle('IT & Cyber Law');

      expect(itCyber.icon, Icons.shield_outlined);
      expect(arbitration.icon, Icons.handshake_outlined);
      expect(litigation.icon, Icons.account_balance_outlined);
    });

    test('FormData indianStates and indianCities have unique entries', () {
      expect(
        FormData.indianStates.toSet().length,
        FormData.indianStates.length,
      );
      expect(
        FormData.indianCities.toSet().length,
        FormData.indianCities.length,
      );
    });
  });
}
