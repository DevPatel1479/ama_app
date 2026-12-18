import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class AutoScrollSlider extends StatefulWidget {
  final List<String> assets;
  final bool reverse;
  final bool isLight;

  const AutoScrollSlider({
    super.key,
    required this.assets,
    this.reverse = false,
    this.isLight = false,
  });

  @override
  State<AutoScrollSlider> createState() => _AutoScrollSliderState();
}

class _AutoScrollSliderState extends State<AutoScrollSlider>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ScrollController _controller = ScrollController();
  late final Ticker _ticker;

  late List<String> _loopedAssets;
  double _itemExtent = 72.0;
  double _offset = 0;
  Duration _last = Duration.zero;
  bool _isAppActive = true;

  static const double speed = 30; // px/sec

  List<String> _buildLoopedAssets(List<String> assets) {
    if (assets.isEmpty) return const [];
    // Ensure at least two full cycles and enough tiles to fill wide screens.
    final repeats = assets.length < 6 ? 4 : 2;
    return [for (var i = 0; i < repeats; i++) ...assets];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loopedAssets = _buildLoopedAssets(widget.assets);

    _ticker = createTicker((elapsed) {
      if (!_isAppActive || !_controller.hasClients || widget.assets.isEmpty) {
        _last = Duration.zero;
        return;
      }

      if (_last == Duration.zero) {
        _last = elapsed;
        return;
      }

      // Cap dt so returning from background never jumps wildly.
      final dt = ((elapsed - _last).inMilliseconds / 1000).clamp(0.0, 0.1);
      _last = elapsed;

      final maxExtent = _controller.position.maxScrollExtent;
      if (maxExtent <= 0) return;

      final singleCycleWidth = widget.assets.length * _itemExtent;
      final wrapWidth = singleCycleWidth > 0 && singleCycleWidth <= maxExtent
          ? singleCycleWidth
          : maxExtent;

      final delta = speed * dt;
      _offset += widget.reverse ? -delta : delta;

      if (_offset >= wrapWidth) _offset = _offset % wrapWidth;
      if (_offset < 0) _offset = wrapWidth + (_offset % wrapWidth);

      _controller.jumpTo(_offset.clamp(0.0, maxExtent));
    });

    _ticker.start();
  }

  @override
  void didUpdateWidget(covariant AutoScrollSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.assets, widget.assets)) {
      _loopedAssets = _buildLoopedAssets(widget.assets);
      _offset = 0;
      _last = Duration.zero;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    if (!_isAppActive) {
      _last = Duration.zero;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loopedAssets.isEmpty) return const SizedBox.shrink();

    final width = MediaQuery.of(context).size.width;
    final imageSize = (width * 0.18).clamp(60.0, 88.0);
    _itemExtent = imageSize + 12;

    return RepaintBoundary(
      child: SizedBox(
        height: imageSize,
        child: ListView.builder(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _loopedAssets.length,
          itemExtent: _itemExtent,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _ImageTile(
                asset: _loopedAssets[index],
                size: imageSize,
                isLight: widget.isLight,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  final String asset;
  final double size;
  final bool isLight;

  const _ImageTile({
    required this.asset,
    required this.size,
    required this.isLight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight
              ? const Color.fromRGBO(45, 35, 25, 0.10)
              : const Color.fromRGBO(242, 206, 99, 0.24),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CachedNetworkImage(
        imageUrl: asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        memCacheWidth: 260,
        memCacheHeight: 260,
        placeholder: (_, __) => Container(
          color: isLight ? const Color(0xFFF3EEE3) : const Color(0xFF26211B),
        ),
        errorWidget: (_, __, ___) => Icon(
          Icons.business_outlined,
          color: isLight ? Colors.black38 : Colors.white38,
        ),
        fadeInDuration: const Duration(milliseconds: 200),
      ),
    );
  }
}
