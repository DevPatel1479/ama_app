import 'dart:async';
import 'dart:math' as math;

import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/user_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Unified theme-aware Editorial Curtain splash screen for AMA Legal Solutions.
///
/// Choreography (~2.15s reveal + 300ms cross-dissolve, started strictly after
/// Frame 1 has painted so cold-start warmup never skips frames):
/// 1. Frame 1 paints the centered 3D AMA cube immediately at full opacity
///    (seamless handoff from the native launch icon, zero vertical divider).
/// 2. Soft diagonal champagne light beam illuminates the upper-left canvas.
/// 3. The 3D AMA cube glides smoothly left into its horizontal lockup position.
/// 4. Once the cube clears the centerline during the split, the vertical
///    burnished-gold strip grows cleanly in the gap (never cutting the logo)
///    while `AMA / LEGAL / SOLUTIONS` unmasks smoothly from behind it.
/// 5. A center-out burnished-gold hairline sweeps above `"Get Legally Insured"`
///    inside [SafeArea] (no version text).
/// 6. Calm hold phase lets the underlying destination screen mount invisibly
///    before a 300ms cross-dissolve reveals the app.
class SplashScreen extends StatefulWidget {
  /// Optional theme override for legacy wrappers, previews, or tests.
  /// When null, reads [ThemeProvider] from the widget tree.
  final bool? isDarkOverride;

  /// When false, skips internal GoRouter navigation (used when hosted by
  /// [AmaAppBootstrap] overlay or in widget tests).
  final bool autoNavigate;

  /// Optional future that must complete before the exit fade-out starts
  /// (used by [AmaAppBootstrap] so splash waits if cold-start init is slow).
  final Future<void>? readyToExit;

  /// Invoked once the split & footer animations settle into the calm hold phase
  /// so the host bootstrapper can mount the main app underneath with zero jank.
  final VoidCallback? onHoldPhaseReached;

  /// Invoked right after the 300ms exit fade-out finishes so the host can
  /// remove the splash overlay cleanly.
  final VoidCallback? onExitComplete;

  /// When true (default), waits until Flutter has rendered its first frame
  /// before starting the choreography clock so engine warmup never eats frames.
  final bool deferStartUntilFirstFrame;

  const SplashScreen({
    super.key,
    this.isDarkOverride,
    this.autoNavigate = true,
    this.readyToExit,
    this.onHoldPhaseReached,
    this.onExitComplete,
    this.deferStartUntilFirstFrame = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const Duration _revealDuration = Duration(milliseconds: 2150);
  static const Duration _exitDuration = Duration(milliseconds: 300);

  late final AnimationController _revealController;
  late final AnimationController _exitController;

  // Ambient diagonal champagne beam
  late final Animation<double> _beamOpacity;
  late final Animation<double> _beamDrift;

  // Center AMA 3D cube entrance & split slide
  late final Animation<double> _cubeOpacity;
  late final Animation<double> _cubeScale;
  late final Animation<double> _cubeSplitProgress;

  // Vertical gold divider (appears strictly during/after split)
  late final Animation<double> _dividerProgress;

  // Horizontal wordmark curtain unmask
  late final Animation<double> _wordmarkProgress;

  // Bottom SafeArea editorial hairline & tagline
  late final Animation<double> _footerLineProgress;
  late final Animation<double> _footerTextOpacity;
  late final Animation<double> _footerTextSlide;

  // Exit cross-dissolve
  late final Animation<double> _exitOpacity;
  late final Animation<double> _exitScale;

  bool _hasNavigated = false;
  bool _holdCallbackFired = false;
  Timer? _startDelayTimer;

  @override
  void initState() {
    super.initState();

    _revealController = AnimationController(
      vsync: this,
      duration: _revealDuration,
    );

    _exitController = AnimationController(vsync: this, duration: _exitDuration);

    _revealController.addListener(_checkHoldPhase);

    // 1. Diagonal warm champagne ambient light beam
    _beamOpacity =
        TweenSequence<double>([
          TweenSequenceItem(
            tween: Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).chain(CurveTween(curve: Curves.easeOut)),
            weight: 32,
          ),
          TweenSequenceItem(
            tween: Tween<double>(
              begin: 1.0,
              end: 0.72,
            ).chain(CurveTween(curve: Curves.easeInOut)),
            weight: 68,
          ),
        ]).animate(
          CurvedAnimation(
            parent: _revealController,
            curve: const Interval(0.0, 0.92),
          ),
        );

    _beamDrift = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.0, 0.96, curve: Curves.easeOutCubic),
    );

    // 2. Centered AMA cube clean fade + subtle scale entrance directly onto
    //    the blank native canvas (NO vertical divider shown yet).
    _cubeOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.0, 0.14, curve: Curves.easeOut),
    );

    _cubeScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.0, 0.16, curve: Curves.easeOutCubic),
      ),
    );

    // 3. The Split: cube glides smoothly from exact center to left lockup
    _cubeSplitProgress = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.16, 0.46, curve: Curves.easeOutCubic),
    );

    // 4. Vertical burnished-gold strip grows ONLY during/after the split
    //    (also dynamically pixel-gated on cube clearance in build).
    _dividerProgress = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.32, 0.53, curve: Curves.easeOutCubic),
    );

    // 5. Stacked wordmark unmasks smoothly out from behind the gold strip
    _wordmarkProgress = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.35, 0.65, curve: Curves.easeOutCubic),
    );

    // 6. Editorial bottom hairline + "Get Legally Insured" (no version text)
    _footerLineProgress = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.53, 0.74, curve: Curves.easeOutCubic),
    );

    _footerTextOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.56, 0.77, curve: Curves.easeOut),
    );

    _footerTextSlide = Tween<double>(begin: 12.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.56, 0.77, curve: Curves.easeOutCubic),
      ),
    );

    // 7. Smooth exit cross-dissolve
    _exitOpacity = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _exitController, curve: Curves.easeOut));

    _exitScale = Tween<double>(
      begin: 1.0,
      end: 1.022,
    ).animate(CurvedAnimation(parent: _exitController, curve: Curves.easeOut));

    if (widget.deferStartUntilFirstFrame) {
      // Wait for Frame 1 (centered AMA cube) to paint and the native launch
      // surface to settle before starting the choreography clock so cold-start
      // warmup never skips the opening frames.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _startDelayTimer = Timer(const Duration(milliseconds: 50), () {
          if (!mounted) return;
          _startSplashSequence();
        });
      });
    } else {
      _startSplashSequence();
    }
  }

  void _checkHoldPhase() {
    if (!_holdCallbackFired && _revealController.value >= 0.78) {
      _holdCallbackFired = true;
      widget.onHoldPhaseReached?.call();
    }
  }

  Future<void> _startSplashSequence() async {
    final revealFuture = _revealController.forward().orCancel.catchError(
      (_) {},
    );

    // Hosted overlay mode (used by AmaAppBootstrap in main.dart)
    if (!widget.autoNavigate) {
      if (widget.readyToExit == null && widget.onExitComplete == null) {
        return;
      }

      try {
        await Future.wait<void>([
          revealFuture,
          if (widget.readyToExit != null)
            widget.readyToExit!.catchError((_) {}),
        ]);
      } catch (e) {
        debugPrint('Splash overlay wait error: $e');
      }

      if (!mounted) return;
      if (!_holdCallbackFired) {
        _holdCallbackFired = true;
        widget.onHoldPhaseReached?.call();
      }

      await _exitController.forward().orCancel.catchError((_) {});
      if (!mounted) return;
      widget.onExitComplete?.call();
      return;
    }

    // Standalone route mode (if /splash is pushed directly via GoRouter)
    String destination = AppPathsForScreen.acceptPolicyPath;
    try {
      final initNotificationsFuture = _initNotifications();
      final destinationFuture = _resolveInitialDestination().catchError(
        (_) => AppPathsForScreen.acceptPolicyPath,
      );

      await Future.wait<void>([
        revealFuture,
        initNotificationsFuture,
        destinationFuture.then((_) {}),
      ]);

      destination = await destinationFuture;
    } catch (e) {
      debugPrint('Splash sequence fallback error: $e');
    }

    if (!mounted || _hasNavigated) return;

    final router = GoRouter.maybeOf(context);
    if (router != null &&
        router.state.uri.path != AppPathsForScreen.splashPath) {
      _hasNavigated = true;
      return;
    }

    await _exitController.forward().orCancel.catchError((_) {});

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final activeRouter = GoRouter.maybeOf(context);
      if (activeRouter != null &&
          activeRouter.state.uri.path != AppPathsForScreen.splashPath) {
        return;
      }
      context.go(destination);
    });
  }

  Future<void> _initNotifications() async {
    try {
      final bool isLoggedIn =
          await LocalStorageHelper.getBool("isUserLoggedIn") ?? false;
      if (!isLoggedIn) return;

      final String userRole =
          await LocalStorageHelper.getString("userRole") ?? "guest";
      if (userRole == "guest") return;
      if (!mounted) return;

      final provider = Provider.of<RealtimeNotificationProvider>(
        context,
        listen: false,
      );
      debugPrint("Splash: restoring notification listener for $userRole");
      await provider.restoreUnreadState();
      provider.startListening(userRole);
    } catch (e) {
      debugPrint("Splash notification init skipped: $e");
    }
  }

  Future<String> _resolveInitialDestination() async {
    final bool? isLoggedIn = await LocalStorageHelper.getBool("isUserLoggedIn");
    final bool? isGuestLoggedOut = await LocalStorageHelper.getBool(
      "isGuestLoggedOut",
    );
    final bool? isNormalUser = await LocalStorageHelper.getBool("isNormalUser");
    final bool? isPolicyAccepted = await LocalStorageHelper.getBool(
      "isAcceptedPolicy",
    );
    final String savedRole =
        (await LocalStorageHelper.getString("userRole") ?? '')
            .trim()
            .toLowerCase();

    if (isLoggedIn == true) {
      return AppPathsForScreen.userHomePath;
    }
    if (isPolicyAccepted != true) {
      return AppPathsForScreen.acceptPolicyPath;
    }
    if (isGuestLoggedOut == true || isNormalUser == true) {
      return AppPathsForScreen.logInPath;
    }

    if (savedRole == 'guest') {
      if (mounted) {
        final userProvider = context.read<UserProvider>();
        await userProvider.loadUserRole();
      }
      updateGlobalUserName("Guest User");
      updateGlobalUserEmail("guest@gmail.com");
      return AppPathsForScreen.userHomePath;
    }

    return AppPathsForScreen.logInPath;
  }

  bool _resolveIsDark(BuildContext context) {
    if (widget.isDarkOverride != null) return widget.isDarkOverride!;
    try {
      return context.watch<ThemeProvider>().isDarkMode;
    } catch (_) {
      return Theme.of(context).brightness == Brightness.dark;
    }
  }

  double _measureTextWidth(
    String text,
    TextStyle style,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    );
    try {
      painter.layout();
      return painter.width;
    } finally {
      painter.dispose();
    }
  }

  @override
  void dispose() {
    _startDelayTimer?.cancel();
    _revealController.removeListener(_checkHoldPhase);
    _revealController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = _resolveIsDark(context);
    final AppPalette palette = AppPalette(isDark);
    final Size size = MediaQuery.sizeOf(context);
    final double w = size.width;

    // Cap extreme OS text scaling on the brand lockup so horizontal alignment
    // never overflows on compact screens.
    final TextScaler lockupScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15);

    final double cubeWidth = (w * 0.175).clamp(58.0, 76.0);
    final double cubeHeight = cubeWidth * (112.0 / 120.0);
    final double dividerGap = (cubeWidth * 0.25).clamp(13.0, 18.0);
    const double dividerWidth = 1.6;
    final double dividerHeight = cubeHeight * 0.92;

    final double amaFontSize = (w * 0.053).clamp(18.5, 23.0);
    final double legalFontSize = (w * 0.046).clamp(16.0, 20.0);
    final double solutionsFontSize = (w * 0.040).clamp(14.0, 17.5);
    final double taglineFontSize = (w * 0.046).clamp(16.0, 20.5);

    final TextStyle amaStyle = GoogleFonts.outfit(
      fontSize: amaFontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: amaFontSize * 0.09,
      height: 1.08,
      color: palette.textPrimary,
    );

    final TextStyle legalStyle = GoogleFonts.outfit(
      fontSize: legalFontSize,
      fontWeight: FontWeight.w600,
      letterSpacing: legalFontSize * 0.09,
      height: 1.15,
      color: palette.textPrimary,
    );

    final TextStyle solutionsStyle = GoogleFonts.outfit(
      fontSize: solutionsFontSize,
      fontWeight: FontWeight.w600,
      letterSpacing: solutionsFontSize * 0.11,
      height: 1.18,
      color: palette.accent,
    );

    final double wordmarkWidth =
        math.max(
          _measureTextWidth('SOLUTIONS', solutionsStyle, lockupScaler),
          math.max(
            _measureTextWidth('AMA', amaStyle, lockupScaler),
            _measureTextWidth('LEGAL', legalStyle, lockupScaler),
          ),
        ) +
        4.0;

    final double totalRowWidth =
        cubeWidth + dividerGap + dividerWidth + dividerGap + wordmarkWidth;
    final double initialCubeDx = (totalRowWidth - cubeWidth) / 2.0;
    final double dividerX = cubeWidth + dividerGap;

    final Color beamGlowCore = isDark
        ? const Color.fromRGBO(242, 206, 99, 0.18)
        : const Color.fromRGBO(226, 188, 66, 0.30);
    final Color beamGlowMid = isDark
        ? const Color.fromRGBO(242, 206, 99, 0.07)
        : const Color.fromRGBO(226, 188, 66, 0.12);

    final SystemUiOverlayStyle overlayStyle = isDark
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: AnimatedBuilder(
        animation: Listenable.merge([_revealController, _exitController]),
        builder: (context, _) {
          final double splitP = _cubeSplitProgress.value;
          final double cubeDx = initialCubeDx * (1.0 - splitP);

          // Guarantee the vertical gold divider NEVER touches or cuts the
          // centered AMA cube: it stays strictly invisible until the cube's
          // right edge has cleared the divider x-coordinate, then ramps
          // smoothly in the open gap.
          final double cubeRightEdge = cubeDx + cubeWidth;
          final double clearanceRamp = ((dividerX - 1.5 - cubeRightEdge) / 6.0)
              .clamp(0.0, 1.0);
          final double effectiveDivider =
              _dividerProgress.value * clearanceRamp;

          final double wordmarkP = _wordmarkProgress.value;
          final bool isExiting =
              _exitController.isAnimating || _exitController.isCompleted;

          return IgnorePointer(
            ignoring: isExiting,
            child: Opacity(
              opacity: _exitOpacity.value,
              child: Scaffold(
                backgroundColor: palette.canvas,
                body: Transform.scale(
                  scale: _exitScale.value,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 1. Soft Diagonal Champagne Ambient Light Beam
                      Positioned(
                        top: -size.height * 0.06 + (_beamDrift.value * 44.0),
                        left: -w * 0.28 + (_beamDrift.value * w * 0.32),
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: _beamOpacity.value,
                            child: Transform.rotate(
                              angle: -24 * math.pi / 180,
                              child: Container(
                                width: w * 1.2,
                                height: size.height * 0.30,
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment.center,
                                    radius: 0.72,
                                    colors: [
                                      beamGlowCore,
                                      beamGlowMid,
                                      beamGlowCore.withValues(alpha: 0.0),
                                    ],
                                    stops: const [0.0, 0.48, 1.0],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 2. Center Dynamic Horizontal Lockup + Safe-Area Footer
                      SafeArea(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: (w * 0.075).clamp(24.0, 36.0),
                          ),
                          child: Column(
                            children: [
                              // Centered Editorial Curtain Lockup
                              Expanded(
                                child: Center(
                                  child: SizedBox(
                                    width: totalRowWidth,
                                    height: math.max(cubeHeight, 78.0),
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        // Unmasked Horizontal Wordmark (clipped strictly right of divider)
                                        Positioned(
                                          left:
                                              dividerX +
                                              dividerWidth +
                                              dividerGap,
                                          width: wordmarkWidth,
                                          child: ClipRect(
                                            child: Opacity(
                                              opacity: wordmarkP.clamp(
                                                0.0,
                                                1.0,
                                              ),
                                              child: FractionalTranslation(
                                                translation: Offset(
                                                  -1.05 * (1.0 - wordmarkP),
                                                  0.0,
                                                ),
                                                child: MediaQuery(
                                                  data: MediaQuery.of(context)
                                                      .copyWith(
                                                        textScaler:
                                                            lockupScaler,
                                                      ),
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        'AMA',
                                                        style: amaStyle,
                                                      ),
                                                      Text(
                                                        'LEGAL',
                                                        style: legalStyle,
                                                      ),
                                                      Text(
                                                        'SOLUTIONS',
                                                        style: solutionsStyle,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Vertical Burnished-Gold Strip (hidden until cube clears divider)
                                        Positioned(
                                          left: dividerX,
                                          child: Opacity(
                                            key: const ValueKey(
                                              'splash_gold_divider',
                                            ),
                                            opacity: effectiveDivider,
                                            child: Transform.scale(
                                              scaleY: effectiveDivider,
                                              child: Container(
                                                width: dividerWidth,
                                                height: dividerHeight,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                                      palette.goldHighlight
                                                          .withValues(
                                                            alpha: 0.0,
                                                          ),
                                                      palette.goldHighlight,
                                                      palette.goldHighlight
                                                          .withValues(
                                                            alpha: 0.0,
                                                          ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // 3D AMA Cube Emblem (fades in cleanly dead-center, then glides left)
                                        Positioned(
                                          left: cubeDx,
                                          child: Opacity(
                                            key: const ValueKey(
                                              'splash_ama_cube',
                                            ),
                                            opacity: _cubeOpacity.value,
                                            child: Transform.scale(
                                              scale: _cubeScale.value,
                                              child: SizedBox(
                                                width: cubeWidth,
                                                height: cubeHeight,
                                                child: CustomPaint(
                                                  painter: AmaCubeLogoPainter(
                                                    isDark: isDark,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // 3. Editorial Footer (Centered Gold Hairline + Tagline, no version)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 22.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.scale(
                                      scaleX: _footerLineProgress.value,
                                      alignment: Alignment.center,
                                      child: Opacity(
                                        opacity: _footerLineProgress.value,
                                        child: Container(
                                          width: double.infinity,
                                          height: 1.0,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                palette.border.withValues(
                                                  alpha: 0.0,
                                                ),
                                                palette.border,
                                                palette.accent,
                                                palette.border,
                                                palette.border.withValues(
                                                  alpha: 0.0,
                                                ),
                                              ],
                                              stops: const [
                                                0.0,
                                                0.2,
                                                0.5,
                                                0.8,
                                                1.0,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Opacity(
                                      opacity: _footerTextOpacity.value,
                                      child: Transform.translate(
                                        offset: Offset(
                                          0,
                                          _footerTextSlide.value,
                                        ),
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text: 'Get ',
                                                style: GoogleFonts.outfit(
                                                  fontSize: taglineFontSize,
                                                  fontWeight: FontWeight.w400,
                                                  fontStyle: FontStyle.italic,
                                                  color: palette.textPrimary,
                                                ),
                                              ),
                                              TextSpan(
                                                text: 'Legally Insured',
                                                style: GoogleFonts.outfit(
                                                  fontSize: taglineFontSize,
                                                  fontWeight: FontWeight.w600,
                                                  fontStyle: FontStyle.italic,
                                                  color: palette.accent,
                                                ),
                                              ),
                                            ],
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Crisp pure-vector renderer for the official AMA Legal Solutions 3D isometric
/// cube (burnished-gold top & split-right facets + 4 horizontal folio bars +
/// geometric `AMA` monogram cutout). Uses zero `saveLayer` allocations and zero
/// async font dependencies so Frame 1 renders instantaneously across Impeller
/// and Skia and matches the native Android vector splash drawable pixel-for-pixel.
class AmaCubeLogoPainter extends CustomPainter {
  final bool isDark;

  const AmaCubeLogoPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 120.0;
    final double sy = size.height / 112.0;

    final Color canvasColor = isDark
        ? const Color(0xFF121417)
        : const Color(0xFFFBF7EE);
    final Color frontColor = isDark
        ? const Color(0xFFECE7DF)
        : const Color(0xFF2D2319);
    final Color goldStart = isDark
        ? const Color(0xFFF6D878)
        : const Color(0xFFE8BE3B);
    final Color goldMid = isDark
        ? const Color(0xFFF2CE63)
        : const Color(0xFFE2BC42);
    final Color goldEnd = isDark
        ? const Color(0xFFC89922)
        : const Color(0xFFBD8C11);

    // 1. Top burnished-gold parallelogram
    final Path topFace = Path()
      ..moveTo(8 * sx, 23 * sy)
      ..lineTo(41 * sx, 7 * sy)
      ..lineTo(110 * sx, 7 * sy)
      ..lineTo(77 * sx, 23 * sy)
      ..close();

    final Paint topPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [goldStart, goldEnd],
      ).createShader(Rect.fromLTWH(8 * sx, 7 * sy, 102 * sx, 16 * sy));
    canvas.drawPath(topFace, topPaint);

    // 2. Front block (4 folio bars + solid lower block)
    final Paint frontPaint = Paint()..color = frontColor;
    for (final double y in const [29.0, 36.0, 43.0, 50.0]) {
      canvas.drawRect(
        Rect.fromLTWH(8 * sx, y * sy, 69 * sx, 4.2 * sy),
        frontPaint,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(8 * sx, 57.2 * sy, 69 * sx, 49.5 * sy),
      frontPaint,
    );

    // 3. Geometric "AMA" monogram cutout (matches ic_splash_cube.xml identically)
    final Paint cutoutPaint = Paint()..color = canvasColor;

    final Path leftA = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(9 * sx, 107.2 * sy)
      ..lineTo(16.2 * sx, 82 * sy)
      ..lineTo(21.2 * sx, 82 * sy)
      ..lineTo(28.4 * sx, 107.2 * sy)
      ..lineTo(23.5 * sx, 107.2 * sy)
      ..lineTo(22.0 * sx, 101.5 * sy)
      ..lineTo(15.4 * sx, 101.5 * sy)
      ..lineTo(13.9 * sx, 107.2 * sy)
      ..close()
      ..moveTo(16.5 * sx, 97.4 * sy)
      ..lineTo(20.9 * sx, 97.4 * sy)
      ..lineTo(18.7 * sx, 88.6 * sy)
      ..close();

    final Path centerM = Path()
      ..moveTo(31.0 * sx, 107.2 * sy)
      ..lineTo(31.0 * sx, 82 * sy)
      ..lineTo(36.6 * sx, 82 * sy)
      ..lineTo(42.5 * sx, 97.6 * sy)
      ..lineTo(48.4 * sx, 82 * sy)
      ..lineTo(54.0 * sx, 82 * sy)
      ..lineTo(54.0 * sx, 107.2 * sy)
      ..lineTo(49.4 * sx, 107.2 * sy)
      ..lineTo(49.4 * sx, 90.4 * sy)
      ..lineTo(44.3 * sx, 103.6 * sy)
      ..lineTo(40.7 * sx, 103.6 * sy)
      ..lineTo(35.6 * sx, 90.4 * sy)
      ..lineTo(35.6 * sx, 107.2 * sy)
      ..close();

    final Path rightA = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(56.6 * sx, 107.2 * sy)
      ..lineTo(63.8 * sx, 82 * sy)
      ..lineTo(68.8 * sx, 82 * sy)
      ..lineTo(76.0 * sx, 107.2 * sy)
      ..lineTo(71.1 * sx, 107.2 * sy)
      ..lineTo(69.6 * sx, 101.5 * sy)
      ..lineTo(63.0 * sx, 101.5 * sy)
      ..lineTo(61.5 * sx, 107.2 * sy)
      ..close()
      ..moveTo(64.1 * sx, 97.4 * sy)
      ..lineTo(68.5 * sx, 97.4 * sy)
      ..lineTo(66.3 * sx, 88.6 * sy)
      ..close();

    canvas.drawPath(leftA, cutoutPaint);
    canvas.drawPath(centerM, cutoutPaint);
    canvas.drawPath(rightA, cutoutPaint);

    // 4. Right split burnished-gold facets (diagonal gap)
    final Paint rightPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldStart, goldMid, goldEnd],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(82 * sx, 11 * sy, 30 * sx, 96 * sy));

    final Path rightUpper = Path()
      ..moveTo(84.5 * sx, 24.5 * sy)
      ..lineTo(111.5 * sx, 11 * sy)
      ..lineTo(111.5 * sx, 77 * sy)
      ..close();

    final Path rightLower = Path()
      ..moveTo(82.5 * sx, 32.5 * sy)
      ..lineTo(108.5 * sx, 87.5 * sy)
      ..lineTo(82.5 * sx, 106.5 * sy)
      ..close();

    canvas.drawPath(rightUpper, rightPaint);
    canvas.drawPath(rightLower, rightPaint);
  }

  @override
  bool shouldRepaint(covariant AmaCubeLogoPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}
