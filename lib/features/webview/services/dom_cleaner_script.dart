import 'dart:convert';

import 'dom_cleaner_css.dart';

/// Clean, host-scoped DOM cleaner, sticky bottom-bar detector, prefetching
/// engine, and reactive overlay/language watcher for Velina WebView.
///
/// Strictly scoped to `velinaboutiquesa.com` main frame and never registers
/// an `unload` listener so browser `bfcache` stays active.
class DomCleanerScript {
  const DomCleanerScript._();

  /// Encodes a Dart string into a guaranteed-valid JavaScript string literal
  /// (safe against backticks, quotes, backslashes, `</script`, and line
  /// separators).
  static String _jsStringLiteral(String value) => jsonEncode(value)
      .replaceAll('\u2028', r'\u2028')
      .replaceAll('\u2029', r'\u2029')
      .replaceAll('</', r'<\/');

  /// Default logical pixel clearance reserved for the floating native bottom
  /// navigation bar before Flutter supplies the exact device-measured value.
  static const double defaultNavClearancePx = 92.0;

  /// Builds the `AT_DOCUMENT_START` script (`forMainFrameOnly: true`) to inject
  /// `<style id="velina-early-hide">` directly onto `document.documentElement`
  /// before first paint, mark root classes, set `--velina-nav-clearance`, guard
  /// against React/SPA hydration wiping `<html class>` or `<head>` styles, and
  /// immediately suppress dynamically-injected WhatsApp/footer nodes.
  static String buildStartScript({
    double navClearancePx = defaultNavClearancePx,
    bool hasNativeBottomNav = true,
  }) {
    final safeClearance = navClearancePx.clamp(0.0, 260.0).toDouble();
    final clearanceNum = safeClearance.toStringAsFixed(1);
    final hasNavLiteral = hasNativeBottomNav ? 'true' : 'false';
    final earlyHideCssLiteral = _jsStringLiteral(DomCleanerCss.earlyHideCss);
    final cleanCssLiteral = _jsStringLiteral(DomCleanerCss.css);
    return '''
(function() {
  try {
    if (window.self !== window.top) return;
    var host = (window.location && window.location.hostname || '').toLowerCase();
    var isStore = host === 'velinaboutiquesa.com' || host.endsWith('.velinaboutiquesa.com');
    if (!isStore) return;

    var docEl = document.documentElement;
    if (!docEl) return;

    var ua = navigator.userAgent || '';
    var isIos = /(iPhone|iPad|iPod)/i.test(ua) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

    window.__velinaHasNativeNav = $hasNavLiteral;
    window.__velinaNavClearancePx = $clearanceNum;
    window.__velinaEarlyHideCss = $earlyHideCssLiteral;
    window.__velinaCleanCss = $cleanCssLiteral;

    /* Inject unscoped early-hide stylesheet directly on documentElement BEFORE
       <head> or <body> finishes parsing so WhatsApp pill, store footer, and
       mobile bottom bar never paint even a single frame. */
    function ensureEarlyHideStyle() {
      var d = document.documentElement;
      if (!d) return;
      var early = document.getElementById('velina-early-hide');
      if (!early) {
        early = document.createElement('style');
        early.id = 'velina-early-hide';
        early.textContent = window.__velinaEarlyHideCss || '';
        d.appendChild(early);
      } else if (early.parentNode !== d) {
        d.appendChild(early);
      }
    }
    ensureEarlyHideStyle();

    var inRootEnsure = false;
    function applyRouteClasses() {
      var d = document.documentElement;
      if (!d) return;
      var path = (window.location && window.location.pathname || '').toLowerCase();
      var strippedPath = path.replace(/\\/+\$/, '').replace(/^\\/(ar|en)(?=\\/|\$)/, '').replace(/\\/+\$/, '');
      var isCart = strippedPath === '/cart' || strippedPath.indexOf('/cart/') === 0;
      var isProfile = strippedPath === '/profile' ||
        strippedPath.indexOf('/profile/') === 0 ||
        strippedPath === '/account' ||
        strippedPath.indexOf('/account/') === 0;
      var isCheckout = host.indexOf('checkout') !== -1 ||
        host.indexOf('payment') !== -1 ||
        path.indexOf('/checkout') !== -1 ||
        path.indexOf('/payment') !== -1;
      var isProduct = /\\/p\\d+(?:\$|[/?#])/i.test(path);
      var hideNav = window.__velinaHasNativeNav === false || isCheckout || isProduct;
      if (d.classList.contains('velina-cart-page') !== isCart) d.classList.toggle('velina-cart-page', isCart);
      if (d.classList.contains('velina-profile-page') !== isProfile) d.classList.toggle('velina-profile-page', isProfile);
      if (d.classList.contains('velina-checkout') !== isCheckout) d.classList.toggle('velina-checkout', isCheckout);
      if (d.classList.contains('velina-hide-nav') !== hideNav) d.classList.toggle('velina-hide-nav', hideNav);
    }

    function ensureVelinaRootAndStyle() {
      if (inRootEnsure) return;
      inRootEnsure = true;
      try {
        var d = document.documentElement;
        if (!d) return;
        ensureEarlyHideStyle();
        if (!d.classList.contains('velina-app')) d.classList.add('velina-app');
        if (isIos && !d.classList.contains('velina-ios')) d.classList.add('velina-ios');

        var px = typeof window.__velinaNavClearancePx === 'number'
          ? window.__velinaNavClearancePx
          : $clearanceNum;
        var val = px.toFixed(1) + 'px';
        if (d.style.getPropertyValue('--velina-nav-clearance').trim() !== val) {
          d.style.setProperty('--velina-nav-clearance', val);
        }

        applyRouteClasses();

        var target = document.head || d;
        var style = document.getElementById('velina-clean-style');
        if (!style) {
          style = document.createElement('style');
          style.id = 'velina-clean-style';
          style.textContent = window.__velinaCleanCss || '';
          target.appendChild(style);
        } else if (style.parentNode !== target || target.lastElementChild !== style) {
          target.appendChild(style);
        }
      } finally {
        inRootEnsure = false;
      }
    }

    window.__velinaEnsureRoot = ensureVelinaRootAndStyle;
    window.__velinaSetNavClearance = function(px) {
      try {
        var n = Number(px);
        if (!isFinite(n) || n < 0) return;
        window.__velinaNavClearancePx = Math.min(260, Math.max(0, n));
        ensureVelinaRootAndStyle();
        if (typeof window._velinaForceSync === 'function') {
          window._velinaForceSync();
        }
      } catch (e) {}
    };

    ensureVelinaRootAndStyle();

    /* Guard against React/TanStack full-document hydration wiping <html class> or <head> styles */
    if (!window.__velinaRootGuard && typeof MutationObserver === 'function') {
      window.__velinaRootGuard = true;
      new MutationObserver(function() {
        ensureVelinaRootAndStyle();
      }).observe(docEl, {
        attributes: true,
        attributeFilter: ['class', 'style']
      });

      var attachHeadGuard = function() {
        if (document.head && !window.__velinaHeadGuard) {
          window.__velinaHeadGuard = true;
          new MutationObserver(function() {
            ensureVelinaRootAndStyle();
          }).observe(document.head, { childList: true });
        }
      };
      attachHeadGuard();
      if (!window.__velinaHeadGuard) {
        document.addEventListener('DOMContentLoaded', attachHeadGuard, { once: true });
      }
    }

    /* Early microtask MutationObserver at AT_DOCUMENT_START: immediately hide
       dynamically-injected WhatsApp widgets (Moatmt Shadow DOM / Aali .wa-widget),
       store footers, and mobile bottom bars before the browser paints a frame. */
    if (!window.__velinaEarlyObserver && typeof MutationObserver === 'function') {
      window.__velinaEarlyObserver = true;
      var MODAL_SKIP = 'salla-modal, salla-login-modal, .modal, .s-modal, [role="dialog"], [aria-modal="true"]';
      function hideEarlyNode(el) {
        if (!el || el.nodeType !== 1) return;
        if (el.closest && el.closest(MODAL_SKIP)) return;
        el.style.setProperty('display', 'none', 'important');
        el.style.setProperty('visibility', 'hidden', 'important');
        el.style.setProperty('opacity', '0', 'important');
        el.style.setProperty('pointer-events', 'none', 'important');
        if (el.shadowRoot) {
          var inner = el.shadowRoot.querySelectorAll('#moatmt_chat_widget, #moatmt-widget-send-button, #moatmt-widget-send-button-no-text, .moatmt-chat-box');
          for (var s = 0; s < inner.length; s++) {
            inner[s].style.setProperty('display', 'none', 'important');
          }
        }
      }
      function inspectEarlyNode(node) {
        if (!node || node.nodeType !== 1) return;
        var tag = (node.tagName || '').toLowerCase();
        var id = (node.id || '').toLowerCase();
        var cls = typeof node.className === 'string' ? node.className.toLowerCase() : '';
        if (id === 'moatmt-whatsapp-widget-host' ||
            id.indexOf('moatmt') !== -1 ||
            cls.indexOf('moatmt') !== -1 ||
            tag.indexOf('moatmt') !== -1 ||
            tag === 'salla-chat-widget' ||
            tag === 'salla-floating-button' ||
            tag === 'salla-footer' ||
            tag === 'salla-bottom-nav' ||
            (node.classList && (
              node.classList.contains('wa-widget') ||
              node.classList.contains('wa-widget-outer') ||
              node.classList.contains('whatsapp-widget') ||
              node.classList.contains('floating-whatsapp') ||
              node.classList.contains('wa-floating') ||
              node.classList.contains('store-footer') ||
              node.classList.contains('mobile-nav-outer') ||
              node.classList.contains('mobile-nav-inner')
            ))) {
          hideEarlyNode(node);
          return;
        }
        if (node.firstElementChild && node.querySelectorAll &&
            tag !== 'script' && tag !== 'style' && tag !== 'link' && tag !== 'meta' &&
            tag !== 'span' && tag !== 'a' && tag !== 'i' && tag !== 'svg' &&
            tag !== 'img' && tag !== 'p' && tag !== 'li' && tag !== 'path' &&
            tag !== 'source' && tag !== 'picture' && tag !== 'input' &&
            tag !== 'button' && tag !== 'label') {
          var nested = node.querySelectorAll(
            '#moatmt-whatsapp-widget-host, [id*="moatmt"], .wa-widget, .wa-widget-outer, footer.store-footer, footer.mobile-nav-outer, .mobile-nav-inner, salla-chat-widget, salla-floating-button'
          );
          for (var j = 0; j < nested.length; j++) {
            hideEarlyNode(nested[j]);
          }
        }
      }
      new MutationObserver(function(muts) {
        for (var i = 0; i < muts.length; i++) {
          var added = muts[i].addedNodes;
          if (!added || !added.length) continue;
          for (var k = 0; k < added.length; k++) {
            inspectEarlyNode(added[k]);
          }
        }
      }).observe(docEl, { childList: true, subtree: true });
    }

    /* Warm DNS/TLS connections for Salla core CDNs once per document */
    if (!window.__velinaPreconnectInit) {
      window.__velinaPreconnectInit = true;
      var cdnOrigins = [
        'https://cdn.salla.sa',
        'https://cdn.assets.salla.network',
        'https://cdn.salla.cloud',
        'https://cdn.themes.salla.network',
        'https://cdn.files.salla.network',
        'https://fonts.gstatic.com',
        'https://accounts.salla.com'
      ];
      var headTarget = document.head || docEl;
      for (var i = 0; i < cdnOrigins.length; i++) {
        var origin = cdnOrigins[i];
        if (!document.querySelector('link[rel="preconnect"][href="' + origin + '"]')) {
          var link = document.createElement('link');
          link.rel = 'preconnect';
          link.href = origin;
          link.crossOrigin = 'anonymous';
          link.setAttribute('data-velina-preconnect', '1');
          headTarget.appendChild(link);
        }
      }
    }
  } catch (e) {}
})();
''';
  }

  /// Default `AT_DOCUMENT_START` script (`forMainFrameOnly: true`) using
  /// [defaultNavClearancePx].
  static final String startScript = buildStartScript();

  /// Runs at `AT_DOCUMENT_END` (`forMainFrameOnly: true`) for sticky product &
  /// active-cart bottom-bar detection, mobile drawer close-button cleanup,
  /// Speculation Rules / iOS prefetching, floating widget cleanup, debounced
  /// overlay detection, confirmed language sync, and bottom-nav JS helpers.
  static const String endScript = r'''
(function() {
  try {
    if (window.self !== window.top) return;
    var host = (window.location && window.location.hostname || '').toLowerCase();
    var isStore = host === 'velinaboutiquesa.com' || host.endsWith('.velinaboutiquesa.com');
    if (!isStore) return;
    if (window.__velinaEndInit) return;
    window.__velinaEndInit = true;

    function callFlutter(name, payload) {
      try {
        if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
          window.flutter_inappwebview.callHandler(name, payload);
        }
      } catch (e) {}
    }

    function isCheckoutRoute() {
      var h = (window.location && window.location.hostname || '').toLowerCase();
      var p = (window.location && window.location.pathname || '').toLowerCase();
      return h.indexOf('checkout') !== -1 ||
        h.indexOf('payment') !== -1 ||
        p.indexOf('/checkout') !== -1 ||
        p.indexOf('/payment') !== -1;
    }

    function isProductRoute() {
      var p = (window.location && window.location.pathname || '').toLowerCase();
      return /\/p\d+(?:$|[/?#])/i.test(p);
    }

    function isCartRoute() {
      var p = (window.location && window.location.pathname || '').toLowerCase().replace(/\/+$/, '');
      var stripped = p.replace(/^\/(ar|en)(?=\/|$)/, '').replace(/\/+$/, '');
      return stripped === '/cart' || stripped.indexOf('/cart/') === 0;
    }

    function isProfileRoute() {
      var p = (window.location && window.location.pathname || '').toLowerCase().replace(/\/+$/, '');
      var stripped = p.replace(/^\/(ar|en)(?=\/|$)/, '').replace(/\/+$/, '');
      return stripped === '/profile' ||
        stripped.indexOf('/profile/') === 0 ||
        stripped === '/account' ||
        stripped.indexOf('/account/') === 0;
    }

    function isRenderedBox(node, minW, minH) {
      if (!node || !node.isConnected) return false;
      var r = node.getBoundingClientRect();
      if (r.width < (minW || 40) || r.height < (minH || 40)) return false;
      if (r.bottom <= 0 || r.top >= window.innerHeight || r.right <= 0 || r.left >= window.innerWidth) {
        return false;
      }
      var cur = node;
      while (cur && cur.nodeType === 1) {
        if (cur.getAttribute('aria-hidden') === 'true') return false;
        var st = window.getComputedStyle(cur);
        if (st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) < 0.05) {
          return false;
        }
        cur = cur.parentElement || (cur.getRootNode && cur.getRootNode().host) || null;
      }
      return true;
    }

    function isClickableVisible(node) {
      if (!node || !node.isConnected) return false;
      var r = node.getBoundingClientRect();
      if (r.width < 8 || r.height < 8) return false;
      var cur = node;
      while (cur && cur.nodeType === 1) {
        if (cur.getAttribute('aria-hidden') === 'true') return false;
        var st = window.getComputedStyle(cur);
        if (st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) < 0.05) {
          return false;
        }
        cur = cur.parentElement || (cur.getRootNode && cur.getRootNode().host) || null;
      }
      return true;
    }

    /* 1. Detect product pages & visible fixed/sticky purchase/cart bars */
    var STICKY_BAR_SELECTORS = [
      '.sticky-product-bar',
      '[class*="sticky-product"]',
      '[class*="product-sticky"]',
      '.s-product-sticky',
      '.cart-submit-wrap',
      '[class*="cart-summary-sticky"]',
      '[class*="sticky-cart"]',
      '[class*="cart-footer"]',
      '[class*="summary-footer"]'
    ].join(',');

    function hasProductOrCartAction(el) {
      if (!el || !el.querySelector) return false;
      if (el.querySelector('salla-add-product-button, salla-quick-buy, salla-quantity-input, button[type="submit"], [data-cart-submit]')) {
        return true;
      }
      var txt = (el.textContent || '').toLowerCase();
      return txt.indexOf('أضف إلى السلة') !== -1 ||
        txt.indexOf('اضف للسلة') !== -1 ||
        txt.indexOf('اشتر الآن') !== -1 ||
        txt.indexOf('إتمام الطلب') !== -1 ||
        txt.indexOf('اتمام الطلب') !== -1 ||
        txt.indexOf('الإجمالي') !== -1 ||
        txt.indexOf('add to cart') !== -1 ||
        txt.indexOf('buy now') !== -1 ||
        txt.indexOf('checkout') !== -1;
    }

    function detectStickyBottomActionBar() {
      var checkout = isCheckoutRoute();
      if (checkout) return true;
      if (isCartRoute() || isProfileRoute()) return false;

      if (isProductRoute()) return true;
      if (document.body && document.body.classList.contains('product-single')) {
        return true;
      }

      // Single-product purchase button outside product listing cards.
      var addBtn = document.querySelector(
        'form.product-form salla-add-product-button, .product-single salla-add-product-button, .sticky-product-bar salla-add-product-button'
      );
      if (addBtn && isRenderedBox(addBtn, 60, 30)) {
        return true;
      }

      var vh = window.innerHeight || 0;
      var vw = window.innerWidth || 0;
      if (vh <= 0 || vw <= 0) return false;

      var known = document.querySelectorAll(STICKY_BAR_SELECTORS);
      for (var i = 0; i < known.length; i++) {
        var kEl = known[i];
        var kst = window.getComputedStyle(kEl);
        if (kst.position !== 'fixed' && kst.position !== 'sticky') continue;
        if (!isRenderedBox(kEl, vw * 0.5, 40)) continue;
        var kr = kEl.getBoundingClientRect();
        if (kr.bottom >= vh - 48 && kr.height <= 280) {
          return true;
        }
      }

      var path = (window.location.pathname || '').toLowerCase();
      var onCartOrProduct = path.indexOf('/cart') !== -1 ||
        !!document.querySelector('.product-form, form[action*="cart"]');
      if (onCartOrProduct && document.body) {
        var nodes = document.body.querySelectorAll(
          'body > div, body > section, body > form, body > aside, [style*="fixed"], [style*="sticky"], [class*="sticky"], [class*="fixed"], [class*="cart-summary"], [class*="cart-footer"], [class*="product-bar"]'
        );
        for (var j = 0; j < nodes.length; j++) {
          var el = nodes[j];
          if (el.closest('header, nav, salla-modal, salla-login-modal, [role="dialog"]')) continue;
          var st = window.getComputedStyle(el);
          if (st.position !== 'fixed' && st.position !== 'sticky') continue;
          if (!isRenderedBox(el, vw * 0.55, 42)) continue;
          var r = el.getBoundingClientRect();
          if (r.height > 280 || r.bottom < vh - 48 || r.top > vh) continue;
          if (hasProductOrCartAction(el)) {
            return true;
          }
        }
      }

      return false;
    }

    var SITE_FOOTER_SELECTOR = [
      'footer.store-footer',
      '.store-footer',
      '.store-footer__inner',
      '[class*="store-footer"]',
      '#footer',
      'salla-footer',
      '.s-footer',
      '.s-footer-wrapper',
      'footer.mobile-nav-outer',
      '.mobile-nav-outer',
      '.mobile-nav-inner',
      '#mobile-nav',
      '.mobile-nav',
      '.s-bottom-nav',
      'salla-bottom-nav'
    ].join(',');

    function hideStoreFooters() {
      var nodes = document.querySelectorAll(SITE_FOOTER_SELECTOR);
      for (var i = 0; i < nodes.length; i++) {
        var el = nodes[i];
        if (!el || el.nodeType !== 1) continue;
        if (el.closest && el.closest(
          'salla-modal, salla-login-modal, .modal, .s-modal, [role="dialog"], [aria-modal="true"]'
        )) {
          continue;
        }
        if (!el.classList.contains('velina-hidden-footer')) {
          el.classList.add('velina-hidden-footer');
        }
        if (el.style.getPropertyValue('display') !== 'none' ||
            el.style.getPropertyPriority('display') !== 'important') {
          el.style.setProperty('display', 'none', 'important');
        }
        if (el.style.getPropertyValue('height') !== '0px' ||
            el.style.getPropertyPriority('height') !== 'important') {
          el.style.setProperty('height', '0px', 'important');
        }
        if (el.style.getPropertyValue('margin') !== '0px' ||
            el.style.getPropertyPriority('margin') !== 'important') {
          el.style.setProperty('margin', '0px', 'important');
        }
        if (el.style.getPropertyValue('padding') !== '0px' ||
            el.style.getPropertyPriority('padding') !== 'important') {
          el.style.setProperty('padding', '0px', 'important');
        }
        if (el.style.getPropertyValue('overflow') !== 'hidden' ||
            el.style.getPropertyPriority('overflow') !== 'important') {
          el.style.setProperty('overflow', 'hidden', 'important');
        }
      }
    }

    function clearLiftedCartBars() {
      var lifted = document.querySelectorAll('[data-velina-lifted="1"], .velina-cart-checkout-bar');
      for (var i = 0; i < lifted.length; i++) {
        var el = lifted[i];
        el.classList.remove('velina-cart-checkout-bar');
        if (el.getAttribute('data-velina-lifted') === '1') {
          el.removeAttribute('data-velina-lifted');
          el.style.removeProperty('bottom');
          el.style.removeProperty('padding-bottom');
          el.style.removeProperty('margin-bottom');
          el.style.removeProperty('z-index');
        }
      }
    }

    function dockCartCheckoutBar() {
      var docEl = document.documentElement;
      var navVisible = window.__velinaHasNativeNav !== false &&
        !isCheckoutRoute() &&
        !(docEl && docEl.classList.contains('velina-hide-nav'));
      if (!isCartRoute() || !navVisible) {
        clearLiftedCartBars();
        return;
      }

      var vh = window.innerHeight || 0;
      var vw = window.innerWidth || 0;
      if (vh <= 0 || vw <= 0) return;

      var clearancePx = typeof window.__velinaNavClearancePx === 'number'
        ? window.__velinaNavClearancePx
        : 92;
      var liftBottom = (clearancePx + 8).toFixed(1) + 'px';

      var nodes = document.querySelectorAll(
        '.s-cart-summary-card.s-cart-summary-card--mobile, .aali-cart-summary-card.s-cart-summary-card, salla-cart-summary-card, .s-cart-summary-card, .cart-submit-wrap, [class*="cart-summary"], [class*="sticky-cart"], [class*="cart-footer"], [data-cart-submit]'
      );
      for (var i = 0; i < nodes.length; i++) {
        var target = nodes[i];
        if (!target || !target.isConnected) continue;
        if (target.closest('header, nav, salla-modal, salla-login-modal, .modal, .s-modal, [role="dialog"], [aria-modal="true"]')) continue;
        var st = window.getComputedStyle(target);
        while (st.position !== 'fixed' && st.position !== 'sticky' &&
               target.parentElement && target.parentElement !== document.body) {
          target = target.parentElement;
          st = window.getComputedStyle(target);
        }
        if (st.position !== 'fixed' && st.position !== 'sticky') continue;
        var r = target.getBoundingClientRect();
        if (r.width < vw * 0.45 || r.height < 40 || r.height > vh * 0.85 || r.bottom < vh - 340) continue;
        var tagLower = (target.tagName || '').toLowerCase();
        var isKnownCartCard = target.classList.contains('s-cart-summary-card') ||
          target.classList.contains('aali-cart-summary-card') ||
          tagLower === 'salla-cart-summary-card';
        if (!isKnownCartCard &&
            !hasProductOrCartAction(target) &&
            (target.textContent || '').indexOf('المجموع') === -1) {
          continue;
        }

        var zVal = target.classList.contains('s-cart-summary-card--open') ? '45' : '40';
        if (!target.classList.contains('velina-cart-checkout-bar')) {
          target.classList.add('velina-cart-checkout-bar');
        }
        if (target.getAttribute('data-velina-lifted') !== '1') {
          target.setAttribute('data-velina-lifted', '1');
        }
        if (target.style.getPropertyValue('bottom') !== liftBottom ||
            target.style.getPropertyPriority('bottom') !== 'important') {
          target.style.setProperty('bottom', liftBottom, 'important');
        }
        if (target.style.getPropertyValue('padding-bottom') !== '0px' ||
            target.style.getPropertyPriority('padding-bottom') !== 'important') {
          target.style.setProperty('padding-bottom', '0px', 'important');
        }
        if (target.style.getPropertyValue('margin-bottom') !== '0px' ||
            target.style.getPropertyPriority('margin-bottom') !== 'important') {
          target.style.setProperty('margin-bottom', '0px', 'important');
        }
        if (target.style.getPropertyValue('z-index') !== zVal ||
            target.style.getPropertyPriority('z-index') !== 'important') {
          target.style.setProperty('z-index', zVal, 'important');
        }
      }
    }

    var checkedBrandingNodes = typeof WeakSet === 'function' ? new WeakSet() : null;
    function hideSallaBranding() {
      var nodes = document.querySelectorAll(
        'a[href*="salla.sa"], a[href*="salla.com"]:not([href*="accounts.salla.com"]), [class*="powered-by"], [class*="salla-logo"]'
      );
      for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        if (checkedBrandingNodes && checkedBrandingNodes.has(n)) continue;
        if (checkedBrandingNodes) checkedBrandingNodes.add(n);
        if (!n.closest('header, nav, main form, salla-modal, salla-login-modal, salla-product-card, [role="dialog"]')) {
          n.classList.add('velina-hidden-branding');
        }
      }
      var boxes = document.querySelectorAll('[class*="footer"], [class*="powered"], [class*="copyright"]');
      for (var j = 0; j < boxes.length; j++) {
        var box = boxes[j];
        if (checkedBrandingNodes && checkedBrandingNodes.has(box)) continue;
        if (checkedBrandingNodes) checkedBrandingNodes.add(box);
        if (box.closest('header, nav, form, salla-modal, salla-login-modal, salla-product-card, [role="dialog"]')) continue;
        if (box.querySelector('main, header, nav, form, input, #app, salla-product-card')) continue;
        var txt = (box.textContent || '').trim();
        if (txt.length > 0 && txt.length <= 160 &&
            (txt.indexOf('مدعوم من سلة') !== -1 || txt.toLowerCase().indexOf('powered by salla') !== -1)) {
          box.classList.add('velina-hidden-branding');
        }
      }
    }

    var loginSpinnerTimer = null;
    function hideLoginSpinner() {
      if (loginSpinnerTimer) { clearTimeout(loginSpinnerTimer); loginSpinnerTimer = null; }
      var sp = document.getElementById('velina-login-spinner');
      if (sp && sp.parentNode) sp.parentNode.removeChild(sp);
    }

    function hasVisibleLoginForm() {
      var hosts = document.querySelectorAll(
        'salla-login-modal, .s-login-modal, salla-modal[visible]:not(.s-hidden), [role="dialog"]'
      );
      for (var i = 0; i < hosts.length; i++) {
        var h = hosts[i];
        var input = (h.querySelector && h.querySelector('input:not([type="hidden"])')) ||
          (h.shadowRoot && h.shadowRoot.querySelector('input:not([type="hidden"])'));
        if (input && isRenderedBox(input, 40, 20)) return true;
      }
      return false;
    }

    function syncLoginSpinner() {
      if (!document.getElementById('velina-login-spinner')) return;
      if (hasVisibleLoginForm()) {
        hideLoginSpinner();
        return;
      }
      var iframe = document.querySelector('salla-login-modal iframe, .s-login-modal iframe');
      if (!iframe) return;
      if (iframe.getAttribute('loading') === 'lazy') iframe.removeAttribute('loading');
      if (iframe.getAttribute('data-velina-loaded') === '1') {
        hideLoginSpinner();
        return;
      }
      if (!iframe.getAttribute('data-velina-watched')) {
        iframe.setAttribute('data-velina-watched', '1');
        iframe.addEventListener('load', function() {
          iframe.setAttribute('data-velina-loaded', '1');
          setTimeout(hideLoginSpinner, 250);
        }, { once: true });
      }
    }

    function showLoginSpinner() {
      if (!document.body || document.getElementById('velina-login-spinner')) return;
      if (hasVisibleLoginForm()) return;
      var sp = document.createElement('div');
      sp.id = 'velina-login-spinner';
      sp.setAttribute('aria-hidden', 'true');
      document.body.appendChild(sp);
      if (loginSpinnerTimer) clearTimeout(loginSpinnerTimer);
      loginSpinnerTimer = setTimeout(hideLoginSpinner, 10000);
      syncLoginSpinner();
    }

    function notifyLoginOpening() {
      if (document.documentElement) {
        document.documentElement.classList.add('velina-overlay-open');
      }
      if (lastModal !== true) {
        lastModal = true;
        callFlutter('onModalState', true);
      }
      showLoginSpinner();
      scheduleSync(60);
    }

    function bindSallaModalEvents() {
      if (window.__velinaLoginEventsBound) return;
      if (!window.salla || !salla.event || typeof salla.event.on !== 'function') return;
      window.__velinaLoginEventsBound = true;
      salla.event.on('login::open', notifyLoginOpening);
      salla.event.on('salla.login.dialog.open', notifyLoginOpening);
      salla.event.on('salla-login::ready', hideLoginSpinner);
      var onModalClosed = function() {
        hideLoginSpinner();
        scheduleSync(60);
        setTimeout(function() { runSync(false); }, 400);
      };
      salla.event.on('modal::close', onModalClosed);
      salla.event.on('salla-login::closing', onModalClosed);
      salla.event.on('salla-login::dismissed', onModalClosed);
    }

    var lastStickyBar = null;
    function syncStickyBottomBarState(force) {
      var checkout = isCheckoutRoute();
      var cartPage = isCartRoute();
      var profilePage = isProfileRoute();
      var hasSticky = detectStickyBottomActionBar();
      var docEl = document.documentElement;
      if (docEl) {
        docEl.classList.toggle('velina-cart-page', cartPage);
        docEl.classList.toggle('velina-profile-page', profilePage);
        docEl.classList.toggle('velina-checkout', checkout);
        docEl.classList.toggle(
          'velina-hide-nav',
          window.__velinaHasNativeNav === false || checkout || hasSticky
        );
      }
      if (force || hasSticky !== lastStickyBar) {
        lastStickyBar = hasSticky;
        callFlutter('stickyBottomBar', hasSticky);
      }
    }

    /* 2. Hide Salla mobile drawer red X close button (keep modal closes intact) */
    var MODAL_GUARD_SELECTOR =
      'salla-login-modal, salla-modal, salla-localization-modal, .s-login-modal, .s-modal, [role="dialog"], [aria-modal="true"], [class*="filter"]';

    function hideDrawerCloseNode(el) {
      if (!el || el.nodeType !== 1) return;
      if (el.closest && el.closest(MODAL_GUARD_SELECTOR)) return;
      el.classList.add('velina-hidden-drawer-close');
      el.style.setProperty('display', 'none', 'important');
      el.style.setProperty('visibility', 'hidden', 'important');
      el.style.setProperty('pointer-events', 'none', 'important');
    }

    function hideMobileDrawerCloseButton() {
      var direct = document.querySelectorAll(
        '.close-mobile-menu, #mobile-menu .close-mobile-menu, .mm-menu .close-mobile-menu, salla-menu-drawer .close-mobile-menu, [class*="close-mobile-menu"], .mobile-menu-close, [id*="mobile-menu"] .sicon-cancel, .mm-btn_close, .mm-btn--close, .mm-ocd__close, a[href="#mm-0"].close-mobile-menu'
      );
      for (var i = 0; i < direct.length; i++) {
        hideDrawerCloseNode(direct[i]);
      }

      var drawers = document.querySelectorAll('#mobile-menu, .mm-menu, salla-menu-drawer, salla-mobile-menu');
      for (var d = 0; d < drawers.length; d++) {
        var drawer = drawers[d];
        if (drawer.shadowRoot) {
          var sBtns = drawer.shadowRoot.querySelectorAll(
            '.close-mobile-menu, .mobile-menu-close, [class*="close-mobile-menu"], .sicon-cancel, .mm-btn_close'
          );
          for (var s = 0; s < sBtns.length; s++) hideDrawerCloseNode(sBtns[s]);
        }

        // Check sibling close buttons positioned on the edge of the drawer.
        var parent = drawer.parentElement;
        if (parent) {
          var siblings = parent.children;
          for (var k = 0; k < siblings.length; k++) {
            var sib = siblings[k];
            if (sib === drawer || (sib.closest && sib.closest(MODAL_GUARD_SELECTOR))) continue;
            var tag = (sib.tagName || '').toLowerCase();
            if (tag !== 'a' && tag !== 'button') continue;
            var cls = typeof sib.className === 'string' ? sib.className.toLowerCase() : '';
            var href = (sib.getAttribute('href') || '').toLowerCase();
            var hasCancelIcon = !!(sib.querySelector && sib.querySelector('.sicon-cancel, .sicon-close'));
            if (cls.indexOf('close') !== -1 || href === '#mm-0' || hasCancelIcon) {
              hideDrawerCloseNode(sib);
            }
          }
        }
      }
    }

    /* 3. Hide floating WhatsApp / "تواصل معنا" / chat widgets (keep inline links) */
    function isFloatingContactWidget(el) {
      if (!el || el.nodeType !== 1) return false;
      var tag = (el.tagName || '').toLowerCase();
      var id = (el.id || '').toLowerCase();
      var cls = typeof el.className === 'string' ? el.className.toLowerCase() : '';
      if (tag === 'main' || tag === 'header' || tag === 'body' || tag === 'html' || id === 'app') return false;
      if (id === 'moatmt-whatsapp-widget-host' ||
          id.indexOf('moatmt') !== -1 || cls.indexOf('moatmt') !== -1 ||
          tag.indexOf('moatmt') !== -1 || tag.indexOf('widget-host') !== -1 ||
          id.indexOf('widget-host') !== -1 || cls.indexOf('widget-host') !== -1 ||
          (el.classList && (
            el.classList.contains('wa-widget') ||
            el.classList.contains('wa-widget-outer') ||
            el.classList.contains('whatsapp-widget') ||
            el.classList.contains('floating-whatsapp') ||
            el.classList.contains('wa-floating')
          ))) {
        return true;
      }
      return !!(el.shadowRoot && el.shadowRoot.querySelector('#moatmt_chat_widget, #moatmt-widget-send-button, #moatmt-widget-send-button-no-text, .moatmt-chat-box'));
    }

    function markHiddenFloat(el) {
      if (!el || !el.classList) return;
      el.classList.add('velina-hidden-float');
      el.style.setProperty('display', 'none', 'important');
      el.style.setProperty('visibility', 'hidden', 'important');
      el.style.setProperty('opacity', '0', 'important');
      el.style.setProperty('pointer-events', 'none', 'important');
      if (el.shadowRoot) {
        var inner = el.shadowRoot.querySelectorAll('#moatmt_chat_widget, #moatmt-widget-send-button, #moatmt-widget-send-button-no-text, .moatmt-chat-box');
        for (var i = 0; i < inner.length; i++) {
          inner[i].style.setProperty('display', 'none', 'important');
        }
      }
    }

    function hideFloatingClutter() {
      if (!document.body) return;
      var kids = document.body.children;
      for (var k = 0; k < kids.length; k++) {
        if (isFloatingContactWidget(kids[k])) markHiddenFloat(kids[k]);
      }

      var knownFloats = document.querySelectorAll(
        '#moatmt-whatsapp-widget-host, .wa-widget, .wa-widget-outer, salla-chat-widget, salla-floating-button'
      );
      for (var f = 0; f < knownFloats.length; f++) {
        if (!knownFloats[f].closest('salla-modal, salla-login-modal, .modal, .s-modal, [role="dialog"], [aria-modal="true"]')) {
          markHiddenFloat(knownFloats[f]);
        }
      }

      var links = document.querySelectorAll(
        'a[href*="wa.me"], a[href*="whatsapp"], a[aria-label*="تواصل"], button[aria-label*="تواصل"], a[aria-label*="whatsapp" i], button[aria-label*="whatsapp" i]'
      );
      for (var i = 0; i < links.length; i++) {
        var el = links[i];
        if (el.closest('header, nav, main form, .product-form, salla-add-product-button, .sticky-product-bar, .cart-submit-wrap')) continue;
        var cur = el;
        while (cur && cur !== document.body && cur !== document.documentElement) {
          var tag = (cur.tagName || '').toLowerCase();
          if (tag === 'main' || tag === 'header' || cur.id === 'app') break;
          var st = window.getComputedStyle(cur);
          if (st.position === 'fixed') {
            var r = cur.getBoundingClientRect();
            if (r.width > 0 && r.width <= 320 && r.height > 0 && r.height <= 160 &&
                !cur.querySelector('main, header, #app, form, salla-add-product-button')) {
              markHiddenFloat(cur);
              break;
            }
          }
          cur = cur.parentElement;
        }
      }
    }

    function hideCornerScrollTopButton() {
      var vh = window.innerHeight || 0;
      var vw = window.innerWidth || 0;
      if (vh <= 0 || vw <= 0) return;

      var candidates = document.querySelectorAll(
        'button, a[href="#"], a[href="#top"], a[href="javascript:void(0)"], [role="button"]'
      );
      for (var i = 0; i < candidates.length; i++) {
        var el = candidates[i];
        if (!el || !el.isConnected) continue;
        if (el.classList && (el.classList.contains('velina-hidden-scroll-top') ||
            el.classList.contains('velina-hidden-float'))) {
          continue;
        }
        if (el.closest && el.closest(
          'header, nav, form, salla-add-product-button, salla-modal, salla-login-modal, [role="dialog"], [aria-modal="true"], .sticky-product-bar, .cart-submit-wrap'
        )) {
          continue;
        }

        // Corner scroll-to-top buttons are compact icon-only controls with no text.
        if ((el.textContent || '').trim().length > 0) continue;

        var hasUpIcon = false;
        var svg = el.querySelector && el.querySelector('svg');
        if (svg) {
          hasUpIcon = true;
        } else {
          var iconNode = el.querySelector && el.querySelector('i, span');
          var iconCls = iconNode && typeof iconNode.className === 'string'
            ? iconNode.className.toLowerCase()
            : '';
          var elCls = typeof el.className === 'string' ? el.className.toLowerCase() : '';
          var combinedCls = iconCls + ' ' + elCls;
          if (combinedCls.indexOf('up') !== -1 ||
              combinedCls.indexOf('top') !== -1 ||
              combinedCls.indexOf('arrow') !== -1 ||
              combinedCls.indexOf('chevron') !== -1 ||
              combinedCls.indexOf('angle') !== -1 ||
              combinedCls.indexOf('caret') !== -1) {
            hasUpIcon = true;
          }
        }
        if (!hasUpIcon) continue;

        var target = el;
        var st = window.getComputedStyle(target);
        if (st.position !== 'fixed' && target.parentElement && target.parentElement !== document.body) {
          var pSt = window.getComputedStyle(target.parentElement);
          if (pSt.position === 'fixed') {
            var pr = target.parentElement.getBoundingClientRect();
            if (pr.width > 0 && pr.width <= 60 && pr.height > 0 && pr.height <= 60) {
              target = target.parentElement;
              st = pSt;
            }
          }
        }
        if (st.position !== 'fixed') continue;

        var r = target.getBoundingClientRect();
        if (r.width <= 0 || r.width > 56 || r.height <= 0 || r.height > 56) continue;
        if (Math.abs(r.width - r.height) > 14) continue;

        var nearBottom = r.bottom >= vh - 140 && r.bottom <= vh + 4;
        var nearCorner = r.right >= vw - 56 || r.left <= 56;
        if (nearBottom && nearCorner) {
          target.classList.add('velina-hidden-scroll-top');
          target.style.setProperty('display', 'none', 'important');
          target.style.setProperty('visibility', 'hidden', 'important');
          target.style.setProperty('pointer-events', 'none', 'important');
        }
      }
    }

    /* 3b. Fix RTL flexbox centering clip & overlap on horizontal category tabs */
    var TAB_CONTAINER_SELECTOR = [
      '[role="tablist"]',
      '.tabs',
      '.s-tabs',
      '.s-tabs-header',
      '[class*="tabs-header"]',
      '[class*="tab-list"]',
      '[class*="tabs-nav"]',
      '[class*="category-tabs"]',
      '[class*="categories-tabs"]',
      'salla-tabs',
      'main ul',
      'section [class*="tabs"]'
    ].join(',');

    var TAB_EXCLUDE_SELECTOR =
      'header, nav, footer, .swiper, .swiper-wrapper, salla-slider, salla-products-slider, [class*="slider"], [class*="carousel"], [class*="banner"], [class*="gallery"], salla-modal, salla-login-modal, [role="dialog"]';

    function maybeFixTabStrip(el) {
      if (!el || el.nodeType !== 1 || !el.isConnected) return;
      if (el.getAttribute('data-velina-tabs-fixed') === '1') return;
      if (el.matches && el.matches(TAB_EXCLUDE_SELECTOR)) return;
      if (el.closest && el.closest(TAB_EXCLUDE_SELECTOR)) return;

      var kids = el.children;
      if (!kids || kids.length < 3) return;

      var tabLikeCount = 0;
      for (var k = 0; k < kids.length; k++) {
        var child = kids[k];
        if (child.nodeType !== 1) continue;
        if (child.querySelector && child.querySelector('img, picture, salla-product-card')) {
          return;
        }
        var tag = (child.tagName || '').toLowerCase();
        var isTabChild = tag === 'button' || tag === 'a' || tag === 'li' ||
          child.getAttribute('role') === 'tab' ||
          !!(child.querySelector && child.querySelector(':scope > button, :scope > a'));
        if (!isTabChild) continue;
        var cr = child.getBoundingClientRect();
        if (cr.width > 12 && cr.height > 12 && cr.height <= 80) {
          tabLikeCount++;
        }
      }
      if (tabLikeCount < 3) return;

      var st = window.getComputedStyle(el);
      var isFlex = st.display === 'flex' || st.display === 'inline-flex';
      if (!isFlex) return;
      if (st.flexDirection && st.flexDirection.indexOf('column') === 0) return;

      var overflows = el.scrollWidth > el.clientWidth + 2;
      if (!overflows) return;

      var jc = (st.justifyContent || '').toLowerCase();
      var centeredOrSpread = jc === 'center' || jc === 'space-around' || jc === 'space-evenly';
      var explicitTabs = el.matches && el.matches(
        '[role="tablist"], .tabs, .s-tabs-header, [class*="tabs-header"], [class*="tab-list"], [class*="tabs-nav"], [class*="category-tabs"]'
      );
      if (!centeredOrSpread && !explicitTabs) return;

      el.classList.add('velina-fixed-tabs');
      el.setAttribute('data-velina-tabs-fixed', '1');
      el.scrollLeft = 0;
    }

    function fixHorizontalTabs() {
      var list = document.querySelectorAll(TAB_CONTAINER_SELECTOR);
      for (var i = 0; i < list.length; i++) {
        var el = list[i];
        maybeFixTabStrip(el);
        if (el.shadowRoot) {
          var inner = el.shadowRoot.querySelectorAll('[role="tablist"], .tabs, [class*="tabs-header"], [class*="tab-list"]');
          for (var j = 0; j < inner.length; j++) {
            maybeFixTabStrip(inner[j]);
          }
        }
      }
    }

    /* 4. Instant Navigation Prefetching: Speculation Rules + iOS WebKit fallback */
    var EXCLUDED_PREFIXES = ['/cart', '/checkout', '/auth', '/login', '/logout'];

    function isPrefetchableAnchor(a) {
      if (!a || !a.href) return null;
      var rel = (a.getAttribute('rel') || '').toLowerCase();
      if (rel.split(/\s+/).indexOf('nofollow') !== -1) return null;
      if (a.hasAttribute('download')) return null;
      if ((a.getAttribute('target') || '').toLowerCase() === '_blank') return null;

      var url;
      try {
        url = new URL(a.href, window.location.href);
      } catch (e) {
        return null;
      }
      if (url.origin !== window.location.origin) return null;
      if (url.protocol !== 'http:' && url.protocol !== 'https:') return null;
      if (url.search && url.search.length > 0) return null;
      if (url.pathname === window.location.pathname) return null;

      var lowerPath = url.pathname.toLowerCase();
      if (lowerPath.indexOf('oauth') !== -1) return null;
      var stripped = lowerPath.replace(/^\/(ar|en)(?=\/|$)/, '') || '/';
      for (var i = 0; i < EXCLUDED_PREFIXES.length; i++) {
        var prefix = EXCLUDED_PREFIXES[i];
        if (stripped === prefix || stripped.indexOf(prefix + '/') === 0 ||
            lowerPath === prefix || lowerPath.indexOf(prefix + '/') === 0) {
          return null;
        }
      }
      return url.origin + url.pathname;
    }

    function initPrefetching() {
      var supportsSpeculation = typeof HTMLScriptElement !== 'undefined' &&
        typeof HTMLScriptElement.supports === 'function' &&
        HTMLScriptElement.supports('speculationrules');

      if (supportsSpeculation) {
        if (!document.getElementById('velina-speculation-rules')) {
          var s = document.createElement('script');
          s.id = 'velina-speculation-rules';
          s.type = 'speculationrules';
          s.textContent = JSON.stringify({
            prefetch: [
              {
                where: {
                  and: [
                    { href_matches: '/*' },
                    { not: { href_matches: '/cart*' } },
                    { not: { href_matches: '/*/cart*' } },
                    { not: { href_matches: '/checkout*' } },
                    { not: { href_matches: '/*/checkout*' } },
                    { not: { href_matches: '/auth*' } },
                    { not: { href_matches: '/*/auth*' } },
                    { not: { href_matches: '/login*' } },
                    { not: { href_matches: '/*/login*' } },
                    { not: { href_matches: '/logout*' } },
                    { not: { href_matches: '/*/logout*' } },
                    { not: { href_matches: '*oauth*' } },
                    { not: { href_matches: '*?*' } },
                    { not: { selector_matches: '[rel~="nofollow"], [download], [target="_blank"]' } }
                  ]
                },
                eagerness: 'moderate'
              }
            ]
          });
          (document.head || document.documentElement).appendChild(s);
        }
        return;
      }

      var prefetched = Object.create(null);
      var count = 0;
      var MAX_PREFETCH = 20;

      function onIntent(e) {
        if (count >= MAX_PREFETCH) return;
        var target = e.target;
        var a = target && target.closest ? target.closest('a[href]') : null;
        var cleanUrl = isPrefetchableAnchor(a);
        if (!cleanUrl || prefetched[cleanUrl]) return;
        prefetched[cleanUrl] = true;
        count++;
        var link = document.createElement('link');
        link.rel = 'prefetch';
        link.as = 'document';
        link.href = cleanUrl;
        (document.head || document.documentElement).appendChild(link);
      }

      document.addEventListener('touchstart', onIntent, { passive: true, capture: true });
      document.addEventListener('pointerdown', onIntent, { passive: true, capture: true });
    }

    /* 5. Accurate drawer, modal, dropdown & blur/backdrop detection */
    function isDrawerOpen() {
      var d = document.documentElement;
      var b = document.body;
      if (d && (d.classList.contains('mm-wrapper_opened') ||
          d.classList.contains('mm-wrapper--opened') ||
          d.classList.contains('mm-ocd--open'))) {
        return true;
      }
      if (b && (b.classList.contains('mm-ocd--open') ||
          b.classList.contains('s-drawer-open'))) {
        return true;
      }
      return !!document.querySelector(
        '.mm-menu_opened, .mm-menu--opened, .mm-ocd--open, salla-mobile-menu[open], salla-menu-drawer[open], #mobile-menu.mm-menu_opened, .s-drawer--open'
      );
    }

    function hasFixedOverlayPosition(node) {
      var cur = node;
      var hops = 0;
      while (cur && cur.nodeType === 1 && hops < 5) {
        var pos = window.getComputedStyle(cur).position;
        if (pos === 'fixed') return true;
        cur = cur.parentElement || (cur.getRootNode && cur.getRootNode().host) || null;
        hops++;
      }
      return false;
    }

    function isNonModalWidget(el) {
      var cls = typeof el.className === 'string' ? el.className.toLowerCase() : '';
      if (cls.indexOf('flatpickr') !== -1) {
        return cls.indexOf('open') === -1 || !hasFixedOverlayPosition(el);
      }
      if (cls.indexOf('iti__') !== -1 || cls.indexOf('intl-tel') !== -1) {
        return !hasFixedOverlayPosition(el);
      }
      return false;
    }

    function isModalOrDropdownVisible(el) {
      if (!el || !el.isConnected) return false;
      if (el.getAttribute('aria-hidden') === 'true' ||
          el.getAttribute('open') === 'false' ||
          el.getAttribute('is-open') === 'false' ||
          el.classList.contains('s-hidden') ||
          isNonModalWidget(el)) {
        return false;
      }
      var tag = (el.tagName || '').toUpperCase();
      if (tag === 'SALLA-USER-MENU') {
        // Ignore salla-user-menu completely unless a floating dropdown child is open with height >= 80.
        var menuSel = '.s-dropdown-content, .s-user-menu-dropdown, [role="menu"]';
        var menus = el.querySelectorAll(menuSel);
        if ((!menus || !menus.length) && el.shadowRoot) {
          menus = el.shadowRoot.querySelectorAll(menuSel);
        }
        for (var m = 0; m < menus.length; m++) {
          var menu = menus[m];
          if (menu.closest && menu.closest('main')) continue;
          var toggler = menu.closest && menu.closest('.s-user-menu-toggler');
          if (toggler && !toggler.classList.contains('opened')) continue;
          var mPos = window.getComputedStyle(menu).position;
          if (mPos !== 'fixed' && mPos !== 'absolute') continue;
          var mr = menu.getBoundingClientRect();
          if (mr.height >= 80 && isRenderedBox(menu, 40, 80)) return true;
        }
        return false;
      }
      if (tag === 'SALLA-SEARCH') {
        var resSel = '.s-search-results, [role="dialog"]';
        var resList = el.querySelectorAll(resSel);
        if ((!resList || !resList.length) && el.shadowRoot) {
          resList = el.shadowRoot.querySelectorAll(resSel);
        }
        for (var s = 0; s < resList.length; s++) {
          var srPos = window.getComputedStyle(resList[s]).position;
          if ((srPos === 'fixed' || srPos === 'absolute') &&
              resList[s].getBoundingClientRect().height >= 80 &&
              isRenderedBox(resList[s], 40, 80)) {
            return true;
          }
        }
        return false;
      }

      var isSallaModalHost = tag === 'SALLA-MODAL' ||
        tag === 'SALLA-LOGIN-MODAL' ||
        tag === 'SALLA-LOCALIZATION-MODAL' ||
        el.classList.contains('s-login-modal') ||
        el.classList.contains('s-modal');

      if (isSallaModalHost) {
        var hasExplicitOpen = (el.hasAttribute('visible') && !el.classList.contains('s-hidden')) ||
          (el.hasAttribute('open') && el.getAttribute('open') !== 'false') ||
          el.isOpen === true ||
          el.getAttribute('is-open') === 'true' ||
          !!el.querySelector('salla-modal[visible]:not(.s-hidden), salla-modal[open]:not(.s-hidden)');
        if (!hasExplicitOpen) return false;

        var modalNodes = el.querySelectorAll(
          '.s-modal-overlay, .s-modal-body, .s-modal-wrapper, .s-modal-content, [role="dialog"], iframe'
        );
        if ((!modalNodes || !modalNodes.length) && el.shadowRoot) {
          modalNodes = el.shadowRoot.querySelectorAll(
            '.s-modal-overlay, .s-modal-body, .s-modal-wrapper, .s-modal-content, [role="dialog"], iframe'
          );
        }
        for (var k = 0; k < modalNodes.length; k++) {
          var mn = modalNodes[k];
          if (mn.closest && mn.closest('.s-hidden')) continue;
          if (mn.classList.contains('s-modal-entering') ||
              (hasFixedOverlayPosition(mn) && isRenderedBox(mn, 40, 40))) {
            return true;
          }
        }
        return hasFixedOverlayPosition(el) && isRenderedBox(el, 120, 80);
      }

      // Generic [role="dialog"] / [aria-modal="true"]: require active modal state AND fixed overlay.
      var hasActiveDialogState = el.getAttribute('aria-modal') === 'true' ||
        (el.hasAttribute('open') && el.getAttribute('open') !== 'false') ||
        (el.hasAttribute('visible') && !el.classList.contains('s-hidden'));
      if (!hasActiveDialogState) return false;
      return hasFixedOverlayPosition(el) && isRenderedBox(el, 120, 80);
    }

    function isBackdropOverlayVisible() {
      if (document.body && document.body.classList.contains('modal-is-open') &&
          document.querySelector('salla-modal[visible]:not(.s-hidden), .s-modal-overlay')) {
        return true;
      }
      var backdrops = document.querySelectorAll(
        '.s-modal-overlay, .s-modal-backdrop, .mm-wrapper__blocker, .mm-ocd__backdrop, [class*="modal-backdrop"], [class*="modal-overlay"]'
      );
      for (var i = 0; i < backdrops.length; i++) {
        var el = backdrops[i];
        if (el.closest('.s-hidden')) continue;
        var hostModal = el.closest && el.closest('salla-modal, .s-modal');
        if (hostModal && !hostModal.hasAttribute('visible') &&
            !hostModal.hasAttribute('open') && hostModal.isOpen !== true) {
          continue;
        }
        var st = window.getComputedStyle(el);
        if (st.display === 'none' || st.visibility === 'hidden') continue;
        if (st.position !== 'fixed') continue;
        if (st.pointerEvents === 'none' && !el.classList.contains('s-modal-entering')) continue;
        var r = el.getBoundingClientRect();
        if (r.width >= 180 && r.height >= 180 &&
            (parseFloat(st.opacity) >= 0.05 || el.classList.contains('s-modal-entering'))) {
          return true;
        }
      }
      return false;
    }

    function isAnyModalOpen() {
      var overlays = document.querySelectorAll(
        'salla-login-modal, salla-modal, salla-search, salla-localization-modal, salla-user-menu, .s-login-modal, .s-modal, [role="dialog"], [aria-modal="true"]'
      );
      for (var i = 0; i < overlays.length; i++) {
        if (isModalOrDropdownVisible(overlays[i])) return true;
      }
      return isBackdropOverlayVisible();
    }

    /* 6. Confirmed language sync from live DOM attributes */
    var lastLangSig = null;
    function syncConfirmedLanguage() {
      var docEl = document.documentElement;
      if (!docEl || isCheckoutRoute()) return;
      var lang = (docEl.getAttribute('lang') || '').trim().toLowerCase();
      var dir = (docEl.getAttribute('dir') || '').trim().toLowerCase();
      var url = window.location.href || '';
      var sig = lang + '|' + dir + '|' + window.location.pathname;
      if (sig === lastLangSig) return;
      lastLangSig = sig;
      if (lang || dir) {
        callFlutter('onLanguageConfirmed', { lang: lang, dir: dir, url: url });
      }
    }

    var lastDrawer = null;
    var lastModal = null;
    var syncTimer = null;
    var lastHeavyScanAt = 0;

    function runSync(force) {
      if (typeof window.__velinaEnsureRoot === 'function') {
        window.__velinaEnsureRoot();
      }
      bindSallaModalEvents();
      syncStickyBottomBarState(!!force);
      hideStoreFooters();
      dockCartCheckoutBar();
      hideMobileDrawerCloseButton();
      hideFloatingClutter();

      var nowMs = Date.now();
      if (force || nowMs - lastHeavyScanAt >= 600) {
        lastHeavyScanAt = nowMs;
        hideCornerScrollTopButton();
        hideSallaBranding();
        fixHorizontalTabs();
      }
      syncConfirmedLanguage();

      var drawerOpen = isDrawerOpen();
      if (force || drawerOpen !== lastDrawer) {
        lastDrawer = drawerOpen;
        callFlutter('onDrawerStateChanged', drawerOpen);
      }

      var modalOpen = drawerOpen || isAnyModalOpen();
      if (modalOpen) {
        syncLoginSpinner();
      } else {
        hideLoginSpinner();
      }
      if (document.documentElement) {
        document.documentElement.classList.toggle('velina-overlay-open', modalOpen);
      }
      if (force || modalOpen !== lastModal) {
        lastModal = modalOpen;
        callFlutter('onModalState', modalOpen);
      }
    }

    function scheduleSync(delayMs) {
      if (syncTimer) clearTimeout(syncTimer);
      syncTimer = setTimeout(function() {
        syncTimer = null;
        if (typeof window.requestAnimationFrame === 'function') {
          window.requestAnimationFrame(function() { runSync(false); });
        } else {
          runSync(false);
        }
      }, delayMs || 120);
    }

    /* 7. Reliable JS helpers for native bottom-nav tabs & back dismissal */
    window.__velinaOpenCategories = function() {
      try {
        var trigger = document.querySelector(
          '.mburger, a[href="#mobile-menu"], [data-id="mobile-menu"], .header-btn--menu, .s-mobile-menu-trigger, button[aria-label*="القائمة"], button[aria-label*="menu" i]'
        );
        if (trigger && typeof trigger.click === 'function') {
          trigger.click();
          scheduleSync(60);
          setTimeout(function() { runSync(true); }, 50);
          return true;
        }
        var menu = document.querySelector('salla-mobile-menu, salla-menu-drawer');
        if (menu && typeof menu.open === 'function') {
          menu.open();
          scheduleSync(60);
          setTimeout(function() { runSync(true); }, 50);
          return true;
        }
        if (window.salla && salla.event && typeof salla.event.dispatch === 'function' &&
            document.querySelector('#mobile-menu, salla-mobile-menu, salla-menu-drawer, .mm-menu')) {
          salla.event.dispatch('mobile-menu::open');
          scheduleSync(60);
          setTimeout(function() { runSync(true); }, 50);
          return true;
        }
      } catch (e) {}
      return false;
    };

    window.__velinaCloseDrawer = function() {
      try {
        var blocker = document.querySelector('.mm-wrapper__blocker, .mm-ocd__backdrop');
        if (blocker && typeof blocker.click === 'function') {
          blocker.click();
          scheduleSync(60);
          return true;
        }
        var menu = document.querySelector('salla-mobile-menu, salla-menu-drawer');
        if (menu && typeof menu.close === 'function') {
          menu.close();
          scheduleSync(60);
          return true;
        }
        if (document.documentElement) {
          document.documentElement.classList.remove('mm-wrapper_opened', 'mm-wrapper--opened', 'mm-ocd--open');
        }
        if (document.body) {
          document.body.classList.remove('mm-ocd--open', 's-drawer-open');
        }
        scheduleSync(40);
        return true;
      } catch (e) {}
      return false;
    };

    function querySafe(selector) {
      try {
        return document.querySelectorAll(selector);
      } catch (e) {
        return [];
      }
    }

    function clickVisibleMatch(selectors) {
      for (var i = 0; i < selectors.length; i++) {
        var list = querySafe(selectors[i]);
        for (var j = 0; j < list.length; j++) {
          var el = list[j];
          var target = (el.closest && el.closest('button, a, [role="button"]')) || el;
          if (isClickableVisible(target) && typeof target.click === 'function') {
            target.click();
            return true;
          }
        }
      }
      return false;
    }

    window.__velinaOpenAccount = function() {
      try {
        var isLoggedIn = false;
        if (window.salla && salla.config && typeof salla.config.get === 'function') {
          var rawUid = salla.config.get('user.id');
          var uidStr = rawUid == null ? '' : String(rawUid).trim().toLowerCase();
          var hasValidUid = uidStr !== '' && uidStr !== '0' && uidStr !== 'null' && uidStr !== 'undefined';
          var utype = (salla.config.get('user.type') || '').toString().trim().toLowerCase();
          if (hasValidUid && utype === 'user') {
            isLoggedIn = true;
          }
        }

        if (isLoggedIn) {
          return 'logged_in';
        }

        // Guest / unknown: trigger Salla login modal directly and ALWAYS return true
        // so Flutter never navigates a guest to /ar/profile (guest lock screen).
        if (window.salla && salla.event && typeof salla.event.dispatch === 'function') {
          notifyLoginOpening();
          salla.event.dispatch('login::open');
          return true;
        }
        if (window.salla && salla.auth && typeof salla.auth.open === 'function') {
          notifyLoginOpening();
          salla.auth.open();
          return true;
        }
        var modal = document.querySelector('salla-login-modal');
        if (modal && typeof modal.open === 'function') {
          notifyLoginOpening();
          modal.open();
          return true;
        }
        if (clickVisibleMatch([
          'header salla-user-menu button',
          'header [onclick*="login"]',
          'header button:has(.sicon-user)',
          'header button:has(.sicon-user-circle)',
          'header .sicon-user',
          'header .sicon-user-circle',
          'header a[href*="login"]',
          'header a[href*="accounts.salla.com"]',
          'button[aria-label*="تسجيل"]',
          'button[aria-label*="حساب"]',
          'button[aria-label*="login" i]'
        ])) {
          notifyLoginOpening();
          return true;
        }
        return true;
      } catch (e) {}
      return true;
    };

    window._velinaForceSync = function() { runSync(true); };

    /* 8. Lightweight debounced MutationObserver (120ms, ignores lazy sliders) */
    new MutationObserver(function(muts) {
      for (var i = 0; i < muts.length; i++) {
        var mut = muts[i];
        var target = mut.target;
        var el = target && target.nodeType === 1 ? target : (target ? target.parentElement : null);
        if (!el) continue;
        if (mut.type === 'attributes' && mut.attributeName === 'style') {
          var isWatchedStyleNode = el === document.documentElement ||
            (el.classList && (
              el.classList.contains('s-cart-summary-card') ||
              el.classList.contains('aali-cart-summary-card') ||
              el.classList.contains('velina-cart-checkout-bar') ||
              el.classList.contains('store-footer') ||
              el.classList.contains('mobile-nav-outer') ||
              el.classList.contains('velina-hidden-footer')
            ));
          if (!isWatchedStyleNode) continue;
        }
        var tag = (el.tagName || '').toLowerCase();
        if (tag === 'img' || tag === 'picture' || tag === 'source' || tag === 'svg' || tag === 'path') {
          continue;
        }
        if (el.closest && el.closest('.swiper, salla-slider, salla-products-slider, [class*="slider"], [class*="carousel"]')) {
          continue;
        }
        scheduleSync(120);
        break;
      }
    }).observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['class', 'style', 'open', 'is-open', 'visible', 'aria-hidden', 'aria-expanded', 'lang', 'dir'],
      childList: true,
      subtree: true
    });

    /* Re-apply cleanly on SPA client-side route transitions without unload listeners */
    if (!window.__velinaSpaHooksBound) {
      window.__velinaSpaHooksBound = true;
      var onRouteChange = function() {
        scheduleSync(30);
        setTimeout(function() { runSync(true); }, 220);
      };
      try {
        var origPush = history.pushState;
        if (typeof origPush === 'function') {
          history.pushState = function() {
            var res = origPush.apply(this, arguments);
            onRouteChange();
            return res;
          };
        }
        var origReplace = history.replaceState;
        if (typeof origReplace === 'function') {
          history.replaceState = function() {
            var res = origReplace.apply(this, arguments);
            onRouteChange();
            return res;
          };
        }
      } catch (e) {}
      window.addEventListener('popstate', onRouteChange, { passive: true });
    }

    // Re-sync cleanly on bfcache pageshow without registering any unload listener.
    window.addEventListener('pageshow', function() {
      scheduleSync(120);
    }, { passive: true });

    initPrefetching();
    runSync(true);
    setTimeout(function() { runSync(false); }, 600);
    setTimeout(function() {
      hideStoreFooters();
      dockCartCheckoutBar();
      hideFloatingClutter();
      hideCornerScrollTopButton();
      hideSallaBranding();
      fixHorizontalTabs();
    }, 1800);
  } catch (e) {}
})();
''';
}
