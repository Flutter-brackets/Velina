import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/constants/app_urls.dart';
import 'webview_scripts.dart';

/// Core WebView engine configuration, dynamic caching, OAuth UA hygiene,
/// iOS crash protection, and storefront navigation helpers for VELINA.
class WebviewSettings {
  const WebviewSettings._();

  /// Clean Android Chrome mobile UA (no `; wv)` token, no custom app token).
  static const String androidPhoneUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  /// Clean Android Chrome tablet UA (no `; wv)` token, no custom app token).
  static const String androidTabletUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel Tablet) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// Clean iOS Mobile Safari UA (no custom app token).
  static const String iosPhoneUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 '
      'Mobile/15E148 Safari/604.1';

  /// Clean iPad Safari UA (no custom app token).
  static const String iosTabletUserAgent =
      'Mozilla/5.0 (iPad; CPU OS 18_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 '
      'Mobile/15E148 Safari/604.1';

  /// Resolves a clean browser user-agent appropriate for the current platform
  /// and device form factor so Google OAuth from `accounts.salla.com` never
  /// fails with `403 disallowed_useragent`.
  static String resolveUserAgent({
    bool isTablet = false,
    TargetPlatform? platform,
  }) {
    final target = platform ?? defaultTargetPlatform;
    if (target == TargetPlatform.iOS) {
      return isTablet ? iosTabletUserAgent : iosPhoneUserAgent;
    }
    return isTablet ? androidTabletUserAgent : androidPhoneUserAgent;
  }

  /// Builds hardened high-performance [InAppWebViewSettings] for the main
  /// storefront and pre-warmer WebViews.
  static InAppWebViewSettings build({
    CacheMode cacheMode = CacheMode.LOAD_DEFAULT,
    bool isTablet = false,
    TargetPlatform? platform,
  }) {
    return InAppWebViewSettings(
      // Clean browser identity & OAuth compatibility
      userAgent: resolveUserAgent(isTablet: isTablet, platform: platform),
      requestedWithHeaderOriginAllowList: const <String>{},

      // Dynamic caching (default online: LOAD_DEFAULT)
      cacheMode: cacheMode,
      cacheEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      incognito: false,

      // Common core capabilities
      supportZoom: false,
      javaScriptEnabled: true,
      javaScriptCanOpenWindowsAutomatically: true,
      supportMultipleWindows: true,
      thirdPartyCookiesEnabled: true,
      useShouldOverrideUrlLoading: true,
      mediaPlaybackRequiresUserGesture: false,
      verticalScrollBarEnabled: false,
      horizontalScrollBarEnabled: false,
      transparentBackground: false,
      isInspectable: kDebugMode,

      // Android performance, security & crash resilience
      useHybridComposition: true,
      useOnRenderProcessGone: true,
      hardwareAcceleration: true,
      offscreenPreRaster: true,
      useWideViewPort: true,
      loadWithOverviewMode: true,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
      allowFileAccess: false,
      allowContentAccess: false,
      safeBrowsingEnabled: true,
      useShouldInterceptRequest: false,
      rendererPriorityPolicy: RendererPriorityPolicy(
        rendererRequestedPriority: RendererPriority.RENDERER_PRIORITY_IMPORTANT,
        waivedWhenNotVisible: false,
      ),

      // iOS stability & product-page long-press crash fix
      allowsInlineMediaPlayback: true,
      allowsBackForwardNavigationGestures: true,
      allowsLinkPreview: false,
      isFraudulentWebsiteWarningEnabled: true,
      sharedCookiesEnabled: true,
      limitsNavigationsToAppBoundDomains: false,
      decelerationRate: ScrollViewDecelerationRate.NORMAL,
    );
  }

  /// Online default WebView settings (`CacheMode.LOAD_DEFAULT`).
  static InAppWebViewSettings get defaultSettings => build();

  /// Offline fallback WebView settings (`CacheMode.LOAD_CACHE_ELSE_NETWORK`).
  static InAppWebViewSettings get offlineSettings =>
      build(cacheMode: CacheMode.LOAD_CACHE_ELSE_NETWORK);

  static const MethodChannel _cookieChannel = MethodChannel(
    'com.velinaboutiquesa.app/cookies',
  );

  /// Settings for modal OAuth / auth popup child WebViews (`windowId`).
  ///
  /// Explicitly disables `useShouldOverrideUrlLoading` so Android's
  /// `InAppWebViewClient` never cancels genuine OAuth redirects / POST
  /// callbacks or severs `window.opener` by re-issuing synthetic `loadUrl` GETs.
  static InAppWebViewSettings buildPopupSettings({
    bool isTablet = false,
    TargetPlatform? platform,
  }) {
    final settings = build(
      cacheMode: CacheMode.LOAD_DEFAULT,
      isTablet: isTablet,
      platform: platform,
    );
    settings.useShouldOverrideUrlLoading = false;
    return settings;
  }

  /// Flushes Android's native `CookieManager` to disk so cross-site auth
  /// cookies written during OAuth popup callbacks (`accounts.salla.com` /
  /// `velinaboutiquesa.com`) are immediately persisted and visible to the
  /// parent WebView. Safe no-op on iOS and in tests.
  static Future<void> flushCookies({TargetPlatform? platform}) async {
    final target = platform ?? defaultTargetPlatform;
    if (target != TargetPlatform.android) return;
    try {
      await _cookieChannel
          .invokeMethod<bool>('flush')
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  /// Dynamically toggles Android [CacheMode] between `LOAD_DEFAULT` (online)
  /// and `LOAD_CACHE_ELSE_NETWORK` (offline) on an active controller.
  static Future<void> applyCacheMode(
    InAppWebViewController? controller, {
    required bool isOffline,
    bool isTablet = false,
    TargetPlatform? platform,
  }) async {
    if (controller == null) return;
    final target = platform ?? defaultTargetPlatform;
    if (target != TargetPlatform.android) return;

    final desiredMode = isOffline
        ? CacheMode.LOAD_CACHE_ELSE_NETWORK
        : CacheMode.LOAD_DEFAULT;

    try {
      final current = await controller.getSettings();
      if (current != null) {
        if (current.cacheMode == desiredMode) return;
        current.cacheMode = desiredMode;
        await controller.setSettings(settings: current);
      } else {
        await controller.setSettings(
          settings: build(
            cacheMode: desiredMode,
            isTablet: isTablet,
            platform: target,
          ),
        );
      }
    } catch (_) {}
  }

  static String normalizeLanguage(String? lang) =>
      lang?.trim().toLowerCase() == 'en' ? 'en' : 'ar';

  static String homeUrlForLanguage(String barLanguage) =>
      'https://${AppUrls.storeHost}/${normalizeLanguage(barLanguage)}';

  static String categoriesUrlForLanguage(String barLanguage) =>
      'https://${AppUrls.storeHost}/${normalizeLanguage(barLanguage)}/categories';

  static String cartUrlForLanguage(String barLanguage) =>
      'https://${AppUrls.storeHost}/${normalizeLanguage(barLanguage)}/cart';

  static String accountProfileUrlForLanguage(String barLanguage) =>
      'https://${AppUrls.storeHost}/${normalizeLanguage(barLanguage)}/profile';

  static String loginUrlForLanguage(String barLanguage) =>
      'https://${AppUrls.storeHost}/${normalizeLanguage(barLanguage)}/login';

  static const Set<String> _nonMainHomeQueryKeys = {
    'q',
    's',
    'search',
    'page',
    'category',
    'brand',
  };

  static bool isMainTabUrl(WebUri? uri) {
    if (uri == null) return true;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    if (host.contains('accounts.salla.com')) return true;
    if (!AppUrls.isStoreHost(host)) return false;
    final stripped = path.replaceFirst(RegExp(r'^/(ar|en)(?=/|$)'), '');
    if (stripped.isEmpty) {
      final hasNavQuery = uri.queryParameters.keys.any(
        (k) => _nonMainHomeQueryKeys.contains(k.toLowerCase()),
      );
      return !hasNavQuery;
    }
    if (stripped == '/categories' ||
        stripped.startsWith('/categories/') ||
        stripped == '/offers' ||
        stripped.startsWith('/offers/')) {
      return true;
    }
    if (stripped == '/cart' || stripped.startsWith('/cart/')) return true;
    if (stripped == '/login' ||
        stripped.startsWith('/login/') ||
        stripped == '/account' ||
        stripped.startsWith('/account/') ||
        stripped == '/profile' ||
        stripped.startsWith('/profile/') ||
        stripped == '/orders' ||
        stripped.startsWith('/orders/') ||
        stripped == '/wishlist' ||
        stripped.startsWith('/wishlist/')) {
      return true;
    }
    if (stripped == '/search' || stripped.startsWith('/search/')) return true;
    if (stripped == '/blog' || stripped.startsWith('/blog/')) return true;
    return false;
  }

  static Future<void> syncCanGoBack(
    InAppWebViewController? controller,
    void Function(bool value, {WebUri? uri}) onUpdate, {
    WebUri? uri,
  }) async {
    if (controller == null) return;
    try {
      final canBack = await controller.canGoBack();
      final currentUri = uri ?? await controller.getUrl();
      onUpdate(canBack && !isMainTabUrl(currentUri), uri: currentUri);
    } catch (_) {}
  }

  static Future<void> handleTabAction(
    InAppWebViewController? controller,
    int index, {
    String barLanguage = 'ar',
    WebUri? currentUri,
  }) async {
    if (controller == null) return;
    final lang = normalizeLanguage(barLanguage);

    Future<void> loadStoreUrl(String url) {
      return controller.loadUrl(
        urlRequest: URLRequest(
          url: WebUri(url),
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
      );
    }

    WebUri? resolvedUri = currentUri;
    if (resolvedUri == null) {
      try {
        resolvedUri = await controller.getUrl();
      } catch (_) {}
    }

    final curHost = resolvedUri?.host.toLowerCase() ?? '';
    final curPath =
        resolvedUri?.path.toLowerCase().replaceAll(RegExp(r'/+$'), '') ?? '';
    final curQuery = resolvedUri?.query ?? '';

    if (index == 0) {
      // Home: smooth-scroll if already at active-language home, else navigate cleanly.
      final onHomeInLang =
          AppUrls.isStoreHost(curHost) &&
          curQuery.isEmpty &&
          (curPath == '/$lang' || (lang == 'ar' && curPath.isEmpty));
      if (onHomeInLang) {
        await controller.evaluateJavascript(
          source: "window.scrollTo({ top: 0, behavior: 'smooth' });",
        );
      } else {
        await loadStoreUrl(homeUrlForLanguage(lang));
      }
    } else if (index == 1) {
      // Categories: open native Salla drawer via helper, with safe URL fallback.
      dynamic opened;
      try {
        opened = await controller.evaluateJavascript(
          source: WebviewScripts.openCategoriesJs,
        );
      } catch (_) {
        opened = false;
      }
      final didOpenDrawer = opened == true || opened?.toString() == 'true';
      if (!didOpenDrawer) {
        await loadStoreUrl(categoriesUrlForLanguage(lang));
      }
    } else if (index == 2) {
      // Cart: reliably navigate to /$lang/cart (never staying stuck on Home).
      final onCartInLang =
          AppUrls.isStoreHost(curHost) &&
          (curPath == '/$lang/cart' || curPath == '/cart');
      if (onCartInLang) {
        await controller.evaluateJavascript(
          source: "window.scrollTo({ top: 0, behavior: 'smooth' });",
        );
      } else {
        await loadStoreUrl(cartUrlForLanguage(lang));
      }
    } else if (index == 3) {
      // Same-tab guard: already on /$lang/account/profile, /account/profile,
      // /$lang/profile, or /profile on velinaboutiquesa.com -> scroll to top.
      final onProfileInLang =
          AppUrls.isStoreHost(curHost) &&
          (curPath == '/$lang/account/profile' ||
              curPath == '/account/profile' ||
              curPath == '/$lang/profile' ||
              curPath == '/profile');
      if (onProfileInLang) {
        await controller.evaluateJavascript(
          source: "window.scrollTo({ top: 0, behavior: 'smooth' });",
        );
        return;
      }

      // Account:
      // - ONLY navigate to velinaboutiquesa.com/$lang/profile when verified logged in (`'logged_in'`).
      // - Guest / unknown stays on the current page with Salla's login modal open (never hits guest lock screen).
      dynamic handled;
      try {
        handled = await controller.evaluateJavascript(
          source: WebviewScripts.openAccountJs,
        );
      } catch (_) {
        handled = false;
      }
      final res = handled?.toString().trim();
      if (res == 'logged_in') {
        await loadStoreUrl(accountProfileUrlForLanguage(lang));
      }
    }
  }

  static Future<void> syncStoreMeta(
    InAppWebViewController? controller,
    Future<void> Function({
      int? cartCount,
      String? htmlLang,
      String? htmlDir,
      WebUri? uri,
    })
    onUpdate,
  ) async {
    if (controller == null) return;
    try {
      final uri = await controller.getUrl();
      final host = uri?.host.toLowerCase() ?? '';
      final path = uri?.path.toLowerCase() ?? '';
      final isCheckoutOrExternal =
          path.contains('/checkout') ||
          path.contains('/payment') ||
          host.contains('checkout') ||
          host.contains('payment') ||
          (host.isNotEmpty && !AppUrls.isStoreHost(host));
      if (isCheckoutOrExternal) return;

      final htmlLang = (await controller.evaluateJavascript(
        source: '(document.documentElement.lang || "").toLowerCase()',
      ))?.toString().trim();

      final htmlDir = (await controller.evaluateJavascript(
        source: '(document.documentElement.dir || "").toLowerCase()',
      ))?.toString().trim();

      final cartRes = await controller.evaluateJavascript(
        source:
            'document.querySelector(".cart-badge, .badge--count, [data-cart-count]")?.textContent || "0"',
      );
      final digits =
          cartRes?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '0';
      await onUpdate(
        cartCount: int.tryParse(digits) ?? 0,
        htmlLang: htmlLang,
        htmlDir: htmlDir,
        uri: uri,
      );
    } catch (_) {}
  }

  /// Silently refreshes Salla's cart badge & Flutter cart counter on the
  /// underlying main WebView after `ProductWebViewScreen` pops — WITHOUT
  /// reloading the page or disturbing scroll position.
  static Future<void> refreshCartSilently(
    InAppWebViewController? controller,
    void Function(int count) onCartCount,
  ) async {
    if (controller == null) return;
    try {
      const js = r'''
(function() {
  try {
    function pushCount(val) {
      if (typeof val === 'number' && !isNaN(val) && val >= 0) {
        if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
          window.flutter_inappwebview.callHandler('onCartCount', val);
        }
      }
    }
    function readDomCount() {
      var el = document.querySelector('.cart-badge, .badge--count, [data-cart-count]');
      if (!el) return null;
      var raw = el.getAttribute('data-cart-count') || el.textContent || '';
      var digits = raw.replace(/[^0-9]/g, '');
      return digits ? parseInt(digits, 10) : 0;
    }
    if (window.salla && salla.cart && typeof salla.cart.details === 'function') {
      Promise.resolve(salla.cart.details()).then(function(res) {
        var count = null;
        if (res && res.data) {
          if (typeof res.data.count === 'number') count = res.data.count;
          else if (typeof res.data.total_quantity === 'number') count = res.data.total_quantity;
          else if (res.data.cart && typeof res.data.cart.count === 'number') count = res.data.cart.count;
        }
        if (count === null) count = readDomCount();
        pushCount(count);
      }).catch(function() {
        pushCount(readDomCount());
      });
    }
    return readDomCount();
  } catch (e) {
    return null;
  }
})();
''';
      final res = await controller.evaluateJavascript(source: js);
      if (res is num) {
        onCartCount(res.toInt());
      } else if (res != null) {
        final parsed = int.tryParse(
          res.toString().replaceAll(RegExp(r'[^0-9]'), ''),
        );
        if (parsed != null) onCartCount(parsed);
      }
    } catch (_) {}
  }
}
