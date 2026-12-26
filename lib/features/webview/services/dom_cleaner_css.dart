/// Clean, zero-thrashing injected CSS rules for the Velina Salla storefront.
///
/// Injected at `AT_DOCUMENT_START` on `velinaboutiquesa.com` main frame only.
class DomCleanerCss {
  const DomCleanerCss._();

  static const String css = r'''
/* Core layout & native scroll hygiene */
html.velina-app,
html.velina-app body {
  overflow-x: hidden !important;
}

/* Safe bottom padding ONLY when native CustomBottomNav is visible */
html.velina-app:not(.velina-checkout):not(.velina-hide-nav) body {
  padding-bottom: 105px !important;
}

html.velina-app.velina-hide-nav body,
html.velina-app.velina-checkout body {
  padding-bottom: 0 !important;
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

/* Hide web bottom nav, announcement/marquee bars, preloaders & footers */
html.velina-app #mobile-nav,
html.velina-app .mobile-nav-inner,
html.velina-app .mobile-nav-outer,
html.velina-app .s-bottom-nav,
html.velina-app salla-bottom-nav,
html.velina-app salla-advertisement,
html.velina-app .s-advertisement,
html.velina-app .announcement-bar,
html.velina-app .top-announcement,
html.velina-app .marquee-mode,
html.velina-app .s-marquee,
html.velina-app [class*="announcement-bar"],
html.velina-app .preloader,
html.velina-app #preloader,
html.velina-app .s-loader-overlay,
html.velina-app .page-loader,
html.velina-app #page-loader,
html.velina-app .site-preloader,
html.velina-app .loading-overlay,
html.velina-app footer,
html.velina-app .store-footer,
html.velina-app #footer,
html.velina-app salla-footer,
html.velina-app .s-footer {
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
html.velina-app #wa-widget-send-button,
html.velina-app .whatsapp-widget,
html.velina-app .floating-whatsapp,
html.velina-app .wa-floating,
html.velina-app [id*="moatmt"],
html.velina-app [class*="moatmt"],
html.velina-app [id*="widget-host"],
html.velina-app [class*="widget-host"],
html.velina-app moatmt-widget-host,
html.velina-app #moatmt_chat_widget,
html.velina-app #moatmt-widget-send-button,
html.velina-app .moatmt-chat-box,
html.velina-app [id*="tawk"],
html.velina-app [class*="tawk-"],
html.velina-app #crisp-chatbox,
html.velina-app .crisp-client,
html.velina-app #intercom-container,
html.velina-app .intercom-lightweight-app,
html.velina-app #tidio-chat,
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

/* Ensure drawer backdrops remain tappable and modals sit above page layers */
html.velina-app .mm-wrapper__blocker,
html.velina-app .mm-ocd__backdrop {
  pointer-events: auto !important;
}

html.velina-app salla-login-modal,
html.velina-app salla-modal,
html.velina-app .s-login-modal,
html.velina-app .s-modal,
html.velina-app .s-modal-body,
html.velina-app [role="dialog"] {
  z-index: 999999 !important;
}

html.velina-app salla-login-modal iframe {
  min-height: 480px !important;
  width: 100% !important;
}
''';
}
