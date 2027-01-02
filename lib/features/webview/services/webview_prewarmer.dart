import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/cache/webview_asset_cache.dart';
import '../../../core/constants/app_urls.dart';
import '../../../core/responsive/breakpoints.dart';
import '../../../core/responsive/responsive.dart';
import 'dom_cleaner_script.dart';
import 'url_handler_service.dart';
import 'webview_scripts.dart';
import 'webview_settings.dart';

/// Snapshot handed off from [WebviewPrewarmer] to the visible [InAppWebView].
class PrewarmedWebView {
  final HeadlessInAppWebView headlessWebView;
  final bool hasCommittedVisible;
  final bool hasFinishedLoad;
  final int progress;
  final WebUri? lastUri;

  const PrewarmedWebView({
    required this.headlessWebView,
    required this.hasCommittedVisible,
    required this.hasFinishedLoad,
    required this.progress,
    required this.lastUri,
  });
}

/// Lightweight singleton that pre-warms the Velina storefront in a
/// [HeadlessInAppWebView] right after app startup so cold-start navigation
/// attaches to an already-loading or already-rendered native WebView.
class WebviewPrewarmer {
  WebviewPrewarmer._();

  static final WebviewPrewarmer instance = WebviewPrewarmer._();

  HeadlessInAppWebView? _headless;
  bool _isStarting = false;
  bool _claimed = false;
  bool _hasCommittedVisible = false;
  bool _hasFinishedLoad = false;
  int _lastProgress = 0;
  WebUri? _lastUri;

  bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Starts pre-warming [url] asynchronously if not already started or claimed.
  Future<void> warmUp({
    String url = AppUrls.baseUrl,
    Size? initialSize,
    bool? isTablet,
  }) async {
    if (_claimed || _isStarting || _headless != null) return;
    if (!isSupportedPlatform || InAppWebViewPlatform.instance == null) return;

    _isStarting = true;
    HeadlessInAppWebView? headless;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        unawaited(WebviewAssetCache.instance.ensureInitialized());
      }
      if (_claimed) return;
      final targetSize = initialSize ?? _resolveInitialSize();
      final resolvedIsTablet =
          isTablet ?? Breakpoints.isTabletShortestSide(targetSize.shortestSide);
      final navClearancePx = _resolveInitialNavClearance(targetSize);
      headless = HeadlessInAppWebView(
        initialSize: targetSize,
        initialUrlRequest: URLRequest(
          url: WebUri(url),
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
        initialSettings: WebviewSettings.build(isTablet: resolvedIsTablet),
        initialUserScripts: WebviewScripts.buildInitialUserScripts(
          navClearancePx: navClearancePx,
          hasNativeBottomNav: true,
        ),
        shouldOverrideUrlLoading: (_, action) =>
            UrlHandlerService.handleUrl(action),
        shouldInterceptRequest: defaultTargetPlatform == TargetPlatform.android
            ? WebviewAssetCache.instance.shouldInterceptRequest
            : null,
        onPageCommitVisible: (_, uri) {
          _hasCommittedVisible = true;
          if (uri != null) _lastUri = uri;
        },
        onProgressChanged: (_, progress) {
          _lastProgress = progress;
          if (progress >= 60) _hasCommittedVisible = true;
        },
        onLoadStop: (_, uri) {
          _hasCommittedVisible = true;
          _hasFinishedLoad = true;
          _lastProgress = 100;
          if (uri != null) _lastUri = uri;
        },
      );

      if (_claimed) return;
      _headless = headless;
      await headless.run();

      // If the visible WebView mounted while headless.run() was in flight,
      // dispose the unused headless WebView so native memory is not leaked.
      if (_claimed && identical(_headless, headless)) {
        _headless = null;
        await headless.dispose();
      }
    } catch (_) {
      if (headless != null && identical(_headless, headless)) {
        _headless = null;
      }
    } finally {
      _isStarting = false;
    }
  }

  /// Claims and transfers ownership of the running [HeadlessInAppWebView] to
  /// the visible [InAppWebView] widget. Returns `null` if not yet running.
  PrewarmedWebView? take() {
    _claimed = true;
    final headless = _headless;
    if (headless == null || !headless.isRunning()) {
      return null;
    }

    _headless = null;
    return PrewarmedWebView(
      headlessWebView: headless,
      hasCommittedVisible: _hasCommittedVisible,
      hasFinishedLoad: _hasFinishedLoad,
      progress: _lastProgress,
      lastUri: _lastUri,
    );
  }

  /// Disposes any unclaimed headless WebView instance.
  Future<void> dispose() async {
    _claimed = true;
    final headless = _headless;
    _headless = null;
    if (headless != null && headless.isRunning()) {
      try {
        await headless.dispose();
      } catch (_) {}
    }
  }

  Size _resolveInitialSize() {
    final views = PlatformDispatcher.instance.views;
    if (views.isNotEmpty) {
      final view = views.first;
      final dpr = view.devicePixelRatio;
      if (dpr > 0 && !view.physicalSize.isEmpty) {
        return view.physicalSize / dpr;
      }
    }
    return const Size(390.0, 844.0);
  }

  double _resolveInitialNavClearance(Size logicalSize) {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return DomCleanerScript.defaultNavClearancePx;
    final view = views.first;
    final dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final bottomSafeInset = view.viewPadding.bottom / dpr;
    return Responsive(logicalSize).bottomNavClearance(bottomSafeInset);
  }

  @visibleForTesting
  void reset() {
    _headless = null;
    _isStarting = false;
    _claimed = false;
    _hasCommittedVisible = false;
    _hasFinishedLoad = false;
    _lastProgress = 0;
    _lastUri = null;
  }
}
