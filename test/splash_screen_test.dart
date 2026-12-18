import 'dart:async';

import 'package:ama_legal_solutions/screens/onboarding/splash_screen.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildTestApp({required bool isDark}) {
    return MaterialApp(
      home: SplashScreen(isDarkOverride: isDark, autoNavigate: false),
    );
  }

  testWidgets(
    'Editorial Curtain paints centered cube on Frame 1 and hides gold divider until split clears it',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestApp(isDark: false));

      final dividerFinder = find.byKey(const ValueKey('splash_gold_divider'));
      final cubeFinder = find.byKey(const ValueKey('splash_ama_cube'));

      expect(dividerFinder, findsOneWidget);
      expect(cubeFinder, findsOneWidget);

      // Frame 1: centered cube visible immediately, gold divider hidden
      expect(tester.widget<Opacity>(dividerFinder).opacity, 0.0);

      // Allow the 50ms post-first-frame settle timer + first ticker start frame
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();

      // Early centered hold & early split (t = 250ms, 500ms, 650ms): divider still hidden
      for (final step in const [250, 250, 150]) {
        await tester.pump(Duration(milliseconds: step));
        expect(
          tester.widget<Opacity>(dividerFinder).opacity,
          0.0,
          reason:
              'Divider must not appear while logo is centered or crossing it',
        );
      }

      // After split completes (t = 2200ms): divider fully visible & cleanly separated
      await tester.pump(const Duration(milliseconds: 1600));

      final double finalDividerOpacity = tester
          .widget<Opacity>(dividerFinder)
          .opacity;
      expect(finalDividerOpacity, greaterThan(0.95));

      final double cubeRight = tester.getTopRight(cubeFinder).dx;
      final double dividerLeft = tester.getTopLeft(dividerFinder).dx;
      expect(
        cubeRight,
        lessThan(dividerLeft),
        reason: 'Cube must sit completely to the left of the gold divider',
      );

      // Official lockup & tagline present, version label removed
      expect(find.text('AMA'), findsOneWidget);
      expect(find.text('LEGAL'), findsOneWidget);
      expect(find.text('SOLUTIONS'), findsOneWidget);
      expect(find.textContaining('Legally Insured'), findsOneWidget);
      expect(find.textContaining('v1.0.9'), findsNothing);
    },
  );

  testWidgets(
    'Hosted overlay mode (MaterialApp.builder) fires hold callback, waits for readyToExit, and dissolves cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final readyToExit = Completer<void>();
      bool holdReached = false;
      bool exitCompleted = false;

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          color: Colors.transparent,
          theme: buildAppTheme(isDark: false).copyWith(
            scaffoldBackgroundColor: Colors.transparent,
            canvasColor: Colors.transparent,
          ),
          builder: (context, _) => SplashScreen(
            isDarkOverride: false,
            autoNavigate: false,
            readyToExit: readyToExit.future,
            onHoldPhaseReached: () => holdReached = true,
            onExitComplete: () => exitCompleted = true,
          ),
        ),
      );

      // Allow the 50ms post-first-frame settle timer + ticker start frame
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();

      // Advance past hold threshold (0.78 * 2150ms ≈ 1677ms)
      await tester.pump(const Duration(milliseconds: 1750));
      expect(holdReached, isTrue);
      expect(exitCompleted, isFalse);

      // Reveal completes, still waiting on readyToExit
      await tester.pump(const Duration(milliseconds: 500));
      expect(exitCompleted, isFalse);

      // Signal app mounted underneath -> 300ms cross-dissolve completes
      readyToExit.complete();
      await tester.pump(); // starts _exitController ticker
      await tester.pump(); // records ticker startTime
      await tester.pump(const Duration(milliseconds: 350));
      expect(exitCompleted, isTrue);
    },
  );

  testWidgets(
    'SplashScreen renders both Espresso Refined Light and Night Desk Dark without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1560);
      tester.view.devicePixelRatio = 2.0; // compact 360x780 viewport
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Light theme canvas check
      await tester.pumpWidget(buildTestApp(isDark: false));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2200));
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        const Color(0xFFFBF7EE),
      );
      expect(find.textContaining('v1.0.9'), findsNothing);

      // Dark theme canvas check
      await tester.pumpWidget(buildTestApp(isDark: true));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2200));
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        const Color(0xFF121417),
      );
      expect(find.textContaining('v1.0.9'), findsNothing);

      // Clean unmount
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
