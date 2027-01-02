import 'dart:collection';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'dom_cleaner_script.dart';

/// UserScript bundle and storefront action triggers for Velina WebView.
class WebviewScripts {
  const WebviewScripts._();

  /// Main-frame-only document-start and document-end user scripts.
  static final UnmodifiableListView<UserScript> initialUserScripts =
      buildInitialUserScripts();

  /// Builds main-frame-only document-start and document-end user scripts with
  /// the exact device-computed floating bottom-nav clearance in logical pixels.
  static UnmodifiableListView<UserScript> buildInitialUserScripts({
    double navClearancePx = DomCleanerScript.defaultNavClearancePx,
    bool hasNativeBottomNav = true,
  }) {
    return UnmodifiableListView<UserScript>([
      UserScript(
        source: DomCleanerScript.buildStartScript(
          navClearancePx: navClearancePx,
          hasNativeBottomNav: hasNativeBottomNav,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: true,
      ),
      UserScript(
        source: DomCleanerScript.endScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
        forMainFrameOnly: true,
      ),
    ]);
  }

  /// Updates `--velina-nav-clearance` inside a live Velina storefront main
  /// frame and re-syncs the lifted cart checkout card immediately.
  static String setNavClearanceJs(double navClearancePx) {
    final px = navClearancePx.clamp(0.0, 260.0).toStringAsFixed(1);
    return '(function(){try{if(window.self!==window.top)return;var h=(window.location&&window.location.hostname||"").toLowerCase();if(h!=="velinaboutiquesa.com"&&!h.endsWith(".velinaboutiquesa.com"))return;if(typeof window.__velinaSetNavClearance==="function"){window.__velinaSetNavClearance($px);}else if(document.documentElement){window.__velinaNavClearancePx=$px;document.documentElement.style.setProperty("--velina-nav-clearance","${px}px");}}catch(e){}})();';
  }

  /// Self-contained trigger for Salla's native categories drawer.
  /// Works even before `DomCleanerScript.endScript` finishes running, and
  /// queues a one-shot `DOMContentLoaded` trigger if the document is still
  /// loading so Flutter never falls back to a dead `/categories` URL.
  static const String openCategoriesJs = r'''
(function() {
  try {
    function openNow() {
      if (typeof window.__velinaOpenCategories === 'function' && window.__velinaOpenCategories()) {
        return true;
      }
      var trigger = document.querySelector(
        '.mburger, a[href="#mobile-menu"], [data-id="mobile-menu"], .header-btn--menu, .s-mobile-menu-trigger'
      );
      if (trigger && typeof trigger.click === 'function') {
        trigger.click();
        setTimeout(function() {
          if (typeof window._velinaForceSync === 'function') window._velinaForceSync();
        }, 50);
        return true;
      }
      var menu = document.querySelector('salla-mobile-menu, salla-menu-drawer');
      if (menu && typeof menu.open === 'function') {
        menu.open();
        setTimeout(function() {
          if (typeof window._velinaForceSync === 'function') window._velinaForceSync();
        }, 50);
        return true;
      }
      if (window.salla && salla.event && typeof salla.event.dispatch === 'function' &&
          document.querySelector('#mobile-menu, salla-mobile-menu, salla-menu-drawer, .mm-menu')) {
        salla.event.dispatch('mobile-menu::open');
        setTimeout(function() {
          if (typeof window._velinaForceSync === 'function') window._velinaForceSync();
        }, 50);
        return true;
      }
      return false;
    }

    if (openNow()) return true;

    if (document.readyState === 'loading') {
      if (!window.__velinaPendingCategories) {
        window.__velinaPendingCategories = true;
        document.addEventListener('DOMContentLoaded', function() {
          window.__velinaPendingCategories = false;
          openNow();
        }, { once: true });
      }
      return true;
    }
  } catch (e) {}
  return false;
})();
''';

  /// Dismisses Salla's mobile drawer via `window.__velinaCloseDrawer()`.
  static const String closeDrawerJs =
      '(function(){ try { return typeof window.__velinaCloseDrawer === "function" ? window.__velinaCloseDrawer() : false; } catch(e){ return false; } })();';

  /// Checks the live DOM for an open Salla mobile drawer; if open, closes it
  /// immediately and returns `true` (otherwise returns `false`).
  static const String closeDrawerIfOpenJs = r'''
(function() {
  try {
    var d = document.documentElement;
    var b = document.body;
    var isOpen = !!(
      (d && (d.classList.contains('mm-wrapper_opened') ||
             d.classList.contains('mm-wrapper--opened') ||
             d.classList.contains('mm-ocd--open'))) ||
      (b && (b.classList.contains('mm-ocd--open') ||
             b.classList.contains('s-drawer-open'))) ||
      document.querySelector(
        '.mm-menu_opened, .mm-menu--opened, .mm-ocd--open, salla-mobile-menu[open], salla-menu-drawer[open], #mobile-menu.mm-menu_opened, .s-drawer--open'
      )
    );

    if (!isOpen) {
      var blockers = document.querySelectorAll('.mm-wrapper__blocker, .mm-ocd__backdrop');
      for (var i = 0; i < blockers.length; i++) {
        var el = blockers[i];
        var st = window.getComputedStyle(el);
        if (st.display === 'none' || st.visibility === 'hidden' || parseFloat(st.opacity) < 0.05) {
          continue;
        }
        var r = el.getBoundingClientRect();
        if (r.width > 40 && r.height > 40) {
          isOpen = true;
          break;
        }
      }
    }

    if (!isOpen) return false;

    if (typeof window.__velinaCloseDrawer === 'function') {
      window.__velinaCloseDrawer();
    } else {
      var blocker = document.querySelector('.mm-wrapper__blocker, .mm-ocd__backdrop');
      if (blocker && typeof blocker.click === 'function') blocker.click();
      var menu = document.querySelector('salla-mobile-menu, salla-menu-drawer');
      if (menu && typeof menu.close === 'function') menu.close();
      if (d) d.classList.remove('mm-wrapper_opened', 'mm-wrapper--opened', 'mm-ocd--open');
      if (b) b.classList.remove('mm-ocd--open', 's-drawer-open');
    }

    if (typeof window._velinaForceSync === 'function') {
      setTimeout(window._velinaForceSync, 50);
    }
    return true;
  } catch (e) {}
  return false;
})();
''';

  /// Opens Salla's native account menu or login modal via
  /// `window.__velinaOpenAccount()`. Returns `true` when handled in-page.
  static const String openAccountJs =
      '(function(){ try { return typeof window.__velinaOpenAccount === "function" ? window.__velinaOpenAccount() : false; } catch(e){ return false; } })();';
}
