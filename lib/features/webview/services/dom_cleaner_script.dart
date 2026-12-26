import 'dom_cleaner_css.dart';

/// Clean, host-scoped DOM cleaner, sticky bottom-bar detector, prefetching
/// engine, and reactive overlay/language watcher for Velina WebView.
///
/// Strictly scoped to `velinaboutiquesa.com` main frame and never registers
/// an `unload` listener so browser `bfcache` stays active.
class DomCleanerScript {
  const DomCleanerScript._();

  /// Runs at `AT_DOCUMENT_START` (`forMainFrameOnly: true`) to mark root
  /// classes and inject [DomCleanerCss.css] before first paint.
  static final String startScript =
      '''
(function() {
  try {
    var host = (window.location && window.location.hostname || '').toLowerCase();
    var isStore = host === 'velinaboutiquesa.com' || host.endsWith('.velinaboutiquesa.com');
    if (!isStore) return;

    var docEl = document.documentElement;
    if (!docEl) return;

    docEl.classList.add('velina-app');

    var ua = navigator.userAgent || '';
    var isIos = /(iPhone|iPad|iPod)/i.test(ua) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    if (isIos) {
      docEl.classList.add('velina-ios');
    }

    var path = (window.location && window.location.pathname || '').toLowerCase();
    var isCheckout = host.indexOf('checkout') !== -1 ||
      host.indexOf('payment') !== -1 ||
      path.indexOf('/checkout') !== -1 ||
      path.indexOf('/payment') !== -1;
    var isProduct = /\\/p\\d+(?:\$|[/?#])/i.test(path);
    docEl.classList.toggle('velina-checkout', isCheckout);
    docEl.classList.toggle('velina-hide-nav', isCheckout || isProduct);

    if (!document.getElementById('velina-clean-style')) {
      var style = document.createElement('style');
      style.id = 'velina-clean-style';
      style.textContent = `${DomCleanerCss.css}`;
      (document.head || docEl).appendChild(style);
    }

    /* Warm DNS/TLS connections for Salla core CDNs once per document */
    if (!window.__velinaPreconnectInit) {
      window.__velinaPreconnectInit = true;
      var cdnOrigins = [
        'https://cdn.salla.sa',
        'https://cdn.assets.salla.network',
        'https://cdn.files.salla.network'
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

  /// Runs at `AT_DOCUMENT_END` (`forMainFrameOnly: true`) for sticky product &
  /// active-cart bottom-bar detection, mobile drawer close-button cleanup,
  /// Speculation Rules / iOS prefetching, floating widget cleanup, debounced
  /// overlay detection, confirmed language sync, and bottom-nav JS helpers.
  static const String endScript = r'''
(function() {
  try {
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

    var lastStickyBar = null;
    function syncStickyBottomBarState(force) {
      var checkout = isCheckoutRoute();
      var hasSticky = detectStickyBottomActionBar();
      var docEl = document.documentElement;
      if (docEl) {
        docEl.classList.toggle('velina-checkout', checkout);
        docEl.classList.toggle('velina-hide-nav', checkout || hasSticky);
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
      if (id.indexOf('moatmt') !== -1 || cls.indexOf('moatmt') !== -1 ||
          tag.indexOf('moatmt') !== -1 || tag.indexOf('widget-host') !== -1 ||
          id.indexOf('widget-host') !== -1 || cls.indexOf('widget-host') !== -1) {
        return true;
      }
      return !!(el.shadowRoot && el.shadowRoot.querySelector('#moatmt_chat_widget, #moatmt-widget-send-button, .moatmt-chat-box'));
    }

    function markHiddenFloat(el) {
      if (!el || !el.classList) return;
      el.classList.add('velina-hidden-float');
      if (el.shadowRoot) {
        var inner = el.shadowRoot.querySelectorAll('#moatmt_chat_widget, #moatmt-widget-send-button, .moatmt-chat-box');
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

    function isModalOrDropdownVisible(el) {
      if (!el || !el.isConnected) return false;
      if (el.getAttribute('aria-hidden') === 'true' ||
          el.getAttribute('open') === 'false' ||
          el.getAttribute('is-open') === 'false') {
        return false;
      }
      var subSel = '.s-modal-body, .s-modal-wrapper, .s-modal-sub-wrapper, .s-modal-content, .s-search-results, .s-dropdown-content, .s-user-menu-dropdown, [role="dialog"], [role="menu"], iframe';
      var subs = el.querySelectorAll(subSel);
      if ((!subs || !subs.length) && el.shadowRoot) {
        subs = el.shadowRoot.querySelectorAll(subSel);
      }
      if (subs && subs.length) {
        for (var i = 0; i < subs.length; i++) {
          if (isRenderedBox(subs[i], 40, 40)) return true;
        }
        return false;
      }
      return isRenderedBox(el, 40, 40);
    }

    function isBackdropOverlayVisible() {
      var backdrops = document.querySelectorAll(
        '.s-modal-backdrop, .s-overlay, .mm-wrapper__blocker, .mm-ocd__backdrop, [class*="modal-backdrop"], [class*="modal-overlay"]'
      );
      for (var i = 0; i < backdrops.length; i++) {
        var el = backdrops[i];
        var st = window.getComputedStyle(el);
        if (st.position !== 'fixed' && st.position !== 'absolute') continue;
        if (isRenderedBox(el, 180, 180)) return true;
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

    function runSync(force) {
      syncStickyBottomBarState(!!force);
      hideMobileDrawerCloseButton();
      hideFloatingClutter();
      hideCornerScrollTopButton();
      fixHorizontalTabs();
      syncConfirmedLanguage();

      var drawerOpen = isDrawerOpen();
      if (force || drawerOpen !== lastDrawer) {
        lastDrawer = drawerOpen;
        callFlutter('onDrawerStateChanged', drawerOpen);
      }

      var modalOpen = drawerOpen || isAnyModalOpen();
      if (force || modalOpen !== lastModal) {
        lastModal = modalOpen;
        callFlutter('onModalState', modalOpen);
      }
    }

    function scheduleSync(delayMs) {
      if (syncTimer) clearTimeout(syncTimer);
      syncTimer = setTimeout(function() {
        syncTimer = null;
        runSync(false);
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
          return true;
        }
        var menu = document.querySelector('salla-mobile-menu, salla-menu-drawer');
        if (menu && typeof menu.open === 'function') {
          menu.open();
          scheduleSync(60);
          return true;
        }
        if (window.salla && salla.event && typeof salla.event.dispatch === 'function' &&
            document.querySelector('#mobile-menu, salla-mobile-menu, salla-menu-drawer, .mm-menu')) {
          salla.event.dispatch('mobile-menu::open');
          scheduleSync(60);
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
          var uid = salla.config.get('user.id');
          var utype = (salla.config.get('user.type') || '').toString().toLowerCase();
          if ((uid && String(uid) !== '0') || utype === 'user') {
            isLoggedIn = true;
          }
        }

        var authLink = document.querySelector(
          'salla-user-menu a[href*="/orders"], salla-user-menu a[href*="/profile"], salla-user-menu a[href*="/wishlist"], salla-user-menu a[href*="accounts.salla.com"]'
        );
        if (!isLoggedIn && authLink) {
          isLoggedIn = true;
        }

        if (isLoggedIn) {
          if (clickVisibleMatch([
            'header salla-user-menu button',
            'salla-user-menu button',
            'salla-user-menu [role="button"]',
            'salla-user-menu .s-user-menu-trigger'
          ])) {
            scheduleSync(60);
            return true;
          }
          if (authLink && authLink.href) {
            window.location.href = authLink.href;
            return true;
          }
          var lang = ((document.documentElement && document.documentElement.lang) || '').toLowerCase().indexOf('en') === 0 ? 'en' : 'ar';
          window.location.href = '/' + lang + '/profile';
          return true;
        }

        // Guest / logged-out: first click the visible header account/login button.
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
          scheduleSync(60);
          return true;
        }

        // Fallback: invoke Salla's native JS login API directly.
        if (window.salla && salla.event && typeof salla.event.dispatch === 'function') {
          salla.event.dispatch('login::open');
          scheduleSync(60);
          return true;
        }
        if (window.salla && salla.auth && typeof salla.auth.open === 'function') {
          salla.auth.open();
          scheduleSync(60);
          return true;
        }
        var modal = document.querySelector('salla-login-modal');
        if (modal && typeof modal.open === 'function') {
          modal.open();
          scheduleSync(60);
          return true;
        }
      } catch (e) {}
      return false;
    };

    window._velinaForceSync = function() { runSync(true); };

    /* 8. Lightweight debounced MutationObserver (120ms, ignores lazy sliders) */
    new MutationObserver(function(muts) {
      for (var i = 0; i < muts.length; i++) {
        var target = muts[i].target;
        var el = target && target.nodeType === 1 ? target : (target ? target.parentElement : null);
        if (!el) continue;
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
      attributeFilter: ['class', 'open', 'is-open', 'aria-hidden', 'aria-expanded', 'lang', 'dir'],
      childList: true,
      subtree: true
    });

    // Re-sync cleanly on bfcache pageshow without registering any unload listener.
    window.addEventListener('pageshow', function() {
      scheduleSync(120);
    }, { passive: true });

    initPrefetching();
    runSync(true);
    setTimeout(function() { runSync(false); }, 600);
    setTimeout(function() {
      hideFloatingClutter();
      hideCornerScrollTopButton();
      fixHorizontalTabs();
    }, 1800);
  } catch (e) {}
})();
''';
}
