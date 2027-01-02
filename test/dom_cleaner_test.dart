import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/core/responsive/responsive.dart';
import 'package:velina/features/webview/services/dom_cleaner_css.dart';
import 'package:velina/features/webview/services/dom_cleaner_script.dart';
import 'package:velina/features/webview/services/webview_scripts.dart';

void main() {
  group('DomCleanerCss', () {
    const css = DomCleanerCss.css;

    test('contains no hero typography distortion or lifted-bar padding hacks', () {
      expect(css, isNot(contains('fixHeroTypography')));
      expect(css, isNot(contains('s-block--hero-slider h1')));
      expect(css, isNot(contains('clamp(1.15rem')));
      expect(css, isNot(contains('velina-lifted-bar')));
      expect(css, isNot(contains('velina-has-lifted-bar')));
    });

    test('applies safe body bottom padding only when native bottom nav is visible and lifts Aali cart checkout card cleanly', () {
      expect(
        css,
        contains('html.velina-app:not(.velina-checkout):not(.velina-hide-nav) body'),
      );
      expect(
        css,
        contains('padding-bottom: calc(var(--velina-nav-clearance, 92px) + 16px) !important;'),
      );
      expect(css, contains('height: auto !important;'));
      expect(css, contains('min-height: 100% !important;'));
      expect(css, contains('html.velina-app.velina-hide-nav body'));
      expect(css, contains('padding-bottom: 0 !important;'));

      // Cart page Aali sticky checkout card lifting rules (only when native navbar is visible)
      expect(
        css,
        contains('html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) body'),
      );
      expect(
        css,
        contains('padding-bottom: calc(var(--velina-nav-clearance, 92px) + 200px) !important;'),
      );
      expect(
        css,
        contains(
          'html#root.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .s-cart-summary-card.s-cart-summary-card--mobile',
        ),
      );
      expect(
        css,
        contains(
          'html.velina-app.velina-in-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .s-cart-summary-card.s-cart-summary-card--mobile',
        ),
      );
      expect(
        css,
        contains(
          'html#root.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .aali-cart-summary-card.s-cart-summary-card',
        ),
      );
      expect(
        css,
        contains('bottom: calc(var(--velina-nav-clearance, 92px) + 8px) !important;'),
      );
      expect(css, contains('margin-bottom: 0 !important;'));
      expect(css, contains('z-index: 40 !important;'));
      expect(
        css,
        contains('html.velina-app.velina-cart-page.velina-overlay-open .velina-cart-checkout-bar'),
      );
      expect(
        css,
        contains(
          'html.velina-app.velina-cart-page.velina-overlay-open #app .s-cart-summary-card.s-cart-summary-card--mobile',
        ),
      );
      expect(css, contains('visibility: hidden !important;'));
      expect(css, contains('pointer-events: none !important;'));
    });

    test('hides site/store footers and mobile nav safely without unsafe blanket footer selector', () {
      expect(css, isNot(contains('html.velina-app footer,')));
      expect(css, isNot(contains('html.velina-app footer svg')));
      expect(css, isNot(contains('html.velina-app footer img')));
      expect(css, contains('html.velina-app footer.store-footer'));
      expect(css, contains('html.velina-app #app > footer.store-footer'));
      expect(
        css,
        contains(
          'html.velina-app .store-footer:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *)',
        ),
      );
      expect(css, contains('html.velina-app footer.mobile-nav-outer'));
      expect(css, contains('html.velina-app .mobile-nav-outer'));
      expect(css, contains('html.velina-app .mobile-nav-inner'));
      expect(css, contains('html.velina-app .velina-hidden-footer'));
      expect(css, isNot(contains('`')));
    });

    test('earlyHideCss hides WhatsApp widgets, store footer, and mobile nav at 0ms without blanket footer selector', () {
      const early = DomCleanerCss.earlyHideCss;
      expect(early, contains('#moatmt-whatsapp-widget-host'));
      expect(early, contains('#moatmt_chat_widget'));
      expect(early, contains('#moatmt-widget-send-button'));
      expect(early, contains('.wa-widget'));
      expect(early, contains('.wa-widget-outer'));
      expect(early, contains('footer.store-footer'));
      expect(early, contains('footer.mobile-nav-outer'));
      expect(early, contains('.mobile-nav-outer'));
      expect(early, contains('.mobile-nav-inner'));
      expect(early, contains('display: none !important;'));
      expect(early, contains('visibility: hidden !important;'));
      expect(early, contains('opacity: 0 !important;'));
      expect(early, contains('pointer-events: none !important;'));
      expect(early, isNot(contains('\nfooter,')));
      expect(early, isNot(contains('`')));
    });

    test('scopes loader hiding outside Salla modals and styles centered login spinner', () {
      expect(
        css,
        contains(
          '.s-loader-overlay:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *)',
        ),
      );
      expect(
        css,
        contains(
          '.loading-overlay:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *)',
        ),
      );
      expect(css, contains('#velina-login-spinner'));
      expect(css, contains('z-index: 1000000 !important;'));
    });

    test('hides Salla branding footers and profile badge flash at document start while preserving accounts.salla.com links', () {
      expect(css, contains('html.velina-app .mobile-nav,'));
      expect(css, contains('html.velina-app .s-user-menu-toggler:not(.opened) .s-user-menu-dropdown'));
      expect(css, contains('html.velina-app a[href*="salla.sa"]'));
      expect(css, contains('html.velina-app a[href*="salla.com"]:not([href*="accounts.salla.com"])'));
      expect(css, contains('html.velina-app [class*="powered-by"]'));
      expect(css, contains('html.velina-app [class*="salla-logo"]'));
      expect(css, contains('html.velina-app.velina-profile-page .s-user-menu-unread'));
      expect(css, contains('html.velina-app .velina-hidden-branding'));
    });

    test('hides Salla mobile drawer red X close button cleanly', () {
      expect(css, contains('html.velina-app .close-mobile-menu'));
      expect(css, contains('html.velina-app #mobile-menu .close-mobile-menu'));
      expect(css, contains('html.velina-app .mm-menu .close-mobile-menu'));
      expect(css, contains('html.velina-app salla-menu-drawer .close-mobile-menu'));
      expect(css, contains('html.velina-app [class*="close-mobile-menu"]'));
      expect(css, contains('html.velina-app .mobile-menu-close'));
      expect(css, contains('html.velina-app [id*="mobile-menu"] .sicon-cancel'));
      expect(css, contains('html.velina-app .mm-btn_close'));
      expect(css, contains('html.velina-app a[href="#mm-0"].close-mobile-menu'));
    });

    test('hides announcement bars, preloaders, footers, scroll-top arrows, scrollbars, and chat widgets', () {
      expect(css, contains('salla-advertisement'));
      expect(css, contains('.announcement-bar'));
      expect(css, contains('.marquee-mode'));
      expect(css, contains('.preloader'));
      expect(css, contains('.s-loader-overlay'));
      expect(css, contains('.page-loader'));
      expect(css, contains('salla-footer'));
      expect(css, contains('.store-footer'));
      expect(css, contains('button.scroll-top'));
      expect(css, contains('html.velina-app .scroll-to-top'));
      expect(css, contains('html.velina-app #scroll-to-top'));
      expect(css, contains('html.velina-app .back-to-top'));
      expect(css, contains('html.velina-app button[aria-label*="top" i]'));
      expect(css, contains('html.velina-app button[aria-label*="أعلى"]'));
      expect(css, contains('html.velina-app .velina-hidden-scroll-top'));
      expect(css, contains('scrollbar-width: none !important;'));
      expect(css, contains('::-webkit-scrollbar'));
      expect(css, contains('salla-chat-widget'));
      expect(css, contains('#wa-widget-send-button'));
      expect(css, contains('moatmt'));
    });

    test('fixes clipped RTL horizontal category tabs via .velina-fixed-tabs', () {
      expect(css, contains('html.velina-app .velina-fixed-tabs'));
      expect(css, contains('justify-content: flex-start !important;'));
      expect(css, contains('flex-wrap: nowrap !important;'));
      expect(css, contains('padding-inline: 16px !important;'));
      expect(css, contains('scroll-padding-inline: 16px !important;'));
      expect(css, contains('html.velina-app .velina-fixed-tabs > *'));
      expect(css, contains('flex-shrink: 0 !important;'));
      expect(css, contains('white-space: nowrap !important;'));
    });

    test('applies iOS touch protection while preserving text input selection', () {
      expect(css, contains('-webkit-tap-highlight-color: transparent !important;'));
      expect(css, contains('-webkit-touch-callout: none !important;'));
      expect(css, contains('user-select: none !important;'));
      expect(css, contains('-webkit-user-select: none !important;'));
      expect(css, contains('user-select: text !important;'));
      expect(css, contains('-webkit-touch-callout: default !important;'));
    });

    test('hides web Apple Pay express buttons on iOS WebView', () {
      expect(css, contains('html.velina-app.velina-ios apple-pay-button'));
      expect(css, contains('html.velina-app.velina-ios salla-apple-pay'));
      expect(css, contains('html.velina-app.velina-ios [class*="apple-pay"]'));
      expect(
        css,
        contains('html.velina-app.velina-ios button[aria-label*="Apple Pay" i]'),
      );
    });
  });

  group('DomCleanerScript & WebviewScripts', () {
    test('initialUserScripts runs start & end scripts main-frame-only', () {
      final scripts = WebviewScripts.initialUserScripts;
      expect(scripts.length, 2);

      expect(scripts[0].injectionTime, UserScriptInjectionTime.AT_DOCUMENT_START);
      expect(scripts[0].forMainFrameOnly, isTrue);
      expect(scripts[0].source, DomCleanerScript.startScript);

      expect(scripts[1].injectionTime, UserScriptInjectionTime.AT_DOCUMENT_END);
      expect(scripts[1].forMainFrameOnly, isTrue);
      expect(scripts[1].source, DomCleanerScript.endScript);
    });

    test('removes fixHeroTypography, /customer/profile, lifted-bar hacks, and unload listeners', () {
      final combined = '${DomCleanerScript.startScript}\n${DomCleanerScript.endScript}';
      expect(combined, isNot(contains('fixHeroTypography')));
      expect(combined, isNot(contains('/customer/profile')));
      expect(combined, isNot(contains('velina-lifted-bar')));
      expect(combined, isNot(contains('velina-has-lifted-bar')));
      expect(
        RegExp(r'''['"]before?unload['"]|\bonunload\b''').hasMatch(combined),
        isFalse,
      );
    });

    test('strictly scopes both startScript and endScript to velinaboutiquesa.com and preconnects Salla CDNs', () {
      expect(DomCleanerScript.startScript, contains("host === 'velinaboutiquesa.com'"));
      expect(DomCleanerScript.endScript, contains("host === 'velinaboutiquesa.com'"));
      expect(DomCleanerScript.startScript, contains('velina-app'));
      expect(DomCleanerScript.startScript, contains('velina-ios'));
      expect(DomCleanerScript.startScript, contains('velina-cart-page'));
      expect(DomCleanerScript.startScript, contains('velina-checkout'));
      expect(DomCleanerScript.startScript, contains('velina-hide-nav'));
      expect(DomCleanerScript.startScript, contains('__velinaPreconnectInit'));
      expect(DomCleanerScript.startScript, contains("link.rel = 'preconnect'"));
      expect(DomCleanerScript.startScript, contains("link.crossOrigin = 'anonymous'"));
      expect(DomCleanerScript.startScript, contains('https://cdn.salla.sa'));
      expect(DomCleanerScript.startScript, contains('https://cdn.assets.salla.network'));
      expect(DomCleanerScript.startScript, contains('https://cdn.files.salla.network'));
      expect(DomCleanerScript.startScript, contains('https://accounts.salla.com'));
    });

    test('endScript includes stickyBottomBar, drawer close cleanup, Speculation Rules, iOS prefetch, and Account login::open', () {
      const end = DomCleanerScript.endScript;

      // Sticky bottom-bar detection & hide-nav sync
      expect(end, contains('stickyBottomBar'));
      expect(end, contains('velina-hide-nav'));
      expect(end, contains('product-single'));
      expect(end, contains('salla-add-product-button'));

      // Mobile drawer close-button removal & drawer close helper
      expect(end, contains('hideMobileDrawerCloseButton'));
      expect(end, contains('.close-mobile-menu'));
      expect(end, contains('window.__velinaCloseDrawer'));

      // Chromium Speculation Rules + exclusions
      expect(end, contains('speculationrules'));
      expect(end, contains("eagerness: 'moderate'"));
      expect(end, contains('/cart*'));
      expect(end, contains('/checkout*'));
      expect(end, contains('/auth*'));
      expect(end, contains('/login*'));
      expect(end, contains('/logout*'));
      expect(end, contains('*oauth*'));
      expect(end, contains('*?*'));
      expect(end, contains('nofollow'));
      expect(end, contains('[download]'));
      expect(end, contains('_blank'));

      // iOS / WebKit touchstart/pointerdown prefetch fallback capped at 20
      expect(end, contains('MAX_PREFETCH = 20'));
      expect(end, contains('touchstart'));
      expect(end, contains('pointerdown'));
      expect(end, contains("link.rel = 'prefetch'"));
      expect(end, contains("link.as = 'document'"));

      // Account strict user.id + user.type === 'user' logged_in check + login::open & salla.auth.open support
      expect(end, contains('window.__velinaOpenCategories'));
      expect(end, contains('window.__velinaOpenAccount'));
      expect(end, contains("hasValidUid && utype === 'user'"));
      expect(end, contains("return 'logged_in';"));
      expect(end, contains("salla.event.dispatch('login::open')"));
      expect(end, contains('salla.auth.open'));

      // Cart & Profile guards, lifted checkout card reinforcement, targeted footer hiding, hydration guard, and SPA hooks
      expect(end, contains('isCartRoute'));
      expect(end, contains('isProfileRoute'));
      expect(end, contains('if (isCartRoute() || isProfileRoute()) return false;'));
      expect(end, contains('velina-cart-page'));
      expect(end, contains('velina-profile-page'));
      expect(end, contains('velina-overlay-open'));
      expect(end, contains('velina-cart-checkout-bar'));
      expect(end, contains('data-velina-lifted'));
      expect(end, contains('.s-cart-summary-card.s-cart-summary-card--mobile'));
      expect(end, contains('.aali-cart-summary-card.s-cart-summary-card'));
      expect(end, contains("target.style.setProperty('bottom', liftBottom, 'important')"));
      expect(end, contains('clearLiftedCartBars'));
      expect(end, contains('dockCartCheckoutBar'));
      expect(end, contains('hideStoreFooters'));
      expect(end, contains('footer.store-footer'));
      expect(end, contains('footer.mobile-nav-outer'));
      expect(end, contains('velina-hidden-footer'));
      expect(end, contains('__velinaEnsureRoot'));
      expect(end, contains('__velinaSpaHooksBound'));
      expect(end, contains('history.pushState'));
      expect(end, contains('popstate'));
      expect(end, contains("SALLA-USER-MENU"));
      expect(end, contains("SALLA-SEARCH"));
      expect(end, contains('mr.height >= 80'));
      expect(end, contains('hasFixedOverlayPosition'));
      expect(end, contains('isNonModalWidget'));
      expect(end, contains('bindSallaModalEvents'));
      expect(end, contains("salla.event.on('login::open'"));
      expect(end, contains("salla.event.on('modal::close'"));
      expect(end, contains('velina-login-spinner'));
      expect(end, contains("'visible'"));
      expect(end, contains('hideSallaBranding'));
      expect(end, contains('مدعوم من سلة'));
      expect(end, contains('powered by salla'));
      expect(end, contains('velina-hidden-branding'));

      // Overlay/drawer/user-menu detection + confirmed language bridge
      expect(end, contains('salla-user-menu'));
      expect(end, contains('isBackdropOverlayVisible'));
      expect(end, contains('onLanguageConfirmed'));
      expect(end, contains('scheduleSync(120)'));

      // Self-contained openCategoriesJs, live-DOM closeDrawerIfOpenJs, and non-cancellable sync
      expect(end, contains('setTimeout(function() { runSync(true); }, 50);'));
      expect(WebviewScripts.openCategoriesJs, contains('.mburger'));
      expect(WebviewScripts.openCategoriesJs, contains("document.readyState === 'loading'"));
      expect(WebviewScripts.openCategoriesJs, contains('DOMContentLoaded'));
      expect(WebviewScripts.openCategoriesJs, contains('mobile-menu::open'));
      expect(WebviewScripts.closeDrawerIfOpenJs, contains('mm-wrapper_opened'));
      expect(WebviewScripts.closeDrawerIfOpenJs, contains('mm-wrapper--opened'));
      expect(WebviewScripts.closeDrawerIfOpenJs, contains('mm-ocd--open'));
      expect(WebviewScripts.closeDrawerIfOpenJs, contains('salla-mobile-menu[open]'));
      expect(WebviewScripts.closeDrawerIfOpenJs, contains('.mm-wrapper__blocker'));

      // RTL horizontal category tab fix & corner scroll-to-top cleanup
      expect(end, contains('fixHorizontalTabs'));
      expect(end, contains('velina-fixed-tabs'));
      expect(end, contains('data-velina-tabs-fixed'));
      expect(end, contains('el.scrollLeft = 0'));
      expect(end, contains('hideCornerScrollTopButton'));
      expect(end, contains('velina-hidden-scroll-top'));
      expect(end, isNot(contains("querySelectorAll('*')")));
    });

    test('buildStartScript & setNavClearanceJs inject exact clearance, early-hide style, iframe guards, and safe JSON-encoded CSS', () {
      final phoneScripts = WebviewScripts.buildInitialUserScripts(
        navClearancePx: 104.0,
        hasNativeBottomNav: true,
      );
      expect(phoneScripts.length, 2);
      expect(phoneScripts[0].forMainFrameOnly, isTrue);
      expect(phoneScripts[1].forMainFrameOnly, isTrue);
      expect(phoneScripts[0].source, contains('if (window.self !== window.top) return;'));
      expect(phoneScripts[1].source, contains('if (window.self !== window.top) return;'));
      expect(phoneScripts[0].source, contains('velina-early-hide'));
      expect(phoneScripts[0].source, contains('__velinaEarlyObserver'));
      expect(phoneScripts[0].source, contains('moatmt-whatsapp-widget-host'));
      expect(phoneScripts[0].source, contains('wa-widget-outer'));
      expect(phoneScripts[0].source, isNot(contains('`')));
      expect(phoneScripts[0].source, contains('window.__velinaNavClearancePx = 104.0;'));
      expect(phoneScripts[0].source, contains('window.__velinaHasNativeNav = true;'));
      expect(phoneScripts[0].source, contains('--velina-nav-clearance'));
      expect(phoneScripts[0].source, contains('__velinaRootGuard'));
      expect(phoneScripts[0].source, contains('__velinaHeadGuard'));

      final productScripts = WebviewScripts.buildInitialUserScripts(
        navClearancePx: 0.0,
        hasNativeBottomNav: false,
      );
      expect(productScripts[0].source, contains('window.__velinaHasNativeNav = false;'));
      expect(productScripts[0].source, contains('window.__velinaNavClearancePx = 0.0;'));

      final syncJs = WebviewScripts.setNavClearanceJs(117.3);
      expect(syncJs, contains('window.self!==window.top'));
      expect(syncJs, contains('velinaboutiquesa.com'));
      expect(syncJs, contains('__velinaSetNavClearance(117.3)'));
      expect(syncJs, contains('117.3px'));
    });

    test('Responsive.bottomNavClearance computes exact logical px across phones and tablets', () {
      const iphone = Responsive(Size(390, 844));
      expect(iphone.bottomNavClearance(34.0), closeTo(58.0 + 34.0 + 6.0, 0.01));

      const androidGesture = Responsive(Size(360, 800));
      expect(androidGesture.bottomNavClearance(24.0), closeTo(58.0 + 24.0 + 6.0, 0.01));

      const androidNoInset = Responsive(Size(360, 800));
      expect(androidNoInset.bottomNavClearance(0.0), closeTo(58.0 + 12.0, 0.01));

      const ipad = Responsive(Size(768, 1024));
      expect(ipad.bottomNavClearance(20.0), closeTo(64.0 + 20.0 + 6.0, 0.01));
    });
  });
}
