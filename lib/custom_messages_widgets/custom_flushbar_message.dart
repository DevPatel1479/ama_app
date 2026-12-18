import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Displays a floating top toast banner directly in the root [Overlay] rather
/// than pushing a [Route] onto [Navigator].
///
/// Rendering via [OverlayEntry] ensures toast presentation, replacement, swipe
/// dismissal, and auto-dismissal never mutate the [Navigator] route stack and
/// can never trigger `NavigatorState._debugLocked` assertion errors or clash
/// with dialogs, bottom sheets, or `GoRouter` transitions.
Future<void> showCustomMessage(
  BuildContext context,
  String message,
  bool isError, {
  Duration duration = const Duration(seconds: 2),
}) async {
  final trimmed = message.trim();
  if (trimmed.isEmpty || !context.mounted) return;

  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null || !overlay.mounted) return;

  void insertToast() {
    if (!overlay.mounted) return;
    _TopToastManager.show(
      overlay: overlay,
      message: trimmed,
      isError: isError,
      duration: duration,
    );
  }

  final phase = SchedulerBinding.instance.schedulerPhase;
  if (phase == SchedulerPhase.persistentCallbacks ||
      phase == SchedulerPhase.midFrameMicrotasks) {
    WidgetsBinding.instance.addPostFrameCallback((_) => insertToast());
  } else {
    insertToast();
  }
}

/// Dismisses any currently visible toast banner immediately.
void dismissCustomMessage() {
  _TopToastManager.dismissActive();
}

class _ToastHandle {
  _ToastHandle({required this.entry, required this.overlay});

  final OverlayEntry entry;
  final OverlayState overlay;
  bool _removed = false;

  void removeAndDispose() {
    if (_removed) return;
    _removed = true;
    try {
      entry.remove();
    } catch (_) {
      // Entry may already be detached if the host Overlay was torn down.
    }
    try {
      entry.dispose();
    } catch (_) {
      // Safe guard against duplicate disposal.
    }
  }
}

class _TopToastManager {
  static _ToastHandle? _activeHandle;
  static int _tokenCounter = 0;

  static void show({
    required OverlayState overlay,
    required String message,
    required bool isError,
    required Duration duration,
  }) {
    dismissActive();

    final token = ++_tokenCounter;
    late final _ToastHandle handle;

    final entry = OverlayEntry(
      builder: (_) => _TopToastBanner(
        key: ValueKey<int>(token),
        token: token,
        message: message,
        isError: isError,
        duration: duration,
        onFinished: () => _dismissHandle(handle),
        onStateDisposed: () => _onBannerDisposed(handle),
      ),
    );

    handle = _ToastHandle(entry: entry, overlay: overlay);
    _activeHandle = handle;
    overlay.insert(entry);
  }

  static void dismissActive() {
    final current = _activeHandle;
    _activeHandle = null;
    current?.removeAndDispose();
  }

  static void _dismissHandle(_ToastHandle handle) {
    if (identical(_activeHandle, handle)) {
      _activeHandle = null;
    }
    handle.removeAndDispose();
  }

  static void _onBannerDisposed(_ToastHandle handle) {
    if (identical(_activeHandle, handle)) {
      _activeHandle = null;
    }
    if (!handle._removed) {
      scheduleMicrotask(() {
        if (!handle.overlay.mounted) {
          handle.removeAndDispose();
        }
      });
    }
  }
}

class _TopToastBanner extends StatefulWidget {
  const _TopToastBanner({
    super.key,
    required this.token,
    required this.message,
    required this.isError,
    required this.duration,
    required this.onFinished,
    required this.onStateDisposed,
  });

  final int token;
  final String message;
  final bool isError;
  final Duration duration;
  final VoidCallback onFinished;
  final VoidCallback onStateDisposed;

  @override
  State<_TopToastBanner> createState() => _TopToastBannerState();
}

class _TopToastBannerState extends State<_TopToastBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;
  Timer? _dismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, -1.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    _controller.forward();
    _dismissTimer = Timer(widget.duration, _dismissAnimated);
  }

  void _dismissAnimated() {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _dismissTimer?.cancel();
    _controller.reverse().whenCompleteOrCancel(() {
      widget.onFinished();
    });
  }

  void _dismissImmediately() {
    if (_isDismissing) return;
    _isDismissing = true;
    _dismissTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _isDismissing = true;
    _dismissTimer?.cancel();
    _controller.dispose();
    widget.onStateDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = widget.isError
        ? Colors.red.shade700
        : Colors.green.shade700;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Dismissible(
                key: ValueKey<String>('top_toast_dismiss_${widget.token}'),
                direction: DismissDirection.up,
                onDismissed: (_) => _dismissImmediately(),
                child: Material(
                  type: MaterialType.transparency,
                  child: GestureDetector(
                    onTap: _dismissAnimated,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(
                            widget.isError
                                ? Icons.error_outline
                                : Icons.check_circle_outline,
                            size: 26,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.message,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
