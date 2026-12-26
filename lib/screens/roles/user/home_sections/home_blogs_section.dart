import 'dart:async' show Timer;
import 'dart:convert';
import 'dart:io';
import 'package:ama_legal_solutions/routes/app_router.dart' show routeObserver;
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

class HomeBlogPost {
  final String title;
  final String url;
  final String category;
  final DateTime? publishedAt;
  final String? imageUrl;

  const HomeBlogPost({
    required this.title,
    required this.url,
    required this.category,
    this.publishedAt,
    this.imageUrl,
  });

  HomeBlogPost copyWith({
    String? title,
    String? url,
    String? category,
    DateTime? publishedAt,
    String? imageUrl,
  }) {
    return HomeBlogPost(
      title: title ?? this.title,
      url: url ?? this.url,
      category: category ?? this.category,
      publishedAt: publishedAt ?? this.publishedAt,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'url': url,
    'category': category,
    if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
    if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
  };

  factory HomeBlogPost.fromJson(Map<String, dynamic> json) {
    final rawUrl = (json['url'] ?? json['slug'] ?? '').toString().trim();
    final resolvedUrl = rawUrl.startsWith('http')
        ? rawUrl
        : rawUrl.startsWith('/blog/')
        ? 'https://www.amalegalsolutions.com$rawUrl'
        : rawUrl.isNotEmpty
        ? 'https://www.amalegalsolutions.com/blog/$rawUrl'
        : 'https://www.amalegalsolutions.com/blog';
    final title = (json['title'] ?? '').toString().trim();
    final rawCat = (json['category'] ?? '').toString().trim();
    final rawDate =
        (json['publishedAt'] ??
                json['date'] ??
                json['createdAt'] ??
                json['created_at'] ??
                '')
            .toString()
            .trim();
    final rawImage =
        (json['imageUrl'] ??
                json['image'] ??
                json['coverImage'] ??
                json['cover_image'] ??
                json['thumbnail'] ??
                '')
            .toString()
            .trim();
    return HomeBlogPost(
      title: title,
      url: resolvedUrl,
      category: rawCat.isNotEmpty
          ? rawCat
          : HomeBlogsRepository.inferCategory(title, resolvedUrl),
      publishedAt: rawDate.isNotEmpty ? DateTime.tryParse(rawDate) : null,
      imageUrl: HomeBlogsRepository.normalizeImageUrl(rawImage),
    );
  }
}

/// Fetches the top 4 newest blogs (and their cover images) from
/// amalegalsolutions.com using stale-while-revalidate caching:
/// - Displays the last cached top 4 instantaneously on screen open.
/// - Revalidates in the background whenever the cache is older than 15 min
///   (or immediately on pull-to-refresh).
/// - Uses `BLOGS_API_URL` from `app.env` if configured, otherwise parses the
///   live public listing at https://www.amalegalsolutions.com/blog with exact
///   `<time>` publish dates sorted newest-first and paired cover images.
/// Strictly read-only — never touches any database.
class HomeBlogsRepository {
  static const String blogIndexUrl = 'https://www.amalegalsolutions.com/blog';
  static const String _cacheKey = 'home_blogs_cache_v3';
  static const String _cacheTsKey = 'home_blogs_cache_ts_v3';
  static const Duration _refreshInterval = Duration(minutes: 15);
  static const int _maxItems = 4;

  static List<HomeBlogPost>? _memoryCache;
  static DateTime? _memoryCachedAt;
  static Future<List<HomeBlogPost>>? _inFlight;

  static final ValueNotifier<List<HomeBlogPost>> notifier =
      ValueNotifier<List<HomeBlogPost>>(fallbackPosts);

  /// Latest verified articles and cover images from
  /// https://www.amalegalsolutions.com/blog used instantaneously on first
  /// offline launch until the live fetch returns.
  static final List<HomeBlogPost> fallbackPosts = [
    HomeBlogPost(
      title: 'Legal Emergency: Navigating Your Rights and Options in 2026',
      url: 'https://www.amalegalsolutions.com/blog/legal-emergency',
      category: 'Legal Rights',
      publishedAt: DateTime(2026, 11, 19),
      imageUrl:
          'https://firebasestorage.googleapis.com/v0/b/amalegalsolutionss.firebasestorage.app/o/blog-images%2F1795081868768_generated.png?alt=media&token=49e296b0-6a12-454d-b0a7-af23fff07c3e',
    ),
    HomeBlogPost(
      title: 'Bank Appointed Its Own Arbitrator for My Loan: What Should I Do?',
      url:
          'https://www.amalegalsolutions.com/blog/bank-appointed-its-own-arbitrator-for-my-loan-what-to-do',
      category: 'Banking & Arbitration',
      publishedAt: DateTime(2026, 11, 18),
      imageUrl:
          'https://firebasestorage.googleapis.com/v0/b/amalegalsolutionss.firebasestorage.app/o/blog-images%2F1795004326474_bank_appointed_its_own_arbitrator_for_my_loan_what_to_do_hero.jpg?alt=media&token=87833be8-c06e-4c06-9a33-ffff01ddf724',
    ),
    HomeBlogPost(
      title:
          'Is Will Registration Mandatory in India? Registration Charges, Process and Documents (2026)',
      url:
          'https://www.amalegalsolutions.com/blog/is-will-registration-mandatory-in-india-registration-charges-process-and-documents-2027',
      category: 'Property & Estate',
      publishedAt: DateTime(2026, 11, 10),
      imageUrl:
          'https://firebasestorage.googleapis.com/v0/b/amalegalsolutionss.firebasestorage.app/o/blog-images%2F1794293689086_generated.png?alt=media&token=49040308-581c-4287-8aa6-2b71d4ea1480',
    ),
    HomeBlogPost(
      title:
          'Legal Notice for Recovery of Money - Process, Format & Cost (2026)',
      url:
          'https://www.amalegalsolutions.com/blog/legal-notice-for-recovery-of-money-process-format-cost',
      category: 'Money Recovery',
      publishedAt: DateTime(2026, 11, 10),
      imageUrl:
          'https://firebasestorage.googleapis.com/v0/b/amalegalsolutionss.firebasestorage.app/o/blog-images%2F1794292972000_generated.png?alt=media&token=b7c5bd65-aa8e-467b-b442-54907f7d5b69',
    ),
  ];

  static String inferCategory(String title, String url) {
    final hay = '${title.toLowerCase()} ${url.toLowerCase()}';
    if (hay.contains('settlement') ||
        hay.contains('debt') ||
        hay.contains('cibil') ||
        hay.contains('credit') ||
        hay.contains('nbfc')) {
      return 'Loan Settlement';
    }
    if (hay.contains('arbitrat') ||
        hay.contains('bank') ||
        hay.contains('rbi') ||
        hay.contains('freeze') ||
        hay.contains('frozen') ||
        hay.contains('sarfaesi')) {
      return 'Banking & Arbitration';
    }
    if (hay.contains('recovery') ||
        hay.contains('notice') ||
        hay.contains('cheque') ||
        hay.contains('138') ||
        hay.contains('msme')) {
      return 'Money Recovery';
    }
    if (hay.contains('will') ||
        hay.contains('probate') ||
        hay.contains('inheritance') ||
        hay.contains('property') ||
        hay.contains('real-estate') ||
        hay.contains('real estate') ||
        hay.contains('rera')) {
      return 'Property & Estate';
    }
    if (hay.contains('emergency') ||
        hay.contains('police') ||
        hay.contains('arrest') ||
        hay.contains('fir') ||
        hay.contains('bail') ||
        hay.contains('criminal') ||
        hay.contains('cyber') ||
        hay.contains('fraud')) {
      return 'Legal Rights';
    }
    if (hay.contains('trademark') ||
        hay.contains('copyright') ||
        hay.contains('patent') ||
        hay.contains('intellectual')) {
      return 'IP & Trademark';
    }
    if (hay.contains('divorce') ||
        hay.contains('marriage') ||
        hay.contains('custody') ||
        hay.contains('alimony') ||
        hay.contains('family')) {
      return 'Family Law';
    }
    if (hay.contains('company') ||
        hay.contains('corporate') ||
        hay.contains('startup') ||
        hay.contains('contract') ||
        hay.contains('agreement')) {
      return 'Corporate Law';
    }
    return 'Legal Guide';
  }

  static String _decodeHtml(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&ndash;', '-')
        .replaceAll('&mdash;', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Normalizes and unescapes a cover image URL extracted from JSON, RSC
  /// payloads, or HTML meta tags. Returns `null` when empty or invalid.
  static String? normalizeImageUrl(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    if (s.isEmpty) return null;

    // Unescape JSON/RSC unicode escapes (e.g. \u0026 -> &, \u003d -> =)
    s = s.replaceAllMapped(
      RegExp(r'\\u([0-9a-fA-F]{4})'),
      (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
    );
    s = s.replaceAll(r'\/', '/').replaceAll('&amp;', '&').trim();

    if (s.startsWith('//')) {
      s = 'https:$s';
    } else if (s.startsWith('/')) {
      s = 'https://www.amalegalsolutions.com$s';
    }
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      return null;
    }
    return s;
  }

  static String _slugKey(String raw) {
    var s = raw.trim().toLowerCase();
    final idx = s.indexOf('/blog/');
    if (idx != -1) {
      s = s.substring(idx + '/blog/'.length);
    }
    if (s.startsWith('/')) s = s.substring(1);
    if (s.endsWith('/')) s = s.substring(0, s.length - 1);
    return s;
  }

  /// Extracts a `slug -> coverImageUrl` map from Next.js RSC escaped JSON or
  /// plain JSON payloads embedded in the public `/blog` listing page.
  static Map<String, String> _extractSlugImageMap(String body) {
    final map = <String, String>{};

    void record(String? rawSlug, String? rawImage) {
      if (rawSlug == null || rawImage == null) return;
      final key = _slugKey(rawSlug);
      final url = normalizeImageUrl(rawImage);
      if (key.isNotEmpty && url != null) {
        map.putIfAbsent(key, () => url);
      }
    }

    // 1. Next.js RSC escaped JSON: \"image\":\"...\" ... \"slug\":\"...\"
    final escapedImgThenSlug = RegExp(
      r'\\"image\\":\\"((?:\\u[0-9a-fA-F]{4}|\\/|[^\\"])+)\\"(?:(?!\\"slug\\":|\},\{)[\s\S]){0,1500}?\\"slug\\":\\"([^\\"]+)\\"',
    );
    for (final m in escapedImgThenSlug.allMatches(body)) {
      record(m.group(2), m.group(1));
    }

    // 2. Next.js RSC escaped JSON (reverse key order): \"slug\":\"...\" ... \"image\":\"...\"
    final escapedSlugThenImg = RegExp(
      r'\\"slug\\":\\"([^\\"]+)\\"(?:(?!\\"image\\":|\},\{)[\s\S]){0,1500}?\\"image\\":\\"((?:\\u[0-9a-fA-F]{4}|\\/|[^\\"])+)\\"',
    );
    for (final m in escapedSlugThenImg.allMatches(body)) {
      record(m.group(1), m.group(2));
    }

    // 3. Unescaped JSON fallback: "image":"..." ... "slug":"..."
    final plainImgThenSlug = RegExp(
      r'"image"\s*:\s*"((?:\\u[0-9a-fA-F]{4}|\\/|[^\\"])+)"(?:(?!"slug"\s*:|\},\{)[\s\S]){0,1500}?"slug"\s*:\s*"([^"]+)"',
    );
    for (final m in plainImgThenSlug.allMatches(body)) {
      record(m.group(2), m.group(1));
    }

    return map;
  }

  /// Fallback self-healer: if any top blog post lacks an image from the listing
  /// payload, fetch its Open Graph / Twitter card cover image in parallel.
  static Future<List<HomeBlogPost>> _fillMissingImages(
    List<HomeBlogPost> posts,
  ) async {
    if (posts.every((p) => (p.imageUrl ?? '').isNotEmpty)) {
      return posts;
    }

    final ogPattern = RegExp(
      r'''<meta[^>]+(?:property|name)=["'](?:og:image|twitter:image)["'][^>]+content=["']([^"']+)["']''',
      caseSensitive: false,
    );
    final ogRevPattern = RegExp(
      r'''<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|twitter:image)["']''',
      caseSensitive: false,
    );

    return Future.wait(
      posts.map((post) async {
        if ((post.imageUrl ?? '').isNotEmpty) return post;
        final html = await _getText(post.url);
        if (html == null) return post;
        final raw =
            ogPattern.firstMatch(html)?.group(1) ??
            ogRevPattern.firstMatch(html)?.group(1);
        final resolved = normalizeImageUrl(raw);
        return resolved != null ? post.copyWith(imageUrl: resolved) : post;
      }),
    );
  }

  static List<HomeBlogPost> get cachedOrFallback =>
      (_memoryCache != null && _memoryCache!.isNotEmpty)
      ? _memoryCache!
      : fallbackPosts;

  static Future<List<HomeBlogPost>> load({bool forceRefresh = false}) async {
    final now = DateTime.now();

    // 1. Stale-while-revalidate: emit persisted cache immediately so UI never flickers.
    DateTime? diskCachedAt;
    if (_memoryCache == null) {
      final disk = await _readLocalCache();
      if (disk != null && disk.posts.isNotEmpty) {
        _memoryCache = disk.posts;
        _memoryCachedAt = disk.cachedAt;
        diskCachedAt = disk.cachedAt;
        notifier.value = disk.posts;
      }
    }

    final effectiveCachedAt = _memoryCachedAt ?? diskCachedAt;
    final isFresh =
        !forceRefresh &&
        _memoryCache != null &&
        effectiveCachedAt != null &&
        now.difference(effectiveCachedAt) < _refreshInterval;

    if (isFresh) {
      return _memoryCache!;
    }

    // Deduplicate concurrent network fetches.
    if (!forceRefresh && _inFlight != null) {
      return _inFlight!;
    }

    final future = _revalidate(now);
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    }
  }

  static Future<List<HomeBlogPost>> _revalidate(DateTime now) async {
    List<HomeBlogPost> fetched = [];

    // 1. Dedicated JSON API if configured in app.env
    final apiUrl = dotenv.isInitialized
        ? dotenv.env['BLOGS_API_URL']?.trim()
        : null;
    if (apiUrl != null && apiUrl.isNotEmpty) {
      fetched = await _fetchFromJsonApi(apiUrl);
    }

    // 2. Live public listing from https://www.amalegalsolutions.com/blog
    if (fetched.isEmpty) {
      fetched = await _fetchFromPublicBlogPage();
    }

    // If live fetch succeeded, merge (if <4) and persist. If offline, keep existing cache/fallback.
    if (fetched.isNotEmpty) {
      final result = _mergeWithFallback(fetched);
      _memoryCache = result;
      _memoryCachedAt = now;
      notifier.value = result;
      await _writeLocalCache(result, now);
      return result;
    }

    return cachedOrFallback;
  }

  static Future<void> refresh() async {
    await load(forceRefresh: true);
  }

  static Future<String?> _getText(String url, {String? accept}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 8));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (compatible; AMAConnectApp/1.0)',
      );
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      if (accept != null) {
        request.headers.set(HttpHeaders.acceptHeader, accept);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200) return null;
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<HomeBlogPost>> _fetchFromJsonApi(String apiUrl) async {
    try {
      final body = await _getText(apiUrl, accept: 'application/json');
      if (body == null) return [];

      final decoded = jsonDecode(body);
      final List rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map && decoded['blogs'] is List) {
        rawList = decoded['blogs'] as List;
      } else if (decoded is Map && decoded['data'] is List) {
        rawList = decoded['data'] as List;
      } else {
        return [];
      }

      final indexed = <_IndexedPost>[];
      final seen = <String>{};
      int order = 0;
      for (final item in rawList) {
        if (item is! Map) continue;
        final post = HomeBlogPost.fromJson(Map<String, dynamic>.from(item));
        if (post.title.length < 10) continue;
        if (seen.add(post.url)) {
          indexed.add(_IndexedPost(post, order++));
        }
      }
      final top = _sortNewestTop(indexed);
      return await _fillMissingImages(top);
    } catch (_) {
      return [];
    }
  }

  static Future<List<HomeBlogPost>> _fetchFromPublicBlogPage() async {
    try {
      final body = await _getText(blogIndexUrl);
      if (body == null) return [];

      final top = await compute(_parsePublicBlogListingHtml, body);
      return await _fillMissingImages(top);
    } catch (_) {
      return [];
    }
  }

  static List<HomeBlogPost> _parsePublicBlogListingHtml(String body) {
    final slugToImage = _extractSlugImageMap(body);

    final linkPattern = RegExp(
      r'<a[^>]*href="(/blog/[^"#?]+)"[^>]*>([\s\S]{1,800}?)</a>',
      caseSensitive: false,
    );
    final timePattern = RegExp(
      r'<time(?:\s+[^>]*datetime="([^"]+)")?[^>]*>([^<]*)</time>',
      caseSensitive: false,
    );
    final tagStrip = RegExp(r'<[^>]+>');

    final indexed = <_IndexedPost>[];
    final seen = <String>{};
    int order = 0;

    for (final match in linkPattern.allMatches(body)) {
      final slug = match.group(1)?.trim() ?? '';
      final inner = match.group(2) ?? '';
      if (slug.isEmpty || slug == '/blog/' || slug == '/blog') continue;

      final cleanTitle = _decodeHtml(inner.replaceAll(tagStrip, ' '));
      if (cleanTitle.length < 16 || cleanTitle.length > 180) continue;

      final fullUrl = 'https://www.amalegalsolutions.com$slug';
      if (!seen.add(fullUrl)) continue;

      DateTime? publishedAt;
      final tailEnd = (match.end + 300).clamp(0, body.length);
      var tail = body.substring(match.end, tailEnd);
      final nextBoundary = tail.indexOf(
        RegExp(r'</li>|<a\s', caseSensitive: false),
      );
      if (nextBoundary != -1) {
        tail = tail.substring(0, nextBoundary);
      }
      final timeMatch = timePattern.firstMatch(tail);
      if (timeMatch != null) {
        final rawDate = (timeMatch.group(1) ?? timeMatch.group(2) ?? '').trim();
        publishedAt = DateTime.tryParse(rawDate);
      }

      indexed.add(
        _IndexedPost(
          HomeBlogPost(
            title: cleanTitle,
            url: fullUrl,
            category: inferCategory(cleanTitle, fullUrl),
            publishedAt: publishedAt,
            imageUrl: slugToImage[_slugKey(slug)],
          ),
          order++,
        ),
      );
    }

    return _sortNewestTop(indexed);
  }

  /// Sorts posts by newest [publishedAt] first while preserving website order
  /// for ties or undated entries, then returns the top [_maxItems].
  static List<HomeBlogPost> _sortNewestTop(List<_IndexedPost> items) {
    items.sort((a, b) {
      final da = a.post.publishedAt;
      final db = b.post.publishedAt;
      if (da != null && db != null) {
        final cmp = db.compareTo(da);
        if (cmp != 0) return cmp;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
      return a.order.compareTo(b.order);
    });
    return items.take(_maxItems).map((e) => e.post).toList();
  }

  static List<HomeBlogPost> _mergeWithFallback(List<HomeBlogPost> live) {
    final merged = <HomeBlogPost>[];
    final seen = <String>{};
    for (final p in live) {
      if (seen.add(p.url)) merged.add(p);
      if (merged.length >= _maxItems) return merged;
    }
    for (final p in fallbackPosts) {
      if (seen.add(p.url)) merged.add(p);
      if (merged.length >= _maxItems) break;
    }
    return merged;
  }

  static Future<_DiskCache?> _readLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ts = prefs.getInt(_cacheTsKey);
      final raw = prefs.getString(_cacheKey);
      if (ts == null || raw == null) return null;
      final cachedAt = DateTime.fromMillisecondsSinceEpoch(ts);
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final posts = decoded
          .whereType<Map>()
          .map((e) => HomeBlogPost.fromJson(Map<String, dynamic>.from(e)))
          .where((p) => p.title.isNotEmpty)
          .toList();
      return _DiskCache(posts, cachedAt);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeLocalCache(
    List<HomeBlogPost> posts,
    DateTime now,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode(posts.map((e) => e.toJson()).toList()),
      );
      await prefs.setInt(_cacheTsKey, now.millisecondsSinceEpoch);
    } catch (_) {
      // Ignore cache write errors
    }
  }
}

class _IndexedPost {
  final HomeBlogPost post;
  final int order;
  const _IndexedPost(this.post, this.order);
}

class _DiskCache {
  final List<HomeBlogPost> posts;
  final DateTime cachedAt;
  const _DiskCache(this.posts, this.cachedAt);
}

/// Auto-sliding hero banner for Client, Guest & User roles driven by the cover
/// images of the top 4 newest blogs in [HomeBlogsRepository].
///
/// Updates automatically in lockstep with [HomeBlogsSection] whenever new
/// articles are published on https://www.amalegalsolutions.com/blog.
class HomeBlogHeroSlider extends StatefulWidget {
  final HomePalette palette;

  /// Called with the blog whose cover image was tapped.
  final void Function(HomeBlogPost post)? onBannerTap;

  const HomeBlogHeroSlider({
    super.key,
    required this.palette,
    this.onBannerTap,
  });

  @override
  State<HomeBlogHeroSlider> createState() => _HomeBlogHeroSliderState();
}

class _HomeBlogHeroSliderState extends State<HomeBlogHeroSlider>
    with RouteAware {
  final PageController _controller = PageController();
  Timer? _timer;
  int _current = 0;
  final Map<String, double> _aspectRatios = {};
  final Map<String, (ImageStream, ImageStreamListener)> _resolvingStreams = {};

  List<HomeBlogPost> _slidesFrom(List<HomeBlogPost> posts) {
    final withImages = posts
        .where((p) => (p.imageUrl ?? '').isNotEmpty)
        .toList();
    if (withImages.isNotEmpty) return withImages;
    return HomeBlogsRepository.fallbackPosts
        .where((p) => (p.imageUrl ?? '').isNotEmpty)
        .toList();
  }

  void _ensureAspectRatio(String url) {
    if (_aspectRatios.containsKey(url) || _resolvingStreams.containsKey(url)) {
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
          final ratio = w / h;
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
  void initState() {
    super.initState();
    HomeBlogsRepository.load();
    _startAutoSlide();
  }

  ModalRoute<dynamic>? _subscribedRoute;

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

      final slides = _slidesFrom(HomeBlogsRepository.notifier.value);
      if (slides.length <= 1) return;

      final nextPage = (_current + 1) % slides.length;
      _controller.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 550),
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
    final p = widget.palette;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width * 0.92;
        final double fallbackHeight = itemWidth;

        return ValueListenableBuilder<List<HomeBlogPost>>(
          valueListenable: HomeBlogsRepository.notifier,
          builder: (context, posts, _) {
            final slides = _slidesFrom(posts);
            if (slides.isEmpty) return const SizedBox.shrink();

            for (final slide in slides) {
              _ensureAspectRatio(slide.imageUrl!);
            }

            final safeIndex = _current.clamp(0, slides.length - 1);
            final currentRatio = _aspectRatios[slides[safeIndex].imageUrl!];
            final double targetHeight = currentRatio != null
                ? (itemWidth / currentRatio).clamp(130.0, itemWidth * 1.25)
                : fallbackHeight;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  height: targetHeight,
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: slides.length,
                    onPageChanged: (index) {
                      setState(() => _current = index);
                      _startAutoSlide();
                    },
                    itemBuilder: (_, index) {
                      final imageUrl = slides[index].imageUrl!;
                      final slideRatio = _aspectRatios[imageUrl];

                      return Center(
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          fadeInDuration: const Duration(milliseconds: 220),
                          imageBuilder: (context, imageProvider) {
                            final card = Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.border, width: 1),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: slideRatio != null
                                    ? StackFit.expand
                                    : StackFit.loose,
                                children: [
                                  Image(
                                    image: imageProvider,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.center,
                                  ),
                                  if (widget.onBannerTap != null)
                                    Positioned.fill(
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => widget.onBannerTap!(
                                            slides[index],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                            if (slideRatio != null) {
                              return AspectRatio(
                                aspectRatio: slideRatio,
                                child: card,
                              );
                            }
                            return card;
                          },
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
                              border: Border.all(color: p.border, width: 1),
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
                if (slides.length > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(slides.length, (i) {
                      final active = safeIndex == i;
                      return GestureDetector(
                        onTap: () {
                          if (_controller.hasClients) {
                            _controller.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: active ? 20 : 7,
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              color: active
                                  ? (p.isDark ? p.accent : p.textPrimary)
                                  : p.textPrimary.withValues(alpha: 0.22),
                            ),
                          ),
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
}

/// Compact grouped list of strictly relevant blogs for Guest & User roles.
/// Opens every article in the external browser (`LaunchMode.externalApplication`).
class HomeBlogsSection extends StatefulWidget {
  final HomePalette palette;

  const HomeBlogsSection({super.key, required this.palette});

  @override
  State<HomeBlogsSection> createState() => _HomeBlogsSectionState();
}

class _HomeBlogsSectionState extends State<HomeBlogsSection> {
  @override
  void initState() {
    super.initState();
    HomeBlogsRepository.load();
  }

  Future<void> _openExternal(String url) async {
    await FirmContact.openUrl(context, url);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return ValueListenableBuilder<List<HomeBlogPost>>(
      valueListenable: HomeBlogsRepository.notifier,
      builder: (context, posts, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeSectionHeader(
            palette: p,
            title: "Legal guides & blogs",
            subtitle: "Latest articles from AMA Legal Solutions",
            actionLabel: "See all",
            onAction: () => _openExternal(HomeBlogsRepository.blogIndexUrl),
          ),
          Container(
            decoration: p.card(radius: 16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < posts.length; i++) ...[
                  if (i > 0) Divider(color: p.border, height: 1, thickness: 1),
                  _BlogListRow(
                    palette: p,
                    post: posts[i],
                    onTap: () => _openExternal(posts[i].url),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BlogListRow extends StatelessWidget {
  final HomePalette palette;
  final HomeBlogPost post;
  final VoidCallback onTap;

  const _BlogListRow({
    required this.palette,
    required this.post,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.category.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                        color: p.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      post.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.32,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.open_in_new_rounded, size: 16, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
