import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'webview_scripts.dart';

/// Preconfigured high-performance settings and tab endpoints for Salla WebView.
class VelinaWebViewSettings {
  const VelinaWebViewSettings._();

  static bool isMainTabUrl(WebUri? uri) {
    if (uri == null) return true;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    if (host.contains('accounts.salla.com')) return true;
    if (!host.contains('velinaboutiquesa.com')) return false;
    final stripped = path.replaceFirst(RegExp(r'^/(ar|en)(?=/|$)'), '');
    if (stripped.isEmpty && uri.query.isEmpty) return true;
    if (stripped == '/cart') return true;
    if (stripped == '/login' ||
        stripped.startsWith('/login/') ||
        stripped == '/customer' ||
        stripped.startsWith('/customer/')) {
      return true;
    }
    if (stripped == '/search' || stripped.startsWith('/search/')) return true;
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

  static Future<double?> readScrollY(InAppWebViewController? controller) async {
    if (controller == null) return null;
    try {
      final res = await controller.evaluateJavascript(
        source: 'window.scrollY || window.pageYOffset || document.documentElement.scrollTop || 0',
      );
      if (res is num) return res.toDouble();
      return double.tryParse(res?.toString() ?? '');
    } catch (_) {
      return null;
    }
  }

  static Future<void> restoreScrollY(
    InAppWebViewController? controller,
    double scrollY,
  ) async {
    if (controller == null || scrollY <= 0) return;
    final y = scrollY.round();
    try {
      await controller.evaluateJavascript(
        source: '''
(function(y) {
  try {
    if ('scrollRestoration' in history) history.scrollRestoration = 'manual';
    window.scrollTo(0, y);
    if (window._velinaRevealImages) window._velinaRevealImages();
    var tries = 0;
    function retry() {
      if (window._vTouch || tries >= 6) return;
      tries++;
      if (Math.abs((window.scrollY || 0) - y) > 12) {
        window.scrollTo(0, y);
        if (window._velinaRevealImages) window._velinaRevealImages();
        setTimeout(retry, 120);
      }
    }
    setTimeout(retry, 80);
  } catch (e) {}
})($y);
''',
      );
    } catch (_) {}
  }

  static Future<void> revealVisibleImages(
    InAppWebViewController? controller,
  ) async {
    if (controller == null) return;
    try {
      await controller.evaluateJavascript(
        source: '''
(function() {
  try {
    if (window._velinaRevealImages) {
      window._velinaRevealImages();
      return;
    }
    var vh = window.innerHeight || 800, margin = vh * 1.5;
    var imgs = document.querySelectorAll('img[data-src], img[loading="lazy"], img.lazy, img.my-lazy');
    for (var i = 0; i < imgs.length; i++) {
      var img = imgs[i], r = img.getBoundingClientRect();
      if (r.width === 0 && r.height === 0 && window.getComputedStyle(img).display === 'none') continue;
      if (r.bottom < -margin || r.top > vh + margin) continue;
      var ds = img.getAttribute('data-src');
      if (ds && img.getAttribute('src') !== ds) {
        img.setAttribute('src', ds);
        img.removeAttribute('data-src');
      }
      img.setAttribute('loading', 'eager');
      img.setAttribute('decoding', 'sync');
      if (img.classList) {
        if (img.classList.contains('lazy')) img.classList.add('loaded');
        if (img.classList.contains('my-lazy')) img.classList.add('my-loaded');
      }
      img.style.setProperty('opacity', '1', 'important');
    }
    window.dispatchEvent(new Event('scroll'));
    window.dispatchEvent(new Event('resize'));
  } catch (e) {}
})();
''',
      );
    } catch (_) {}
  }

  static final InAppWebViewSettings settings = InAppWebViewSettings(
    javaScriptEnabled: true,
    cacheEnabled: true,
    incognito: false,
    cacheMode: CacheMode.LOAD_CACHE_ELSE_NETWORK,
    domStorageEnabled: true,
    databaseEnabled: true,
    sharedCookiesEnabled: true,
    thirdPartyCookiesEnabled: true,
    hardwareAcceleration: true,
    offscreenPreRaster: false,
    rendererPriorityPolicy: RendererPriorityPolicy(
      rendererRequestedPriority: RendererPriority.RENDERER_PRIORITY_IMPORTANT,
      waivedWhenNotVisible: false,
    ),
    decelerationRate: ScrollViewDecelerationRate.NORMAL,
    allowsBackForwardNavigationGestures: true,
    disableHorizontalScroll: false,
    disableVerticalScroll: false,
    allowsInlineMediaPlayback: true,
    transparentBackground: false,
    supportZoom: false,
    javaScriptCanOpenWindowsAutomatically: true,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
    isInspectable: kDebugMode,
  );

  static Future<void> handleTabAction(
    InAppWebViewController? controller,
    int index, {
    bool isArabic = true,
  }) async {
    if (controller == null) return;
    final lang = isArabic ? 'ar' : 'en';
    if (index == 0) {
      final target = 'https://velinaboutiquesa.com/$lang';
      final cur =
          (await controller.getUrl())?.toString().toLowerCase().replaceAll(
            RegExp(r'/+$'),
            '',
          ) ??
          '';
      final tgt = target.toLowerCase().replaceAll(RegExp(r'/+$'), '');
      if (cur == tgt ||
          cur == 'https://velinaboutiquesa.com' ||
          cur == 'https://velinaboutiquesa.com/$lang') {
        await controller.evaluateJavascript(
          source: "window.scrollTo({ top: 0, behavior: 'smooth' });",
        );
        return;
      }
      final history = await controller.getCopyBackForwardList();
      final list = history?.list;
      final currentIdx = history?.currentIndex;
      if (list != null && currentIdx != null) {
        for (int i = currentIdx - 1; i >= 0; i--) {
          final u =
              list[i].url?.toString().toLowerCase().replaceAll(
                RegExp(r'/+$'),
                '',
              ) ??
              '';
          if (u == 'https://velinaboutiquesa.com' ||
              u == 'https://velinaboutiquesa.com/$lang' ||
              u == tgt) {
            await controller.goBackOrForward(steps: i - currentIdx);
            return;
          }
        }
      }
      await controller.loadUrl(
        urlRequest: URLRequest(
          url: WebUri(target),
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
      );
    } else if (index == 1) {
      final cur = (await controller.getUrl())?.toString().toLowerCase() ?? '';
      if (cur.contains('/cart')) {
        await controller.evaluateJavascript(
          source: "window.scrollTo({ top: 0, behavior: 'smooth' });",
        );
      } else {
        await controller.loadUrl(
          urlRequest: URLRequest(
            url: WebUri('https://velinaboutiquesa.com/$lang/cart'),
            cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
          ),
        );
      }
    } else if (index == 2) {
      await controller.evaluateJavascript(
        source: WebviewScripts.loginTriggerJs,
      );
    } else if (index == 3) {
      await controller.evaluateJavascript(
        source: WebviewScripts.searchTriggerJs,
      );
    }
  }

  static Future<void> syncStoreMeta(
    InAppWebViewController? controller,
    void Function({int? cartCount, bool? isArabic}) onUpdate,
  ) async {
    if (controller == null) return;
    try {
      final uri = await controller.getUrl();
      final host = uri?.host.toLowerCase() ?? '';
      final path = uri?.path.toLowerCase() ?? '';
      final isCheckoutOrExternal =
          path.contains('/checkout') ||
          host.contains('checkout') ||
          (host.isNotEmpty && !host.contains('velinaboutiquesa.com'));
      if (isCheckoutOrExternal) return;

      bool? isAr;
      if (path == '/en' || path.startsWith('/en/')) {
        isAr = false;
      } else if (path == '/ar' || path.startsWith('/ar/')) {
        isAr = true;
      } else {
        final dir = (await controller.evaluateJavascript(
          source: '(document.documentElement.dir || "").toLowerCase()',
        ))?.toString().trim();
        if (dir == 'rtl') {
          isAr = true;
        } else if (dir == 'ltr') {
          isAr = false;
        } else {
          final lang = (await controller.evaluateJavascript(
            source: '(document.documentElement.lang || "").toLowerCase()',
          ))?.toString().trim();
          if (lang != null && lang.isNotEmpty) {
            isAr = !lang.startsWith('en');
          }
        }
      }

      final cartRes = await controller.evaluateJavascript(
        source:
            'document.querySelector(".cart-badge, .badge--count, [data-cart-count]")?.textContent || "0"',
      );
      final digits =
          cartRes?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '0';
      onUpdate(cartCount: int.tryParse(digits) ?? 0, isArabic: isAr);
    } catch (_) {}
  }
}
