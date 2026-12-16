/// Safe injected CSS styles for Salla WebView cleanup and floating buttons.
class DomCleanerCss {
  const DomCleanerCss._();

  static const String css = '''
    :root { --velina-cart-footer-h: 165px; }
    html, body, main, #app, .app-inner { padding-top: 0 !important; margin-top: 0 !important; }
    html, body { overflow-x: hidden !important; }
    body, footer { padding-bottom: 92px !important; }
    #mobile-nav, .mobile-nav-inner, .mobile-nav-outer, .s-bottom-nav, salla-bottom-nav {
      display: none !important; height: 0 !important; visibility: hidden !important; opacity: 0 !important; pointer-events: none !important;
    }
    .mm-ocd__close, .close-mobile-menu, .s-mobile-menu-close, .mobile-menu-close,
    .mm-btn_close, .mm-btn--close, button.close-btn, button.mm-btn_close,
    .mm-menu__close, [class*="close-mobile"], [class*="mobile-menu-close"],
    [class*="menu-close"], html.mm-wrapper_opened .mm-btn--close,
    html.mm-wrapper--opened .mm-btn--close, html.mm-wrapper_opened [class*="close-btn"],
    .mm-wrapper__blocker [class*="close"] {
      display: none !important; visibility: hidden !important; opacity: 0 !important; pointer-events: none !important; width: 0 !important; height: 0 !important;
    }
    .mm-wrapper__blocker, .mm-ocd__backdrop { pointer-events: auto !important; }
    salla-chat-widget, .salla-chat-widget, #wa-widget-send-button,
    [id*="moatmt"], [class*="moatmt"], [id*="widget-host"], [class*="widget-host"],
    moatmt-widget-host, #moatmt_chat_widget, #moatmt-widget-send-button, .moatmt-chat-box {
      display: none !important; visibility: hidden !important; opacity: 0 !important; pointer-events: none !important; width: 0 !important; height: 0 !important;
    }
    html.mm-wrapper_opened #scroll-top, html.mm-wrapper--opened #scroll-top,
    html.mm-wrapper_opened .scroll-top, html.mm-wrapper--opened .scroll-top,
    html.mm-wrapper_opened .progress-wrap, html.mm-wrapper--opened .progress-wrap {
      display: none !important; visibility: hidden !important; opacity: 0 !important; pointer-events: none !important;
    }
    button.scroll-top, #scroll-top, .btn-scroll-top, [class*="scroll-top"], .progress-wrap, [class*="progress-wrap"], [aria-label*="top"], [aria-label*="أعلى"] {
      bottom: 88px !important; right: 14px !important;
      transform: scale(0.76) !important; transform-origin: bottom right !important; z-index: 24 !important;
    }
    html.velina-in-cart button.scroll-top, html.velina-in-cart #scroll-top, html.velina-in-cart .scroll-top,
    html.velina-in-cart .btn-scroll-top, html.velina-in-cart [id*="scroll-top"], html.velina-in-cart [class*="scroll-top"],
    html.velina-in-cart [id*="scroll-to-top"], html.velina-in-cart [class*="scroll-to-top"],
    html.velina-in-cart #back-to-top, html.velina-in-cart .back-to-top, html.velina-in-cart [id*="back-to-top"],
    html.velina-in-cart [class*="back-to-top"], html.velina-in-cart [data-back-to-top],
    html.velina-in-cart .progress-wrap, html.velina-in-cart [class*="progress-wrap"],
    html.velina-in-cart button[aria-label*="top"], html.velina-in-cart a[aria-label*="top"],
    html.velina-in-cart button[aria-label*="أعلى"], html.velina-in-cart a[aria-label*="أعلى"],
    .cart-page button.scroll-top, .cart-page #scroll-top, .cart-page .scroll-top,
    .cart-page [class*="scroll-top"], .cart-page .progress-wrap, .cart-page [class*="progress-wrap"] {
      display: none !important; visibility: hidden !important; opacity: 0 !important; pointer-events: none !important; width: 0 !important; height: 0 !important;
    }
    body[class*="cart"] .cart-submit-wrap, body[class*="cart"] [class*="cart-summary-sticky"],
    body[class*="cart"] [class*="sticky-cart"], body[class*="cart"] [class*="cart-total"],
    body[class*="cart"] [class*="cart-footer"], body[class*="cart"] [class*="summary-footer"],
    .cart-page .cart-submit-wrap, .cart-page [class*="cart-summary-sticky"],
    .cart-page [class*="sticky-cart"], .cart-page [class*="cart-total"],
    .cart-page [class*="cart-footer"], .cart-page [class*="summary-footer"] {
      bottom: 82px !important; z-index: 25 !important;
    }
    form[action*="cart"], .cart-page, body[class*="cart"] { padding-bottom: 140px !important; }
    salla-login-modal, salla-modal, .s-login-modal, .s-modal, .s-modal-body, [role="dialog"] { z-index: 999999 !important; }
    salla-login-modal iframe { min-height: 480px !important; width: 100% !important; }
    .s-product-card-image img, .s-product-card-image img.lazy,
    img.lazy, img.my-lazy, img.lazy-img, img[data-src] {
      opacity: 1 !important;
      transition: opacity 0.12s ease-out !important;
    }
    img.my-lazy { transform: none !important; }
    @media (max-width: 768px) {
      section h1, section h2,
      [class*="slider"] h1, [class*="slider"] h2,
      [class*="banner"] h1, [class*="banner"] h2,
      .s-slider-block__title, .s-block--hero-slider h1, .s-block--hero-slider h2,
      .s-block-fullscreen-banners h1, .s-block-fullscreen-banners h2,
      .floating_text h1, .floating_text h2 {
        font-size: clamp(1.15rem, 5.2vw, 1.55rem) !important;
        line-height: 1.35 !important;
        max-width: 92vw !important;
        width: auto !important;
        margin-inline: auto !important;
        padding-inline: 12px !important;
        white-space: normal !important;
        overflow-wrap: break-word !important;
        box-sizing: border-box !important;
      }
      [class*="slider"] p, [class*="banner"] p,
      .s-block--hero-slider p, .s-block-fullscreen-banners p, .floating_text p {
        font-size: clamp(0.85rem, 3.6vw, 1rem) !important;
        line-height: 1.45 !important;
        max-width: 92vw !important;
        margin-inline: auto !important;
        padding-inline: 12px !important;
        white-space: normal !important;
        overflow-wrap: break-word !important;
        box-sizing: border-box !important;
      }
      .floating-wrapper, .floating_text {
        max-width: 100% !important;
        box-sizing: border-box !important;
      }
    }
  ''';
}
