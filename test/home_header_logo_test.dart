import 'dart:ui' as ui;

import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationProvider extends ChangeNotifier
    implements RealtimeNotificationProvider {
  @override
  bool get hasUnread => false;

  @override
  Future<void> clearUnread() async {}

  @override
  void onRoleChanged(String? role) {}

  @override
  Future<void> restoreUnreadState() async {}

  @override
  void startListening(String role) {}

  @override
  void stopListening() {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'HomeHeaderBar loads official light and dark AMA cube assets cleanly without overflow',
    (tester) async {
      SharedPreferences.setMockInitialValues({'isDarkMode': false});
      final themeProvider = await ThemeProvider.create();

      // Verify both bundled PNG assets exist and decode with official 1.15 aspect ratio.
      await tester.runAsync(() async {
        for (final assetPath in const [
          AppAssets.amaLogoLight,
          AppAssets.amaLogoDark,
        ]) {
          final data = await rootBundle.load(assetPath);
          expect(data.lengthInBytes, greaterThan(1000));
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          final frame = await codec.getNextFrame();
          final aspect = frame.image.width / frame.image.height;
          expect(aspect, closeTo(1.15, 0.02));
          frame.image.dispose();
          codec.dispose();
        }
      });

      tester.view.physicalSize = const Size(720, 1560);
      tester.view.devicePixelRatio = 2.0; // compact 360px width
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Widget buildHeader({required bool isDark}) {
        return MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<RealTimeRoleProvider>(
              create: (_) => RealTimeRoleProvider(),
            ),
            ChangeNotifierProvider<RealtimeNotificationProvider>(
              create: (_) => _FakeNotificationProvider(),
            ),
            ChangeNotifierProvider<ProfileProvider>(
              create: (_) => ProfileProvider(),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                titleSpacing: 0,
                toolbarHeight: 56,
                title: HomeHeaderBar(isDark: isDark),
              ),
            ),
          ),
        );
      }

      // Light mode renders official brown & gold cube asset.
      await tester.pumpWidget(buildHeader(isDark: false));
      await tester.pump();
      final lightLogoFinder = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == AppAssets.amaLogoLight,
      );
      expect(lightLogoFinder, findsOneWidget);
      expect(find.text('AMA LEGAL'), findsOneWidget);
      expect(find.text('SOLUTIONS'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Dark mode renders official dark-theme cube asset.
      await tester.pumpWidget(buildHeader(isDark: true));
      await tester.pump();
      final darkLogoFinder = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == AppAssets.amaLogoDark,
      );
      expect(darkLogoFinder, findsOneWidget);
      expect(find.text('AMA LEGAL'), findsOneWidget);
      expect(find.text('SOLUTIONS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
