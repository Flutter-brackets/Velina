import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../core/cache/webview_asset_cache.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/constants/app_urls.dart';
import '../../core/responsive/responsive.dart';
import '../../core/theme/app_theme.dart';
import 'services/connectivity_guard.dart';
import 'services/url_handler_service.dart';
import 'services/webview_scripts.dart';
import 'services/webview_settings.dart';
import 'widgets/offline_screen.dart';
import 'widgets/webview_popup_dialog.dart';

/// Dedicated keep-alive product WebView route pushed over [MainWebViewScreen].
///
/// Keeps the underlying storefront WebView untouched in memory so popping back
/// returns in 0ms to the exact scroll pixel with zero HTML reload or layout
/// shift, while capping extra WebView instances to at most one (related
/// products, `/cart`, and `/checkout` stay inside this same route).
class ProductWebViewScreen extends StatefulWidget {
  final String initialUrl;
  final bool isTablet;

  const ProductWebViewScreen({
    super.key,
    required this.initialUrl,
    required this.isTablet,
  });

  @override
  State<ProductWebViewScreen> createState() => _ProductWebViewScreenState();
}

class _ProductWebViewScreenState extends State<ProductWebViewScreen> {
  static const int _maxRecoveryAttempts = 3;
  static const Duration _recoveryCooldown = Duration(seconds: 3);

  static final Set<WebResourceErrorType> _ignoredErrorTypes = {
    WebResourceErrorType.CANCELLED,
    WebResourceErrorType.USER_CANCELLED_AUTHENTICATION,
    WebResourceErrorType.UNSUPPORTED_SCHEME,
  };

  InAppWebViewController? _controller;
  late WebUri _currentUri;
  Timer? _backdropSafetyTimer;

  bool _isBackdropVisible = true;
  bool _isOffline = false;
  bool _canWebViewGoBack = false;
  bool _isDrawerOpen = false;
  bool _isPopping = false;
  int _generation = 0;
  int _recoveryAttempts = 0;
  DateTime? _lastRecoveryAt;
  int? _latestCartCount;

  @override
  void initState() {
    super.initState();
    _currentUri = WebUri(widget.initialUrl);
    _armBackdropSafetyTimer();
  }

  @override
  void dispose() {
    _backdropSafetyTimer?.cancel();
    super.dispose();
  }

  void _armBackdropSafetyTimer() {
    _backdropSafetyTimer?.cancel();
    _backdropSafetyTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _isBackdropVisible) {
        setState(() => _isBackdropVisible = false);
      }
    });
  }

  void _revealContent() {
    _backdropSafetyTimer?.cancel();
    if (mounted && (_isBackdropVisible || _isOffline)) {
      setState(() {
        _isBackdropVisible = false;
        _isOffline = false;
      });
    }
  }

  void _popToMain() {
    if (_isPopping || !mounted) return;
    _isPopping = true;
    Navigator.of(context).pop<int?>(_latestCartCount);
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
    _controller = null;
    setState(() {
      _isBackdropVisible = true;
      _isOffline = false;
      _generation++;
    });
    _armBackdropSafetyTimer();
  }

  Future<void> _syncCanGoBack() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    try {
      final canBack = await controller.canGoBack();
      if (mounted && canBack != _canWebViewGoBack) {
        setState(() => _canWebViewGoBack = canBack);
      }
    } catch (_) {}
  }

  Future<void> _handleBackPressed(bool didPop, dynamic _) async {
    if (didPop || !mounted) return;
    final controller = _controller;

    if (_isDrawerOpen && controller != null) {
      try {
        await controller.evaluateJavascript(
          source: WebviewScripts.closeDrawerJs,
        );
      } catch (_) {}
      return;
    }

    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      await _syncCanGoBack();
      return;
    }

    _popToMain();
  }

  Future<void> _handlePopupClosed(
    InAppWebViewController parentController,
    PopupCloseResult? result,
  ) async {
    if (!mounted) return;
    await WebviewSettings.flushCookies();
    if (!mounted || result == null) return;

    if (result.completedStoreUrl != null) {
      try {
        await parentController.loadUrl(
          urlRequest: URLRequest(
            url: result.completedStoreUrl!,
            cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
          ),
        );
      } catch (_) {}
    }
  }

  Future<bool?> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction createWindowAction,
  ) async {
    final uri = createWindowAction.request.url;

    if (uri != null && AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await UrlHandlerService.launchExternalUri(uri);
      return false;
    }

    // Keep same-host non-dialog _blank links inside THIS single extra WebView
    // (or pop cleanly if they target storefront Home).
    if (uri != null &&
        createWindowAction.isDialog != true &&
        AppUrls.isStoreHost(uri.host) &&
        !WebviewPopupDialog.isAuthOrCallbackUri(uri)) {
      if (UrlHandlerService.isStoreHomeUri(uri)) {
        _popToMain();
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
          isTablet: widget.isTablet,
        ),
      );
      unawaited(
        dialogFuture.then((result) => _handlePopupClosed(controller, result)),
      );
      return true;
    }

    if (uri != null) {
      await UrlHandlerService.launchExternalUri(uri);
    }
    return false;
  }

  Future<NavigationActionPolicy> _handleShouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null) return NavigationActionPolicy.ALLOW;

    if (AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await UrlHandlerService.launchExternalUri(uri);
      return NavigationActionPolicy.CANCEL;
    }

    // Store logo / Home link pops cleanly back to the live main WebView.
    if (action.isForMainFrame != false &&
        UrlHandlerService.isStoreHomeUri(uri)) {
      _popToMain();
      return NavigationActionPolicy.CANCEL;
    }

    // All other in-app links (related products, /cart, /checkout, Salla hosts)
    // navigate inside this same ProductWebViewScreen to keep a 1-WebView cap.
    return UrlHandlerService.handleUrl(action);
  }

  Future<void> _handleReceivedError(
    WebResourceRequest request,
    WebResourceError error,
  ) async {
    if (request.isForMainFrame != true) return;
    final scheme = request.url.scheme.toLowerCase();
    if (scheme.isNotEmpty && scheme != 'http' && scheme != 'https') return;
    final desc = error.description.toLowerCase();
    if (_ignoredErrorTypes.contains(error.type) ||
        desc.contains('err_aborted') ||
        desc.contains('frame load interrupted') ||
        desc.contains('cancelled') ||
        desc.contains('canceled')) {
      return;
    }

    final reachable = await ConnectivityGuard.defaultReachabilityProbe();
    if (!mounted) return;
    if (!reachable) {
      _backdropSafetyTimer?.cancel();
      setState(() {
        _isBackdropVisible = false;
        _isOffline = true;
      });
    }
  }

  Future<void> _retry() async {
    final reachable = await ConnectivityGuard.defaultReachabilityProbe();
    if (!mounted || !reachable) return;
    setState(() {
      _isOffline = false;
      _isBackdropVisible = true;
    });
    _armBackdropSafetyTimer();
    final controller = _controller;
    if (controller != null) {
      try {
        await controller.loadUrl(
          urlRequest: URLRequest(
            url: _currentUri,
            cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
          ),
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowSystemPop = !_canWebViewGoBack && !_isDrawerOpen;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemUiOverlayStyle,
      child: PopScope<int?>(
        canPop: allowSystemPop,
        onPopInvokedWithResult: _handleBackPressed,
        child: Scaffold(
          backgroundColor: AppColors.creamBackground,
          body: SafeArea(
            child: Stack(
              children: [
                RepaintBoundary(
                  child: InAppWebView(
                    key: ValueKey<String>('velina_product_wv_$_generation'),
                    initialUrlRequest: URLRequest(
                      url: _currentUri,
                      cachePolicy:
                          URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
                    ),
                    initialSettings: WebviewSettings.build(
                      isTablet: widget.isTablet,
                    ),
                    initialUserScripts: WebviewScripts.buildInitialUserScripts(
                      navClearancePx: 0.0,
                      hasNativeBottomNav: false,
                    ),
                    onWebViewCreated: (c) {
                      _controller = c;
                      c.addJavaScriptHandler(
                        handlerName: 'onDrawerStateChanged',
                        callback: (a) {
                          final open = a.isNotEmpty && a[0] == true;
                          if (mounted && open != _isDrawerOpen) {
                            setState(() => _isDrawerOpen = open);
                          }
                        },
                      );
                      c.addJavaScriptHandler(
                        handlerName: 'onCartCount',
                        callback: (a) {
                          if (a.isNotEmpty && a[0] is num) {
                            _latestCartCount = (a[0] as num).toInt();
                          }
                        },
                      );
                    },
                    shouldOverrideUrlLoading: _handleShouldOverrideUrlLoading,
                    shouldInterceptRequest:
                        defaultTargetPlatform == TargetPlatform.android
                        ? WebviewAssetCache.instance.shouldInterceptRequest
                        : null,
                    onCreateWindow: _handleCreateWindow,
                    onLoadStart: (_, uri) {
                      if (uri != null) _currentUri = uri;
                    },
                    onPageCommitVisible: (_, uri) {
                      if (uri != null) _currentUri = uri;
                      _revealContent();
                    },
                    onLoadStop: (c, uri) async {
                      _recoveryAttempts = 0;
                      if (uri != null) _currentUri = uri;
                      _revealContent();
                      await _syncCanGoBack();
                    },
                    onUpdateVisitedHistory: (_, uri, _) async {
                      if (uri != null) _currentUri = uri;
                      await _syncCanGoBack();
                    },
                    onReceivedError: (_, request, error) {
                      unawaited(_handleReceivedError(request, error));
                    },
                    onRenderProcessGone: (_, _) {
                      if (_canAttemptRecovery()) {
                        _recreateWebView();
                      }
                    },
                    onWebContentProcessDidTerminate: (controller) async {
                      if (!_canAttemptRecovery()) return;
                      try {
                        final current = await controller.getUrl();
                        if (current != null && current.toString().isNotEmpty) {
                          await controller.reload();
                        } else {
                          await controller.loadUrl(
                            urlRequest: URLRequest(
                              url: _currentUri,
                              cachePolicy: URLRequestCachePolicy
                                  .USE_PROTOCOL_CACHE_POLICY,
                            ),
                          );
                        }
                      } catch (_) {
                        _recreateWebView();
                      }
                    },
                  ),
                ),
                if (_isOffline)
                  Positioned.fill(
                    child: OfflineScreen(onRetry: () => unawaited(_retry())),
                  )
                else
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: !_isBackdropVisible,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOut,
                        opacity: _isBackdropVisible ? 1.0 : 0.0,
                        child: const _ProductCreamBackdrop(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCreamBackdrop extends StatelessWidget {
  const _ProductCreamBackdrop();

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final compactScaler = context.compactTextScaler;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF6EFE6)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxLogoWidth = r.isTablet ? 220.0 : 175.0;
          final logoWidth = math
              .min(constraints.maxWidth * 0.50, constraints.maxHeight * 0.28)
              .clamp(120.0, maxLogoWidth)
              .toDouble();

          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      AppColors.creamBackground,
                      BlendMode.multiply,
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: logoWidth,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Text(
                        AppStrings.appTitle,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textScaler: compactScaler,
                        style: TextStyle(
                          color: AppColors.deepEspresso,
                          fontSize: r.sp(26.0, min: 20.0, max: 32.0),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 4.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  Container(
                    width: r.s(44.0, min: 36.0, max: 60.0),
                    height: 1.2,
                    decoration: BoxDecoration(
                      color: AppColors.warmMocha.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(1.0),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
