/// Clean, zero-thrashing injected CSS rules for the Velina Salla storefront.
///
/// Injected at `AT_DOCUMENT_START` on `velinaboutiquesa.com` main frame only.
class DomCleanerCss {
  const DomCleanerCss._();

  /// Zero-flash static hiding CSS injected directly onto `document.documentElement`
  /// as `<style id="velina-early-hide">` at `AT_DOCUMENT_START` (before `<head>`
  /// or `<body>` finishes parsing).
  ///
  /// Intentionally unscoped by `html.velina-app` so React/TanStack hydration
  /// resetting `<html class>` can never cause a 1-frame flash of the floating
  /// WhatsApp widget, store footer, or mobile bottom bar.
  /// SAFEGUARD: Never uses a blanket footer selector so modal/dialog footers
  /// remain intact.
  static const String earlyHideCss = r'''
/* Floating WhatsApp ("تواصل معنا" / Moatmt / Aali) & chat widgets */
#moatmt-whatsapp-widget-host,
#moatmt_chat_widget,
#moatmt-widget-send-button,
#moatmt-widget-send-button-no-text,
.moatmt-chat-box,
moatmt-widget-host,
[id*="moatmt"],
[class*="moatmt"],
.wa-widget,
.wa-widget-outer,
a.wa-widget,
.wa-floating,
#wa-widget-send-button,
.whatsapp-widget,
.floating-whatsapp,
salla-chat-widget,
.salla-chat-widget,
salla-floating-button,
[id^="gb-widget"],
#tidio-chat,
#tidio-chat-iframe,
#crisp-chatbox,
.crisp-client,
#intercom-container,
.intercom-lightweight-app,
[id*="tawk"],
[class*="tawk-"],
.velina-hidden-float,
/* Website store footer (targeted — never hides modal/dialog footers) */
footer.store-footer,
#app > footer.store-footer,
.store-footer:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
.store-footer__inner:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
[class*="store-footer"]:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
#footer,
salla-footer,
.s-footer:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
.s-footer-wrapper:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
.velina-hidden-footer,
/* Salla built-in mobile bottom bar */
footer.mobile-nav-outer,
#app > footer.mobile-nav-outer,
.mobile-nav-outer,
.mobile-nav-inner,
#mobile-nav,
.mobile-nav,
.s-bottom-nav,
salla-bottom-nav {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  width: 0 !important;
  height: 0 !important;
  min-height: 0 !important;
  max-height: 0 !important;
  margin: 0 !important;
  padding: 0 !important;
  overflow: hidden !important;
}
''';

  static const String css = r'''
/* Core layout & native scroll hygiene */
html.velina-app,
html.velina-app body {
  overflow-x: hidden !important;
}

/* Safe bottom padding ONLY when native CustomBottomNav is visible */
html.velina-app:not(.velina-checkout):not(.velina-hide-nav) body {
  height: auto !important;
  min-height: 100% !important;
  padding-bottom: calc(var(--velina-nav-clearance, 92px) + 16px) !important;
}

html.velina-app.velina-hide-nav body,
html.velina-app.velina-checkout body {
  padding-bottom: 0 !important;
}

/* Cart page: lift Salla Aali sticky checkout card cleanly ABOVE floating CustomBottomNav
   (ONLY when native Flutter bottom nav is visible; never affects /checkout or hidden-nav pages) */
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) {
  --mobile-nav-height: calc(var(--velina-nav-clearance, 92px) + 8px) !important;
  --mobile-nav-inner-height: calc(var(--velina-nav-clearance, 92px) + 8px) !important;
}

html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) body {
  height: auto !important;
  min-height: 100% !important;
  padding-bottom: calc(var(--velina-nav-clearance, 92px) + 200px) !important;
}

html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #main-content,
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .cart-page-layout {
  padding-bottom: 24px !important;
}

html#root.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .s-cart-summary-card.s-cart-summary-card--mobile,
html.velina-app.velina-in-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .s-cart-summary-card.s-cart-summary-card--mobile,
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .s-cart-summary-card.s-cart-summary-card--mobile,
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .s-cart-summary-card.s-cart-summary-card--mobile,
html#root.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app salla-cart-summary-card.velina-cart-checkout-bar,
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .velina-cart-checkout-bar,
html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .velina-cart-checkout-bar {
  bottom: calc(var(--velina-nav-clearance, 92px) + 8px) !important;
  padding-bottom: 0 !important;
  margin-bottom: 0 !important;
  z-index: 40 !important;
}

@media (max-width: 1023px) {
  html#root.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .aali-cart-summary-card.s-cart-summary-card,
  html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .aali-cart-summary-card.s-cart-summary-card,
  html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .aali-cart-summary-card.s-cart-summary-card {
    bottom: calc(var(--velina-nav-clearance, 92px) + 8px) !important;
    padding-bottom: 0 !important;
    margin-bottom: 0 !important;
    z-index: 40 !important;
  }

  html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) #app .aali-cart-summary-card.s-cart-summary-card--open,
  html.velina-app.velina-cart-page:not(.velina-checkout):not(.velina-hide-nav) .s-cart-summary-card.s-cart-summary-card--mobile.s-cart-summary-card--open {
    z-index: 45 !important;
  }
}

html.velina-app.velina-cart-page.velina-overlay-open #app .s-cart-summary-card.s-cart-summary-card--mobile,
html.velina-app.velina-cart-page.velina-overlay-open #app .aali-cart-summary-card.s-cart-summary-card,
html.velina-app.velina-cart-page.velina-overlay-open #app salla-cart-summary-card.velina-cart-checkout-bar,
html.velina-app.velina-cart-page.velina-overlay-open .velina-cart-checkout-bar {
  visibility: hidden !important;
  pointer-events: none !important;
}

/* Hide scrollbars for crisp native app feel */
html.velina-app,
html.velina-app body,
html.velina-app * {
  scrollbar-width: none !important;
  -ms-overflow-style: none !important;
}

html.velina-app::-webkit-scrollbar,
html.velina-app body::-webkit-scrollbar,
html.velina-app *::-webkit-scrollbar {
  display: none !important;
  width: 0 !important;
  height: 0 !important;
}

/* iOS & mobile touch protection (preserve text selection on inputs) */
html.velina-app,
html.velina-app body,
html.velina-app a,
html.velina-app img {
  -webkit-tap-highlight-color: transparent !important;
  -webkit-touch-callout: none !important;
  user-select: none !important;
  -webkit-user-select: none !important;
}

html.velina-app input,
html.velina-app textarea,
html.velina-app [contenteditable="true"] {
  user-select: text !important;
  -webkit-user-select: text !important;
  -webkit-touch-callout: default !important;
}

/* Hide Salla mobile drawer red X close button (keep modal close buttons intact) */
html.velina-app .close-mobile-menu,
html.velina-app #mobile-menu .close-mobile-menu,
html.velina-app .mm-menu .close-mobile-menu,
html.velina-app salla-menu-drawer .close-mobile-menu,
html.velina-app [class*="close-mobile-menu"],
html.velina-app .mobile-menu-close,
html.velina-app [id*="mobile-menu"] .sicon-cancel,
html.velina-app .mm-btn_close,
html.velina-app .mm-btn--close,
html.velina-app .mm-ocd__close,
html.velina-app a[href="#mm-0"].close-mobile-menu,
html.velina-app a[href="#mobile-menu"].close-mobile-menu,
html.velina-app .mm-wrapper__blocker .close-mobile-menu,
html.velina-app .mm-ocd__backdrop .close-mobile-menu,
html.velina-app .velina-hidden-drawer-close {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  width: 0 !important;
  height: 0 !important;
}

/* Hide web bottom nav, closed user-menu dropdown flash, announcement/marquee bars & site footers at document start.
   Targeted strictly to site/store footers & mobile bottom nav — NEVER uses blanket footer selector so modal/dialog footers stay intact. */
html.velina-app #mobile-nav,
html.velina-app .mobile-nav,
html.velina-app .mobile-nav-inner,
html.velina-app .mobile-nav-outer,
html.velina-app footer.mobile-nav-outer,
html.velina-app #app > footer.mobile-nav-outer,
html.velina-app .s-bottom-nav,
html.velina-app salla-bottom-nav,
html.velina-app salla-floating-button,
html.velina-app .s-user-menu-toggler:not(.opened) .s-user-menu-dropdown,
html.velina-app .s-user-menu-dropdown-header-close,
html.velina-app salla-advertisement,
html.velina-app .s-advertisement,
html.velina-app .announcement-bar,
html.velina-app .top-announcement,
html.velina-app .marquee-mode,
html.velina-app .s-marquee,
html.velina-app [class*="announcement-bar"],
html.velina-app footer.store-footer,
html.velina-app #app > footer.store-footer,
html.velina-app .store-footer:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .store-footer__inner:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app [class*="store-footer"]:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app #footer,
html.velina-app salla-footer,
html.velina-app .s-footer:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .s-footer-wrapper:not(salla-modal *):not(.modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .velina-hidden-footer {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  height: 0 !important;
  min-height: 0 !important;
  max-height: 0 !important;
  margin: 0 !important;
  padding: 0 !important;
  overflow: hidden !important;
}

/* Hide full-page preloaders ONLY outside Salla modals/dialogs so login spinners stay visible */
html.velina-app .preloader:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app #preloader:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .s-loader-overlay:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .page-loader:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app #page-loader:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .site-preloader:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *),
html.velina-app .loading-overlay:not(salla-login-modal *):not(salla-modal *):not(.s-modal *):not([role="dialog"] *) {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  height: 0 !important;
  max-height: 0 !important;
  overflow: hidden !important;
}

/* Hide website scroll-to-top arrows */
html.velina-app button.scroll-top,
html.velina-app #scroll-top,
html.velina-app .scroll-top,
html.velina-app .scroll-to-top,
html.velina-app #scroll-to-top,
html.velina-app .btn-scroll-top,
html.velina-app [id*="scroll-top"],
html.velina-app [class*="scroll-top"],
html.velina-app [id*="scroll-to-top"],
html.velina-app [class*="scroll-to-top"],
html.velina-app #back-to-top,
html.velina-app .back-to-top,
html.velina-app [id*="back-to-top"],
html.velina-app [class*="back-to-top"],
html.velina-app [data-back-to-top],
html.velina-app .progress-wrap,
html.velina-app [class*="progress-wrap"],
html.velina-app button[aria-label*="top" i],
html.velina-app a[aria-label*="top" i],
html.velina-app button[aria-label*="scroll to top" i],
html.velina-app button[aria-label*="back to top" i],
html.velina-app button[aria-label*="أعلى"],
html.velina-app a[aria-label*="أعلى"],
html.velina-app .velina-hidden-scroll-top {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  width: 0 !important;
  height: 0 !important;
}

/* Fix RTL flexbox centering clip & overlap on horizontal category tab strips */
html.velina-app .velina-fixed-tabs {
  display: flex !important;
  flex-wrap: nowrap !important;
  justify-content: flex-start !important;
  align-items: center !important;
  overflow-x: auto !important;
  overflow-y: hidden !important;
  -webkit-overflow-scrolling: touch !important;
  padding-inline: 16px !important;
  gap: 8px !important;
  scroll-padding-inline: 16px !important;
  box-sizing: border-box !important;
}

html.velina-app .velina-fixed-tabs > * {
  flex: 0 0 auto !important;
  flex-shrink: 0 !important;
  white-space: nowrap !important;
  position: relative !important;
  transform: none !important;
}

/* Hide floating WhatsApp / chat / customer-service widget containers */
html.velina-app salla-chat-widget,
html.velina-app .salla-chat-widget,
html.velina-app .wa-widget,
html.velina-app .wa-widget-outer,
html.velina-app a.wa-widget,
html.velina-app #wa-widget-send-button,
html.velina-app .whatsapp-widget,
html.velina-app .floating-whatsapp,
html.velina-app .wa-floating,
html.velina-app #moatmt-whatsapp-widget-host,
html.velina-app [id*="moatmt"],
html.velina-app [class*="moatmt"],
html.velina-app [id*="widget-host"],
html.velina-app [class*="widget-host"],
html.velina-app moatmt-widget-host,
html.velina-app #moatmt_chat_widget,
html.velina-app #moatmt-widget-send-button,
html.velina-app #moatmt-widget-send-button-no-text,
html.velina-app .moatmt-chat-box,
html.velina-app [id^="gb-widget"],
html.velina-app [id*="tawk"],
html.velina-app [class*="tawk-"],
html.velina-app #crisp-chatbox,
html.velina-app .crisp-client,
html.velina-app #intercom-container,
html.velina-app .intercom-lightweight-app,
html.velina-app #tidio-chat,
html.velina-app #tidio-chat-iframe,
html.velina-app .velina-hidden-float {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  width: 0 !important;
  height: 0 !important;
}

/* Hide non-functional web Apple Pay express buttons inside iOS WKWebView */
html.velina-app.velina-ios apple-pay-button,
html.velina-app.velina-ios salla-apple-pay,
html.velina-app.velina-ios [class*="apple-pay"],
html.velina-app.velina-ios [id*="apple-pay"],
html.velina-app.velina-ios button[aria-label*="Apple Pay" i],
html.velina-app.velina-ios a[aria-label*="Apple Pay" i] {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  width: 0 !important;
  height: 0 !important;
}

/* Hide Salla branding / powered-by footers & profile red notification badge flash at document start
   (preserve accounts.salla.com links & cdn.salla.sa product images) */
html.velina-app a[href*="salla.sa"],
html.velina-app a[href*="salla.com"]:not([href*="accounts.salla.com"]),
html.velina-app [class*="powered-by"],
html.velina-app [class*="salla-logo"],
html.velina-app [class*="salla-branding"],
html.velina-app .store-footer img[src*="salla" i],
html.velina-app .store-footer svg,
html.velina-app.velina-profile-page .s-user-menu-unread,
html.velina-app.velina-profile-page .s-notifications-badge,
html.velina-app.velina-profile-page [class*="unread-badge"],
html.velina-app .velina-hidden-branding {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
  height: 0 !important;
  max-height: 0 !important;
  overflow: hidden !important;
}

/* Ensure drawer backdrops remain tappable and modals sit above page layers */
html.velina-app .mm-wrapper__blocker,
html.velina-app .mm-ocd__backdrop {
  pointer-events: auto !important;
}

html.velina-app salla-login-modal,
html.velina-app salla-modal,
html.velina-app .s-login-modal,
html.velina-app .s-modal,
html.velina-app [role="dialog"] {
  z-index: 999999 !important;
}

html.velina-app .s-modal-wrapper,
html.velina-app .s-modal-body {
  z-index: 1000000 !important;
}

html.velina-app salla-login-modal iframe {
  min-height: 480px !important;
  width: 100% !important;
}

@keyframes velina-spin {
  to { transform: rotate(360deg); }
}

#velina-login-spinner {
  position: fixed !important;
  top: 50% !important;
  left: 50% !important;
  transform: translate(-50%, -50%) !important;
  z-index: 1000001 !important;
  width: 44px !important;
  height: 44px !important;
  border-radius: 50% !important;
  border: 3px solid rgba(250, 246, 240, 0.35) !important;
  border-top-color: #60563D !important;
  background: rgba(30, 25, 22, 0.45) !important;
  box-sizing: border-box !important;
  pointer-events: none !important;
  animation: velina-spin 0.75s linear infinite !important;
}
''';
}
