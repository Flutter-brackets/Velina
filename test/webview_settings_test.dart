import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/core/constants/app_urls.dart';
import 'package:velina/features/webview/services/webview_scripts.dart';
import 'package:velina/features/webview/services/webview_settings.dart';

class _StubTabController extends PlatformInAppWebViewController {
  _StubTabController()
    : super.implementation(PlatformInAppWebViewControllerCreationParams(id: 1));

  final List<String> evaluatedScripts = [];
  final List<String> loadedUrls = [];
  dynamic evalResult = false;
  WebUri? stubUrl;

  @override
  Future<WebUri?> getUrl() async => stubUrl;

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    evaluatedScripts.add(source);
    return evalResult;
  }

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    // ignore: deprecated_member_use
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    loadedUrls.add(urlRequest.url?.toString() ?? '');
  }
}

void main() {
  group('WebviewSettings', () {
    test('defaultSettings uses LOAD_DEFAULT and required common/platform flags', () {
      final settings = WebviewSettings.defaultSettings;

      // Dynamic caching defaults to LOAD_DEFAULT online
      expect(settings.cacheMode, CacheMode.LOAD_DEFAULT);
      expect(settings.cacheEnabled, isTrue);
      expect(settings.domStorageEnabled, isTrue);
      expect(settings.databaseEnabled, isTrue);
      expect(settings.incognito, isFalse);

      // Common capabilities
      expect(settings.supportZoom, isFalse);
      expect(settings.javaScriptEnabled, isTrue);
      expect(settings.javaScriptCanOpenWindowsAutomatically, isTrue);
      expect(settings.supportMultipleWindows, isTrue);
      expect(settings.thirdPartyCookiesEnabled, isTrue);
      expect(settings.useShouldOverrideUrlLoading, isTrue);
      expect(settings.mediaPlaybackRequiresUserGesture, isFalse);
      expect(settings.verticalScrollBarEnabled, isFalse);
      expect(settings.horizontalScrollBarEnabled, isFalse);

      // Android performance, security, OAuth header hygiene & crash resilience
      expect(settings.useHybridComposition, isTrue);
      expect(settings.useOnRenderProcessGone, isTrue);
      expect(settings.hardwareAcceleration, isTrue);
      expect(settings.offscreenPreRaster, isTrue);
      expect(settings.useWideViewPort, isTrue);
      expect(settings.loadWithOverviewMode, isTrue);
      expect(
        settings.mixedContentMode,
        MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
      );
      expect(settings.allowFileAccess, isFalse);
      expect(settings.allowContentAccess, isFalse);
      expect(settings.safeBrowsingEnabled, isTrue);
      expect(
        settings.useShouldInterceptRequest,
        defaultTargetPlatform == TargetPlatform.android,
      );
      expect(settings.requestedWithHeaderOriginAllowList, isEmpty);

      // iOS stability & critical product-page crash fix
      expect(settings.allowsInlineMediaPlayback, isTrue);
      expect(settings.allowsBackForwardNavigationGestures, isTrue);
      expect(settings.allowsLinkPreview, isFalse);
      expect(settings.isFraudulentWebsiteWarningEnabled, isTrue);
      expect(settings.sharedCookiesEnabled, isTrue);
      expect(settings.limitsNavigationsToAppBoundDomains, isFalse);
      expect(settings.decelerationRate, ScrollViewDecelerationRate.NORMAL);
    });

    test('offlineSettings uses LOAD_CACHE_ELSE_NETWORK', () {
      final settings = WebviewSettings.offlineSettings;
      expect(settings.cacheMode, CacheMode.LOAD_CACHE_ELSE_NETWORK);
      expect(settings.allowsLinkPreview, isFalse);
    });

    test('Android user-agents are clean Mobile/Tablet Chrome without wv token', () {
      final phone = WebviewSettings.build(
        platform: TargetPlatform.android,
        isTablet: false,
      );
      final tablet = WebviewSettings.build(
        platform: TargetPlatform.android,
        isTablet: true,
      );

      for (final ua in [phone.userAgent!, tablet.userAgent!]) {
        expect(ua, contains('Chrome/'));
        expect(ua, contains('Safari/'));
        expect(ua.toLowerCase(), isNot(contains('; wv)')));
        expect(ua.toLowerCase(), isNot(contains('velina')));
      }
      expect(phone.userAgent, contains('Mobile Safari/'));
      expect(tablet.userAgent, isNot(contains('Mobile Safari/')));
      expect(phone.useShouldInterceptRequest, isTrue);
      expect(tablet.useShouldInterceptRequest, isTrue);
      expect(phone.requestedWithHeaderOriginAllowList, const <String>{});
    });

    test('iOS user-agents are clean Safari without wv or custom app tokens', () {
      final phone = WebviewSettings.build(
        platform: TargetPlatform.iOS,
        isTablet: false,
      );
      final tablet = WebviewSettings.build(
        platform: TargetPlatform.iOS,
        isTablet: true,
      );

      expect(phone.userAgent, contains('iPhone'));
      expect(tablet.userAgent, contains('iPad'));
      for (final ua in [phone.userAgent!, tablet.userAgent!]) {
        expect(ua, contains('Safari/604.1'));
        expect(ua.toLowerCase(), isNot(contains('; wv)')));
        expect(ua.toLowerCase(), isNot(contains('velina')));
      }
      expect(phone.allowsLinkPreview, isFalse);
      expect(tablet.allowsLinkPreview, isFalse);
    });

    test('buildPopupSettings matches parent UA and disables shouldOverrideUrlLoading for OAuth', () {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        for (final isTablet in [false, true]) {
          final parent = WebviewSettings.build(
            platform: platform,
            isTablet: isTablet,
          );
          final popup = WebviewSettings.buildPopupSettings(
            platform: platform,
            isTablet: isTablet,
          );

          expect(popup.userAgent, parent.userAgent);
          expect(popup.userAgent!.toLowerCase(), isNot(contains('; wv)')));
          expect(popup.useShouldOverrideUrlLoading, isFalse);
          expect(popup.useShouldInterceptRequest, isFalse);
          expect(popup.cacheMode, CacheMode.LOAD_DEFAULT);
          expect(popup.cacheEnabled, isTrue);
          expect(popup.incognito, isFalse);
          expect(popup.javaScriptEnabled, isTrue);
          expect(popup.javaScriptCanOpenWindowsAutomatically, isTrue);
          expect(popup.supportMultipleWindows, isTrue);
          expect(popup.thirdPartyCookiesEnabled, isTrue);
          expect(popup.sharedCookiesEnabled, isTrue);
          expect(popup.domStorageEnabled, isTrue);
          expect(popup.databaseEnabled, isTrue);
          expect(popup.limitsNavigationsToAppBoundDomains, isFalse);
          expect(popup.allowsLinkPreview, isFalse);
          expect(popup.requestedWithHeaderOriginAllowList, const <String>{});
        }
      }
    });
  });

  group('AppUrls allowlists & classification', () {
    test('allows storefront, Salla accounts, Salla CDN, and payment hosts in-app', () {
      for (final host in [
        'velinaboutiquesa.com',
        'www.velinaboutiquesa.com',
        'accounts.salla.com',
        'salla.sa',
        'checkout.salla.sa',
        'cdn.salla.sa',
        'checkout.tabby.ai',
        'checkout.tamara.co',
        'accounts.google.com',
      ]) {
        expect(
          AppUrls.isAllowedInAppHost(host),
          isTrue,
          reason: 'Expected $host to be allowed in-app',
        );
      }
    });

    test('identifies OAuth/auth popup URIs accurately', () {
      expect(
        AppUrls.isAuthPopupUri(Uri.parse('https://accounts.google.com/o/oauth2/v2/auth')),
        isTrue,
      );
      expect(
        AppUrls.isAuthPopupUri(Uri.parse('https://accounts.salla.com/login')),
        isTrue,
      );
      expect(
        AppUrls.isAuthPopupUri(Uri.parse('https://velinaboutiquesa.com/ar/bags/p123')),
        isFalse,
      );
    });

    test('identifies external schemes and WhatsApp links accurately', () {
      expect(
        AppUrls.isExternalSchemeOrWhatsApp(Uri.parse('tel:+966500000000')),
        isTrue,
      );
      expect(
        AppUrls.isExternalSchemeOrWhatsApp(Uri.parse('mailto:care@velinaboutiquesa.com')),
        isTrue,
      );
      expect(
        AppUrls.isExternalSchemeOrWhatsApp(Uri.parse('whatsapp://send?phone=966500000000')),
        isTrue,
      );
      expect(
        AppUrls.isExternalSchemeOrWhatsApp(Uri.parse('https://wa.me/966500000000')),
        isTrue,
      );
      expect(
        AppUrls.isExternalSchemeOrWhatsApp(Uri.parse('https://velinaboutiquesa.com/ar')),
        isFalse,
      );
    });

    test('handleTabAction(index == 1) NEVER navigates to /categories when openCategoriesJs returns false', () async {
      final platformController = _StubTabController()..evalResult = false;
      final controller = InAppWebViewController.fromPlatform(
        platform: platformController,
      );

      await WebviewSettings.handleTabAction(
        controller,
        1,
        barLanguage: 'ar',
        currentUri: WebUri('https://velinaboutiquesa.com/ar'),
      );

      expect(platformController.evaluatedScripts, [
        WebviewScripts.openCategoriesJs,
      ]);
      expect(platformController.loadedUrls, isEmpty);
    });

    test('syncStoreMeta batches lang, dir, and cart count into 1 JS call and preserves exact cart badge parsing', () async {
      final platformController = _StubTabController()
        ..stubUrl = WebUri('https://velinaboutiquesa.com/ar/cart')
        ..evalResult = {'lang': 'ar', 'dir': 'rtl', 'cart': ' 14 items '};
      final controller = InAppWebViewController.fromPlatform(
        platform: platformController,
      );

      int? receivedCart;
      String? receivedLang;
      String? receivedDir;
      WebUri? receivedUri;

      await WebviewSettings.syncStoreMeta(controller, ({
        int? cartCount,
        String? htmlLang,
        String? htmlDir,
        WebUri? uri,
      }) async {
        receivedCart = cartCount;
        receivedLang = htmlLang;
        receivedDir = htmlDir;
        receivedUri = uri;
      });

      expect(platformController.evaluatedScripts.length, 1);
      expect(receivedCart, 14);
      expect(receivedLang, 'ar');
      expect(receivedDir, 'rtl');
      expect(receivedUri?.toString(), 'https://velinaboutiquesa.com/ar/cart');
    });
  });
}
