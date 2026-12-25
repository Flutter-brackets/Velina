import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../cubit/webview_cubit.dart';
import 'connectivity_guard.dart';
import 'webview_settings.dart';

typedef CacheModeApplier =
    Future<void> Function(
      InAppWebViewController? controller, {
      required bool isOffline,
      bool isTablet,
    });

/// Coordinates [ConnectivityGuard], dynamic Android [CacheMode] switching via
/// [WebviewSettings.applyCacheMode], and [WebViewCubit] offline/retry recovery.
class WebviewOfflineDelegate {
  final WebViewCubit cubit;
  final ConnectivityGuard _guard;
  final bool _ownsGuard;
  final CacheModeApplier _applyCacheMode;

  StreamSubscription<bool>? _offlineSub;
  InAppWebViewController? _controller;
  bool _isTablet = false;
  bool _disposed = false;

  WebviewOfflineDelegate({
    required this.cubit,
    ConnectivityGuard? guard,
    CacheModeApplier? applyCacheMode,
  }) : _guard = guard ?? ConnectivityGuard(),
       _ownsGuard = guard == null,
       _applyCacheMode = applyCacheMode ?? _defaultApplyCacheMode;

  static Future<void> _defaultApplyCacheMode(
    InAppWebViewController? controller, {
    required bool isOffline,
    bool isTablet = false,
  }) {
    return WebviewSettings.applyCacheMode(
      controller,
      isOffline: isOffline,
      isTablet: isTablet,
    );
  }

  ConnectivityGuard get guard => _guard;

  void start() {
    if (_disposed || _offlineSub != null) return;
    _offlineSub = _guard.onOfflineChanged.listen(_handleOfflineChange);
    _guard.start();
  }

  void attachController(
    InAppWebViewController controller, {
    bool isTablet = false,
  }) {
    _controller = controller;
    _isTablet = isTablet;
    unawaited(
      _applyCacheMode(
        _controller,
        isOffline: _guard.isOffline || cubit.state.isOffline,
        isTablet: _isTablet,
      ),
    );
  }

  void detachController() {
    _controller = null;
  }

  Future<void> _handleOfflineChange(bool isOffline) async {
    if (_disposed || cubit.isClosed) return;
    await _applyCacheMode(
      _controller,
      isOffline: isOffline,
      isTablet: _isTablet,
    );
    if (_disposed || cubit.isClosed) return;

    if (isOffline) {
      cubit.setOfflineStatus(true);
      return;
    }

    final wasOffline = cubit.state.isOffline;
    final failedUrl = cubit.consumeFailedUrl();
    cubit.setOfflineStatus(false);

    if (!wasOffline || _controller == null) return;
    await _reloadTarget(failedUrl);
  }

  /// Handles main-frame and sub-resource errors from `InAppWebView.onReceivedError`.
  Future<void> handleReceivedError({
    required WebResourceRequest request,
    required WebResourceError error,
  }) async {
    if (_disposed || cubit.isClosed) return;
    await cubit.handleReceivedError(
      request: request,
      error: error,
      reachabilityCheck: _guard.hasInternetReachability,
    );
    if (_disposed || cubit.isClosed) return;
    if (cubit.state.isOffline) {
      await _applyCacheMode(
        _controller,
        isOffline: true,
        isTablet: _isTablet,
      );
    }
  }

  /// Verifies real reachability, switches Android cache back to `LOAD_DEFAULT`,
  /// and reloads the preserved `failedUrl` (or current page).
  Future<bool> retry() async {
    if (_disposed || cubit.isClosed) return false;
    final reachable = await _guard.hasInternetReachability();
    if (_disposed || cubit.isClosed) return false;

    if (!reachable) {
      await _applyCacheMode(
        _controller,
        isOffline: true,
        isTablet: _isTablet,
      );
      cubit.setOfflineStatus(true);
      return false;
    }

    await _applyCacheMode(
      _controller,
      isOffline: false,
      isTablet: _isTablet,
    );
    if (_disposed || cubit.isClosed) return false;

    final failedUrl = cubit.consumeFailedUrl();
    cubit.setOfflineStatus(false);
    await _reloadTarget(failedUrl);
    return true;
  }

  Future<void> _reloadTarget(String? failedUrl) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (failedUrl != null && failedUrl.isNotEmpty) {
        await controller.loadUrl(
          urlRequest: URLRequest(
            url: WebUri(failedUrl),
            cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
          ),
        );
      } else {
        await controller.reload();
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _controller = null;
    await _offlineSub?.cancel();
    _offlineSub = null;
    if (_ownsGuard) {
      await _guard.dispose();
    }
  }
}
