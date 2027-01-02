import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/cache/webview_asset_cache.dart';
import '../../../core/constants/app_urls.dart';
import '../../../core/responsive/responsive.dart';
import '../cubit/webview_cubit.dart';
import '../services/dom_cleaner_script.dart';
import '../services/url_handler_service.dart';
import '../services/webview_offline_delegate.dart';
import '../services/webview_prewarmer.dart';
import '../services/webview_scripts.dart';
import '../services/webview_settings.dart';
import '../product_webview_screen.dart';
import 'webview_popup_dialog.dart';

typedef ProductRouteOpener =
    Future<int?> Function(BuildContext context, Uri uri, bool isTablet);

/// Pre-configured high-performance [InAppWebView] viewport for Velina Boutique.
class WebViewViewport extends StatefulWidget {
  final WebViewCubit cubit;
  final WebviewOfflineDelegate offlineDelegate;
  final ValueChanged<InAppWebViewController> onCreated;
  final bool? isTablet;
  final ProductRouteOpener? onOpenProduct;

  const WebViewViewport({
    super.key,
    required this.cubit,
    required this.offlineDelegate,
    required this.onCreated,
    this.isTablet,
    this.onOpenProduct,
  });

  @override
  State<WebViewViewport> createState() => _WebViewViewportState();
}

class _WebViewViewportState extends State<WebViewViewport>
    with WidgetsBindingObserver {
  static const int _maxRecoveryAttempts = 3;
  static const Duration _recoveryCooldown = Duration(seconds: 3);

  PrewarmedWebView? _prewarmed;
  InAppWebViewController? _controller;
  late final bool _isTablet;
  int _viewportGeneration = 0;
  int _recoveryAttempts = 0;
  DateTime? _lastRecoveryAt;
  bool _isProductScreenOpen = false;
  WebUri _initialUri = WebUri(AppUrls.baseUrl);
  late double _navClearancePx;
  double? _lastSentNavClearancePx;
  late final UnmodifiableListView<UserScript> _initialUserScripts;

  double _computeNavClearancePx() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return DomCleanerScript.defaultNavClearancePx;
    final view = views.first;
    final dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final logicalSize = view.physicalSize / dpr;
    final bottomSafeInset = view.viewPadding.bottom / dpr;
    return Responsive(logicalSize).bottomNavClearance(bottomSafeInset);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isTablet = widget.isTablet ?? widget.cubit.isTablet;
    _prewarmed = WebviewPrewarmer.instance.take();
    _navClearancePx = _computeNavClearancePx();
    _initialUserScripts = WebviewScripts.buildInitialUserScripts(
      navClearancePx: _navClearancePx,
      hasNativeBottomNav: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    final nextClearance = _computeNavClearancePx();
    if ((nextClearance - _navClearancePx).abs() >= 0.5) {
      _navClearancePx = nextClearance;
      unawaited(_syncNavClearanceToWebView());
    }
  }

  Future<void> _syncNavClearanceToWebView({bool force = false}) async {
    final controller = _controller;
    if (controller == null) return;
    if (!force &&
        _lastSentNavClearancePx != null &&
        (_lastSentNavClearancePx! - _navClearancePx).abs() < 0.5) {
      return;
    }
    _lastSentNavClearancePx = _navClearancePx;
    try {
      await controller.evaluateJavascript(
        source: WebviewScripts.setNavClearanceJs(_navClearancePx),
      );
    } catch (_) {}
  }

  bool _canAttemptRecovery() {
    final now = DateTime.now();
    if (_lastRecoveryAt != null &&
        now.difference(_lastRecoveryAt!) < _recoveryCooldown) {
      return false;
    }
    if (_recoveryAttempts >= _maxRecoveryAttempts) return false;
    _lastRecoveryAt = now;
    _recoveryAttempts++;
    return true;
  }

  void _recreateWebView() {
    if (!mounted) return;
    final target = widget.cubit.lastKnownUri ?? WebUri(AppUrls.baseUrl);
    widget.offlineDelegate.detachController();
    setState(() {
      _prewarmed = null;
      _initialUri = target;
      _viewportGeneration++;
    });
  }

  Future<void> _syncPrewarmedState(
    InAppWebViewController c,
    PrewarmedWebView prewarmed,
  ) async {
    final fallbackUri = prewarmed.lastUri ?? WebUri(AppUrls.baseUrl);
    if (prewarmed.hasFinishedLoad) {
      widget.cubit.onPageLoaded(fallbackUri);
      unawaited(
        WebviewSettings.syncStoreMeta(c, widget.cubit.syncConfirmedStoreMeta),
      );
      await WebviewSettings.syncCanGoBack(
        c,
        widget.cubit.updateCanGoBack,
        uri: fallbackUri,
      );
      return;
    }

    if (prewarmed.hasCommittedVisible || prewarmed.progress >= 60) {
      widget.cubit.onPageCommitVisible(prewarmed.lastUri);
    }

    // Handle the brief race where the headless load finished during attachment.
    try {
      final liveProgress = await c.getProgress();
      if (!mounted || liveProgress == null) return;
      if (liveProgress >= 100) {
        final liveUri = await c.getUrl() ?? fallbackUri;
        if (!mounted) return;
        widget.cubit.onPageLoaded(liveUri);
        unawaited(
          WebviewSettings.syncStoreMeta(c, widget.cubit.syncConfirmedStoreMeta),
        );
        await WebviewSettings.syncCanGoBack(
          c,
          widget.cubit.updateCanGoBack,
          uri: liveUri,
        );
      } else if (liveProgress >= 60) {
        widget.cubit.onPageCommitVisible(prewarmed.lastUri);
      }
    } catch (_) {}
  }

  Future<void> _handlePopupClosed(
    InAppWebViewController parentController,
    PopupCloseResult? result,
  ) async {
    if (!mounted) return;
    await WebviewSettings.flushCookies();
    if (!mounted || result == null) return;

    // Safety net: popup redirected itself directly to a completed storefront
    // destination (without postMessage + window.close). Load it in the parent
    // WebView so the authenticated session appears immediately.
    if (result.completedStoreUrl != null) {
      try {
        await parentController.loadUrl(
          urlRequest: URLRequest(
            url: result.completedStoreUrl!,
            cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
          ),
        );
      } catch (_) {}
      return;
    }

    // Normal OAuth completion via window.opener.postMessage + window.close():
    // Do NOT prematurely reload or abort the parent's postMessage listener.
    // Wait briefly so Salla's parent modal finishes handling postMessage, then
    // refresh store metadata gently.
    if (result.closedByScript && result.visitedAuthFlow) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      await WebviewSettings.syncStoreMeta(
        parentController,
        widget.cubit.syncConfirmedStoreMeta,
      );
    }
  }

  void _openProductScreen(Uri uri) {
    if (_isProductScreenOpen || !mounted) return;
    _isProductScreenOpen = true;

    final Future<int?> routeFuture = widget.onOpenProduct != null
        ? widget.onOpenProduct!(context, uri, _isTablet)
        : Navigator.of(context).push<int?>(
            MaterialPageRoute<int?>(
              builder: (_) => ProductWebViewScreen(
                initialUrl: uri.toString(),
                isTablet: _isTablet,
              ),
            ),
          );

    unawaited(
      routeFuture
          .then((returnedCartCount) {
            if (!mounted) return;
            if (returnedCartCount != null) {
              widget.cubit.updateCartCount(returnedCartCount);
            }
            unawaited(
              WebviewSettings.refreshCartSilently(
                _controller,
                widget.cubit.updateCartCount,
              ),
            );
          })
          .whenComplete(() {
            _isProductScreenOpen = false;
          }),
    );
  }

  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri != null && AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await UrlHandlerService.launchExternalUri(uri);
      return NavigationActionPolicy.CANCEL;
    }

    // Intercept main-frame Velina product taps and open them in the keep-alive
    // ProductWebViewScreen so popping back returns in 0ms to the exact scroll
    // position without reloading the main storefront WebView.
    if (uri != null && UrlHandlerService.shouldOpenInProductScreen(action)) {
      _openProductScreen(uri);
      return NavigationActionPolicy.CANCEL;
    }

    return UrlHandlerService.handleUrl(action);
  }

  Future<bool?> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction createWindowAction,
  ) async {
    final uri = createWindowAction.request.url;

    // 1. External schemes & WhatsApp links open natively via url_launcher.
    if (uri != null && AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await UrlHandlerService.launchExternalUri(uri);
      return false;
    }

    // 2. Same-host non-dialog _blank storefront links open in ProductWebViewScreen
    //    (if product URL) or load in the main WebView. Never hijack auth popups.
    if (uri != null &&
        createWindowAction.isDialog != true &&
        AppUrls.isStoreHost(uri.host) &&
        !WebviewPopupDialog.isAuthOrCallbackUri(uri)) {
      if (AppUrls.isProductUri(uri)) {
        _openProductScreen(uri);
        return false;
      }
      await controller.loadUrl(
        urlRequest: URLRequest(
          url: uri,
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
      );
      return false;
    }

    // 3. OAuth / Salla Accounts / 3DS popups (or blank window.open before JS
    //    sets popup.location) host a child WebView bound strictly to windowId.
    //    NEVER await showDialog before returning true so Android/iOS binds
    //    WebViewTransport immediately while preserving window.opener.
    final isBlankPopup =
        uri == null ||
        uri.toString().isEmpty ||
        uri.scheme.toLowerCase() == 'about';
    final shouldOpenPopup =
        isBlankPopup ||
        createWindowAction.isDialog == true ||
        WebviewPopupDialog.isAuthOrCallbackUri(uri) ||
        AppUrls.isAllowedInAppHost(uri.host);

    if (shouldOpenPopup && mounted) {
      final dialogFuture = showDialog<PopupCloseResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WebviewPopupDialog(
          windowId: createWindowAction.windowId,
          isTablet: _isTablet,
        ),
      );
      unawaited(
        dialogFuture.then((result) => _handlePopupClosed(controller, result)),
      );
      return true;
    }

    // 4. Unrelated external third-party links open in the system browser.
    if (uri != null) {
      await UrlHandlerService.launchExternalUri(uri);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = widget.cubit;
    final prewarmed = _prewarmed;

    return RepaintBoundary(
      child: InAppWebView(
        key: ValueKey<String>('velina_wv_$_viewportGeneration'),
        headlessWebView: prewarmed?.headlessWebView,
        initialUrlRequest: URLRequest(
          url: _initialUri,
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
        initialSettings: WebviewSettings.build(isTablet: _isTablet),
        initialUserScripts: _initialUserScripts,
        onWebViewCreated: (c) {
          _controller = c;
          widget.onCreated(c);
          unawaited(_syncNavClearanceToWebView(force: true));
          c.addJavaScriptHandler(
            handlerName: 'onModalState',
            callback: (a) => cubit.setModalOpen(a.isNotEmpty && a[0] == true),
          );
          c.addJavaScriptHandler(
            handlerName: 'onDrawerStateChanged',
            callback: (a) => cubit.setDrawerOpen(a.isNotEmpty && a[0] == true),
          );
          c.addJavaScriptHandler(
            handlerName: 'stickyBottomBar',
            callback: (a) =>
                cubit.setStickyBottomActionBar(a.isNotEmpty && a[0] == true),
          );
          c.addJavaScriptHandler(
            handlerName: 'onCartCount',
            callback: (a) => a.isNotEmpty && a[0] is num
                ? cubit.updateCartCount((a[0] as num).toInt())
                : null,
          );
          c.addJavaScriptHandler(
            handlerName: 'onLanguageConfirmed',
            callback: (a) {
              if (a.isNotEmpty && a[0] is Map) {
                final map = a[0] as Map;
                final rawUrl = map['url']?.toString();
                unawaited(
                  cubit.confirmStoreLanguage(
                    htmlLang: map['lang']?.toString(),
                    htmlDir: map['dir']?.toString(),
                    uri: rawUrl != null && rawUrl.isNotEmpty
                        ? WebUri(rawUrl)
                        : null,
                  ),
                );
              }
            },
          );
          if (prewarmed != null) {
            _syncPrewarmedState(c, prewarmed);
          }
        },
        shouldOverrideUrlLoading: _handleShouldOverrideUrlLoading,
        shouldInterceptRequest: defaultTargetPlatform == TargetPlatform.android
            ? WebviewAssetCache.instance.shouldInterceptRequest
            : null,
        onCreateWindow: _handleCreateWindow,
        onLoadStart: (_, uri) => cubit.onPageStarted(uri),
        onPageCommitVisible: (_, uri) => cubit.onPageCommitVisible(uri),
        onReceivedError: (_, request, error) {
          unawaited(
            widget.offlineDelegate.handleReceivedError(
              request: request,
              error: error,
            ),
          );
        },
        onLoadStop: (c, uri) async {
          _recoveryAttempts = 0;
          cubit.onPageLoaded(uri);
          unawaited(_syncNavClearanceToWebView(force: true));
          unawaited(
            WebviewSettings.syncStoreMeta(c, cubit.syncConfirmedStoreMeta),
          );
          await WebviewSettings.syncCanGoBack(
            c,
            cubit.updateCanGoBack,
            uri: uri,
          );
        },
        onUpdateVisitedHistory: (c, u, r) async {
          if (r != true) cubit.syncTabWithUrl(u);
          unawaited(_syncNavClearanceToWebView(force: true));
          await WebviewSettings.syncCanGoBack(
            c,
            cubit.updateCanGoBack,
            uri: u,
          );
        },
        onScrollChanged: (_, _, y) => cubit.updateScroll(y),
        onRenderProcessGone: (_, _) {
          // Android WebView instances become unusable once the renderer exits;
          // recreate the platform view cleanly instead of staying blank/crashing.
          if (_canAttemptRecovery()) {
            _recreateWebView();
          }
        },
        onWebContentProcessDidTerminate: (controller) async {
          // iOS WKWebView stays alive when WebContent terminates; reload safely.
          if (!_canAttemptRecovery()) return;
          try {
            final current = await controller.getUrl();
            if (current != null && current.toString().isNotEmpty) {
              await controller.reload();
            } else {
              await controller.loadUrl(
                urlRequest: URLRequest(
                  url: cubit.lastKnownUri ?? WebUri(AppUrls.baseUrl),
                  cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
                ),
              );
            }
          } catch (_) {
            _recreateWebView();
          }
        },
      ),
    );
  }
}
