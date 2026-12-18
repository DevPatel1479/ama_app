import 'dart:async' show Timer;
import 'dart:io' show Platform;

import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/quick_contact_button.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/images/realtime_image_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/realtime_notification_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_router.dart' show routeObserver;
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_header.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_sections.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;
import 'package:url_launcher/url_launcher.dart';

class RealtimeImageCarousel extends StatefulWidget {
  final String type;
  final double? height;
  final bool isLight;
  final void Function(int index)? onBannerTap;

  const RealtimeImageCarousel({
    super.key,
    required this.type,
    this.height,
    this.isLight = false,
    this.onBannerTap,
  });

  @override
  State<RealtimeImageCarousel> createState() => _RealtimeImageCarouselState();
}

class _RealtimeImageCarouselState extends State<RealtimeImageCarousel>
    with RouteAware {
  late final PageController _controller;
  Timer? _timer;
  int _current = 0;
  ModalRoute<dynamic>? _subscribedRoute;

  final Map<String, double> _aspectRatios = {};
  final Map<String, (ImageStream, ImageStreamListener)> _resolvingStreams = {};

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 1.0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<RealtimeImageProvider>().listenImages(widget.type);
      _startAutoSlide();
    });
  }

  void _ensureAspectRatio(String url) {
    if (url.isEmpty ||
        _aspectRatios.containsKey(url) ||
        _resolvingStreams.containsKey(url)) {
      return;
    }

    final stream = CachedNetworkImageProvider(
      url,
    ).resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        final w = info.image.width;
        final h = info.image.height;
        if (w > 0 && h > 0) {
          final ratio = (w / h).clamp(1.2, 3.2);
          if (synchronousCall) {
            _aspectRatios[url] = ratio;
          } else if (mounted && _aspectRatios[url] != ratio) {
            setState(() => _aspectRatios[url] = ratio);
          }
        }
        if (synchronousCall) {
          Future.microtask(() {
            stream.removeListener(listener);
            _resolvingStreams.remove(url);
          });
        } else {
          stream.removeListener(listener);
          _resolvingStreams.remove(url);
        }
      },
      onError: (_, __) {
        Future.microtask(() {
          stream.removeListener(listener);
          _resolvingStreams.remove(url);
        });
      },
    );
    _resolvingStreams[url] = (stream, listener);
    stream.addListener(listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        routeObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      routeObserver.subscribe(this, route);
    }
  }

  void _startAutoSlide() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_controller.hasClients) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;

      final provider = context.read<RealtimeImageProvider>();
      final images = provider.imagesByType[widget.type] ?? const [];
      if (images.length <= 1) return;

      final nextPage = (_current + 1) % images.length;
      _controller.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void didPushNext() {
    _timer?.cancel();
  }

  @override
  void didPopNext() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<RealtimeImageProvider>().listenImages(widget.type);
      setState(() => _current = 0);
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
      _startAutoSlide();
    });
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    for (final entry in _resolvingStreams.values) {
      entry.$1.removeListener(entry.$2);
    }
    _resolvingStreams.clear();
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = !widget.isLight;
    final p = HomePalette(isDark);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width * 0.92;
        final double fallbackHeight =
            widget.height ?? (itemWidth / 2.0).clamp(130.0, 220.0);

        return Consumer<RealtimeImageProvider>(
          builder: (_, provider, __) {
            final images = provider.imagesByType[widget.type] ?? const [];
            if (provider.isLoadingFor(widget.type) && images.isEmpty) {
              return _shimmer(p, fallbackHeight);
            }
            if (provider.error != null && images.isEmpty) {
              return _errorBox(p, fallbackHeight);
            }
            if (images.isEmpty) return const SizedBox.shrink();

            for (final img in images) {
              _ensureAspectRatio(img.url);
            }

            final safeIndex = _current.clamp(0, images.length - 1);
            final currentRatio = _aspectRatios[images[safeIndex].url];
            final double targetHeight = currentRatio != null
                ? (itemWidth / currentRatio).clamp(100.0, 260.0)
                : fallbackHeight;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: targetHeight,
                  child: PageView.builder(
                    onPageChanged: (index) {
                      setState(() => _current = index);
                      _startAutoSlide();
                    },
                    controller: _controller,
                    itemCount: images.length,
                    itemBuilder: (_, index) {
                      final img = images[index];

                      return Center(
                        child: CachedNetworkImage(
                          imageUrl: img.url,
                          imageBuilder: (context, imageProvider) => ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: widget.onBannerTap == null
                                    ? null
                                    : () => widget.onBannerTap!(index),
                                child: Image(
                                  image: imageProvider,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          placeholder: (context, url) => ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Shimmer.fromColors(
                              baseColor: p.shimmerBase,
                              highlightColor: p.shimmerHighlight,
                              child: Container(
                                width: itemWidth,
                                height: targetHeight,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            width: itemWidth,
                            height: targetHeight,
                            decoration: BoxDecoration(
                              color: p.surfaceAlt,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: p.textMuted,
                              size: 36,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (images.length > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(images.length, (i) {
                      final active = safeIndex == i;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 20 : 7,
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: active
                              ? (isDark ? p.accent : p.textPrimary)
                              : p.textPrimary.withValues(alpha: 0.22),
                        ),
                      );
                    }),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _shimmer(HomePalette p, double height) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Widget _errorBox(HomePalette p, double height) {
    return Container(
      width: double.infinity,
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(Icons.broken_image_outlined, color: p.textMuted, size: 36),
    );
  }
}

class DarkHomeScreen extends StatefulWidget {
  const DarkHomeScreen({super.key});

  @override
  State<DarkHomeScreen> createState() => _DarkHomeScreenState();
}

class _DarkHomeScreenState extends State<DarkHomeScreen> {
  final ValueNotifier<bool> _isScrolled = ValueNotifier(false);

  String? userName;
  String? userRole;
  String? userEmail;
  String? userPhone;

  @override
  void initState() {
    super.initState();
    fetchUserNameAndRole();
    _initNotifications();
  }

  @override
  void dispose() {
    _isScrolled.dispose();
    super.dispose();
  }

  void _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return;
    _isScrolled.value = notification.metrics.pixels > 4;
  }

  Future<void> fetchUserNameAndRole() async {
    final fetchedName = await getUserName();
    final fetchedRole = await getUserRole();
    final fetchedEmail = await getUserEmail();
    final fetchedPhone = await getUserPhone();

    if (!mounted) return;

    setState(() {
      userName = fetchedName;
      userRole = fetchedRole;
      userEmail = fetchedEmail;
      userPhone = fetchedPhone;
    });
    // Reopen the feature a guest was trying to use before signing in.
    openPendingPostAuthRedirect(context, fetchedRole);
    final provider = Provider.of<ProfileProvider>(context, listen: false);
    final effectiveRole = (fetchedRole ?? '').trim();
    final effectivePhone = (fetchedPhone ?? '').trim();
    if (effectiveRole.isNotEmpty &&
        effectiveRole.toLowerCase() != "guest" &&
        effectivePhone.isNotEmpty) {
      provider.fetchProfilePhoto(
        context,
        phone: effectivePhone,
        role: effectiveRole,
      );
    }
  }

  Future<void> _initNotifications() async {
    final isLoggedIn =
        await LocalStorageHelper.getBool("isUserLoggedIn") ?? false;
    if (!isLoggedIn) return;

    final role = await LocalStorageHelper.getString("userRole") ?? "guest";
    if (role.toLowerCase() == "guest") return;
    if (!mounted) return;

    final provider = Provider.of<RealtimeNotificationProvider>(
      context,
      listen: false,
    );
    await provider.restoreUnreadState();
    provider.startListening(role);
  }

  @override
  Widget build(BuildContext context) {
    const p = HomePalette(true);
    final topInset = MediaQuery.of(context).padding.top;
    final contentBottomPadding = bottomNavClearance(context);
    const double headerHeight = 56;

    final effectiveRole =
        context.watch<RealTimeRoleProvider>().role ?? userRole;

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      backgroundColor: p.canvas,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(headerHeight),
        child: ValueListenableBuilder<bool>(
          valueListenable: _isScrolled,
          builder: (context, scrolled, _) => AppBar(
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: p.canvas.withValues(alpha: 0.96),
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            systemOverlayStyle: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 1,
                color: scrolled ? p.headerBorder : Colors.transparent,
              ),
            ),
            titleSpacing: 0,
            toolbarHeight: headerHeight,
            title: HomeHeaderBar(
              isDark: true,
              userName: userName,
              userEmail: userEmail,
              userPhone: userPhone,
              userRole: effectiveRole,
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _handleScroll(n);
                return false;
              },
              child: RefreshIndicator(
                color: p.accent,
                backgroundColor: p.surface,
                edgeOffset: topInset + headerHeight + 8,
                onRefresh: () => refreshHomeData(context, fetchUserNameAndRole),
                child: SingleChildScrollView(
                  key: const PageStorageKey("home_scroll"),
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    HomeSpace.side,
                    topInset + headerHeight + 14,
                    HomeSpace.side,
                    contentBottomPadding,
                  ),
                  child: HomeSections(isDark: true, userName: userName),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CustomBottomNav(),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> openViewMoreReviews() async {
  try {
    if (Platform.isAndroid) {
      const reviewsUrl =
          'https://play.google.com/store/apps/details?id=com.ama.ama_legal_solutions&showAllReviews=true';
      await launchUrl(
        Uri.parse(reviewsUrl),
        mode: LaunchMode.externalApplication,
      );
    } else if (Platform.isIOS) {
      const reviewsUrl =
          'https://apps.apple.com/in/app/ama-legal-solutions/id6755156186?see-all=reviews';
      await launchUrl(
        Uri.parse(reviewsUrl),
        mode: LaunchMode.externalApplication,
      );
    }
  } catch (e) {
    debugPrint('openViewMoreReviews failed: $e');
  }
}
