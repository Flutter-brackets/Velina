import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/core/constants/app_strings.dart';
import 'package:velina/core/constants/app_urls.dart';
import 'package:velina/features/webview/cubit/webview_cubit.dart';
import 'package:velina/features/webview/cubit/webview_state.dart';
import 'package:velina/features/webview/services/webview_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WebViewState', () {
    test('default values are correct', () {
      const state = WebViewState();
      expect(state.currentTab, 0);
      expect(state.cartCount, 0);
      expect(state.isPageLoading, true);
      expect(state.hasLoadedOnce, false);
      expect(state.isOffline, false);
      expect(state.failedUrl, isNull);
      expect(state.barLanguage, 'ar');
      expect(state.isArabic, true);
      expect(state.isModalOpen, false);
      expect(state.isCheckout, false);
      expect(state.isProductPage, false);
      expect(state.hasStickyBottomActionBar, false);
      expect(state.hideBottomNavForPage, false);
      expect(state.canGoBack, false);
    });

    test('copyWith works correctly including clearFailedUrl, barLanguage, and hideBottomNavForPage', () {
      const state = WebViewState();
      final updated = state.copyWith(
        currentTab: 2,
        cartCount: 5,
        isPageLoading: false,
        hasLoadedOnce: true,
        isOffline: true,
        failedUrl: 'https://velinaboutiquesa.com/ar/bags/p1',
        barLanguage: 'en',
        isModalOpen: true,
        isCheckout: true,
        isProductPage: true,
        hasStickyBottomActionBar: true,
        canGoBack: true,
      );
      expect(updated.currentTab, 2);
      expect(updated.cartCount, 5);
      expect(updated.isPageLoading, false);
      expect(updated.hasLoadedOnce, true);
      expect(updated.isOffline, true);
      expect(updated.failedUrl, 'https://velinaboutiquesa.com/ar/bags/p1');
      expect(updated.barLanguage, 'en');
      expect(updated.isArabic, false);
      expect(updated.isModalOpen, true);
      expect(updated.isCheckout, true);
      expect(updated.isProductPage, true);
      expect(updated.hasStickyBottomActionBar, true);
      expect(updated.hideBottomNavForPage, true);
      expect(updated.canGoBack, true);

      final cleared = updated.copyWith(isOffline: false, clearFailedUrl: true);
      expect(cleared.isOffline, false);
      expect(cleared.failedUrl, isNull);
    });
  });

  group('WebViewCubit', () {
    late WebViewCubit cubit;
    late bool isReachable;

    setUp(() {
      isReachable = true;
      cubit = WebViewCubit(reachabilityProbe: () async => isReachable);
    });

    tearDown(() {
      cubit.close();
    });

    test('onPageStarted syncs 4-tab index without prematurely flipping barLanguage', () {
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/en/cart'));
      expect(cubit.state.currentTab, 2);
      expect(cubit.state.barLanguage, 'ar'); // Not prematurely flipped before page confirms
      expect(cubit.state.isPageLoading, true);
      expect(cubit.state.hideBottomNavForPage, false);

      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/categories'));
      expect(cubit.state.currentTab, 1);

      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/profile'));
      expect(cubit.state.currentTab, 3);

      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar'));
      expect(cubit.state.currentTab, 0);
    });

    test('hides bottom nav on Product URL (/p...) and Checkout; stays visible on Home and Cart (empty or full)', () {
      // Home: visible
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar'));
      expect(cubit.state.isProductPage, false);
      expect(cubit.state.hideBottomNavForPage, false);

      // Product page (/p<digits>): hidden immediately
      cubit.onPageStarted(
        WebUri('https://velinaboutiquesa.com/ar/luxury-bag/p123456789'),
      );
      expect(cubit.state.isProductPage, true);
      expect(cubit.state.hideBottomNavForPage, true);

      // Navigating to /cart resets product/sticky flags and NEVER hides navbar even if stickyBottomBar(true) fires
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/cart'));
      expect(cubit.state.isProductPage, false);
      expect(cubit.state.hasStickyBottomActionBar, false);
      expect(cubit.state.hideBottomNavForPage, false);

      cubit.setStickyBottomActionBar(true);
      expect(cubit.state.hasStickyBottomActionBar, false);
      expect(cubit.state.hideBottomNavForPage, false);

      // Non-cart page with sticky purchase bar still hides navbar
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/bags'));
      cubit.setStickyBottomActionBar(true);
      expect(cubit.state.hasStickyBottomActionBar, true);
      expect(cubit.state.hideBottomNavForPage, true);
      cubit.setStickyBottomActionBar(false);
      expect(cubit.state.hideBottomNavForPage, false);

      // Checkout page -> hidden!
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/checkout'));
      expect(cubit.state.isCheckout, true);
      expect(cubit.state.hideBottomNavForPage, true);

      // Back to Home -> visible!
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar'));
      expect(cubit.state.isCheckout, false);
      expect(cubit.state.hideBottomNavForPage, false);
    });

    test('confirmStoreLanguage and syncConfirmedStoreMeta persist barLanguage strictly from loaded storefront', () async {
      // Starting navigation to /en does NOT prematurely switch barLanguage
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/en'));
      expect(cubit.state.barLanguage, 'ar');

      // Confirmed loaded storefront page flips barLanguage and persists in SharedPreferences
      await cubit.syncConfirmedStoreMeta(
        cartCount: 4,
        htmlLang: 'en',
        htmlDir: 'ltr',
        uri: WebUri('https://velinaboutiquesa.com/en'),
      );
      expect(cubit.state.cartCount, 4);
      expect(cubit.state.barLanguage, 'en');
      expect(cubit.state.isArabic, false);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppStrings.keyBarLanguage), 'en');

      // Checkout or external host must NOT overwrite confirmed storefront language
      await cubit.confirmStoreLanguage(
        htmlLang: 'ar',
        htmlDir: 'rtl',
        uri: WebUri('https://velinaboutiquesa.com/ar/checkout'),
      );
      expect(cubit.state.barLanguage, 'en');

      await cubit.confirmStoreLanguage(
        htmlLang: 'ar',
        htmlDir: 'rtl',
        uri: WebUri('https://accounts.google.com/signin'),
      );
      expect(cubit.state.barLanguage, 'en');

      // Fresh cubit loads persisted 'en' language cleanly from SharedPreferences
      final restoredCubit = WebViewCubit(reachabilityProbe: () async => true);
      addTearDown(restoredCubit.close);
      await restoredCubit.loadPersistedLanguage();
      expect(restoredCubit.state.barLanguage, 'en');
    });

    test('setModalOpen toggles state and restores underlying tab on close', () {
      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar/cart'));
      expect(cubit.state.currentTab, 2);

      cubit.selectTab(3); // tap Account
      expect(cubit.state.currentTab, 3);

      cubit.setModalOpen(true);
      expect(cubit.state.isModalOpen, true);

      cubit.setModalOpen(false);
      expect(cubit.state.isModalOpen, false);
      expect(cubit.state.currentTab, 2); // restored to cart
    });

    test('syncTabWithUrl detects checkout and payment paths', () {
      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar/checkout'));
      expect(cubit.state.isCheckout, true);

      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar/payment/3ds'));
      expect(cubit.state.isCheckout, true);
    });

    test('syncTabWithUrl preserves isDrawerOpen and isModalOpen on hash-only fragment changes', () {
      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/ar'));
      cubit.setDrawerOpen(true);
      cubit.setModalOpen(true);
      expect(cubit.state.isDrawerOpen, true);
      expect(cubit.state.isModalOpen, true);

      // Opening drawer via <a href="#mobile-menu"> fires a fragment-only history update
      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar#mobile-menu'));
      expect(cubit.lastKnownUri.toString(), 'https://velinaboutiquesa.com/ar#mobile-menu');
      expect(cubit.state.isDrawerOpen, true);
      expect(cubit.state.isModalOpen, true);

      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar#mm-0'));
      expect(cubit.lastKnownUri.toString(), 'https://velinaboutiquesa.com/ar#mm-0');
      expect(cubit.state.isDrawerOpen, true);
      expect(cubit.state.isModalOpen, true);

      // Actual path navigation still resets drawer/modal state normally
      cubit.syncTabWithUrl(WebUri('https://velinaboutiquesa.com/ar/cart'));
      expect(cubit.state.currentTab, 2);
      expect(cubit.state.isDrawerOpen, false);
      expect(cubit.state.isModalOpen, false);
    });

    test('onPageLoaded completes loading, marks hasLoadedOnce, and clears offline state', () {
      cubit.setOfflineStatus(
        true,
        failedUrl: 'https://velinaboutiquesa.com/en/bags',
      );
      expect(cubit.state.isOffline, true);
      expect(cubit.state.failedUrl, 'https://velinaboutiquesa.com/en/bags');

      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/en'));
      expect(cubit.state.hasLoadedOnce, true);
      expect(cubit.state.isPageLoading, false);
      expect(cubit.state.isOffline, false);
      expect(cubit.state.failedUrl, isNull);
    });

    test('selectTab updates tab index cleanly without blocking loader or premature modal lock', () {
      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/ar'));
      expect(cubit.state.isPageLoading, false);

      cubit.selectTab(1); // Categories
      expect(cubit.state.currentTab, 1);
      expect(cubit.state.isModalOpen, false);
      expect(cubit.state.isPageLoading, false);

      cubit.selectTab(2); // Cart
      expect(cubit.state.currentTab, 2);
      expect(cubit.state.canGoBack, false);
      expect(cubit.state.isPageLoading, false);

      // Account tab (3) also clears canGoBack cleanly
      cubit.updateCanGoBack(true, uri: WebUri('https://velinaboutiquesa.com/ar/bags/p1'));
      cubit.selectTab(3); // Account
      expect(cubit.state.currentTab, 3);
      expect(cubit.state.canGoBack, false);
      expect(cubit.state.isModalOpen, false);
      expect(cubit.state.isNavBarVisible, true);

      cubit.updateCanGoBack(true, uri: WebUri('https://velinaboutiquesa.com/ar/bags/p1'));
      cubit.selectTab(1); // Categories
      expect(cubit.state.currentTab, 1);
      expect(cubit.state.canGoBack, false);
    });

    test('updateScroll toggles bottom-nav auto-hide on Home and keeps navbar visible on Cart and Profile', () {
      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/ar'));
      cubit.updateScroll(10);
      expect(cubit.state.isNavBarVisible, true);

      cubit.updateScroll(120);
      expect(cubit.state.isNavBarVisible, false);

      // Continuing to scroll down updates _lastScrollY so scrolling back up reveals navbar immediately
      cubit.updateScroll(600);
      expect(cubit.state.isNavBarVisible, false);
      cubit.updateScroll(540);
      expect(cubit.state.isNavBarVisible, true);

      // On Cart (/cart), downward scroll must NEVER hide the navbar.
      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/ar/cart'));
      cubit.updateScroll(300);
      expect(cubit.state.isNavBarVisible, true);
      cubit.updateScroll(700);
      expect(cubit.state.isNavBarVisible, true);

      // On Profile (/ar/profile), downward scroll and stickyBottomBar must NEVER hide the navbar.
      cubit.onPageLoaded(WebUri('https://velinaboutiquesa.com/ar/profile'));
      cubit.setStickyBottomActionBar(true);
      expect(cubit.state.hideBottomNavForPage, false);
      cubit.updateScroll(300);
      expect(cubit.state.isNavBarVisible, true);
      cubit.updateScroll(700);
      expect(cubit.state.isNavBarVisible, true);
    });

    test('Account fallback uses /profile and never deprecated /customer/profile', () {
      expect(AppUrls.profileUrl, 'https://velinaboutiquesa.com/ar/profile');
      expect(AppUrls.profileUrl, isNot(contains('/customer/profile')));

      expect(
        WebviewSettings.homeUrlForLanguage('ar'),
        'https://velinaboutiquesa.com/ar',
      );
      expect(
        WebviewSettings.homeUrlForLanguage('en'),
        'https://velinaboutiquesa.com/en',
      );
      expect(
        WebviewSettings.categoriesUrlForLanguage('en'),
        'https://velinaboutiquesa.com/en/categories',
      );
      expect(
        WebviewSettings.cartUrlForLanguage('ar'),
        'https://velinaboutiquesa.com/ar/cart',
      );
      expect(
        WebviewSettings.accountProfileUrlForLanguage('en'),
        'https://velinaboutiquesa.com/en/profile',
      );
      expect(
        WebviewSettings.accountProfileUrlForLanguage('ar'),
        'https://velinaboutiquesa.com/ar/profile',
      );
      expect(
        WebviewSettings.loginUrlForLanguage('ar'),
        'https://velinaboutiquesa.com/ar/login',
      );
    });

    test('updateCanGoBack toggles canGoBack state and hides on main root tabs', () {
      expect(cubit.state.canGoBack, false);
      cubit.updateCanGoBack(true);
      expect(cubit.state.canGoBack, true);

      // Sub-page allows canGoBack = true
      final productUri = WebUri('https://velinaboutiquesa.com/ar/bags/p123');
      cubit.onPageLoaded(productUri);
      cubit.updateCanGoBack(true, uri: productUri);
      expect(cubit.state.canGoBack, true);

      // Main root tabs (including Home with benign query params) & Blog routes force canGoBack = false
      for (final url in [
        'https://velinaboutiquesa.com/',
        'https://velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com/en/',
        'https://velinaboutiquesa.com/ar?utm_source=app&intended_to=%2Fprofile',
        'https://velinaboutiquesa.com/ar/categories',
        'https://velinaboutiquesa.com/ar/categories/bags',
        'https://velinaboutiquesa.com/ar/offers',
        'https://velinaboutiquesa.com/ar/cart',
        'https://velinaboutiquesa.com/en/cart/summary',
        'https://velinaboutiquesa.com/ar/login',
        'https://velinaboutiquesa.com/ar/profile',
        'https://velinaboutiquesa.com/ar/profile/edit',
        'https://velinaboutiquesa.com/ar/orders',
        'https://velinaboutiquesa.com/ar/wishlist',
        'https://velinaboutiquesa.com/ar/search?q=bag',
        'https://velinaboutiquesa.com/blog',
        'https://velinaboutiquesa.com/ar/blog',
        'https://velinaboutiquesa.com/en/blog/',
        'https://velinaboutiquesa.com/ar/blog/velina-guide',
      ]) {
        cubit.onPageLoaded(productUri);
        cubit.updateCanGoBack(true, uri: productUri);
        expect(cubit.state.canGoBack, true);

        final tabUri = WebUri(url);
        cubit.onPageLoaded(tabUri);
        expect(cubit.state.canGoBack, false, reason: 'Failed for $url');
        cubit.updateCanGoBack(true, uri: tabUri);
        expect(cubit.state.canGoBack, false, reason: 'Failed override for $url');
      }

      // Home with explicit search/filter/pagination query params allows Back
      for (final navUrl in [
        'https://velinaboutiquesa.com/ar?q=bag',
        'https://velinaboutiquesa.com/ar?page=2',
        'https://velinaboutiquesa.com/ar?category=12',
        'https://velinaboutiquesa.com/ar?brand=fendi',
      ]) {
        expect(
          WebviewSettings.isMainTabUrl(WebUri(navUrl)),
          isFalse,
          reason: 'Expected $navUrl to allow Back',
        );
      }

      // Salla /account/profile routes map to Account tab (3) and suppress Back
      for (final accountUrl in [
        'https://velinaboutiquesa.com/ar/account/profile',
        'https://velinaboutiquesa.com/en/account/profile',
      ]) {
        final accountUri = WebUri(accountUrl);
        expect(
          WebViewCubit.tabIndexForUri(accountUri),
          3,
          reason: 'Expected tab 3 for $accountUrl',
        );
        expect(
          WebviewSettings.isMainTabUrl(accountUri),
          isTrue,
          reason: 'Expected isMainTabUrl true for $accountUrl',
        );
      }

      // Blog does not alter tabIndexForUri
      expect(
        WebViewCubit.tabIndexForUri(WebUri('https://velinaboutiquesa.com/ar/blog')),
        0,
      );
    });

    group('handleReceivedError', () {
      test('ignores sub-resource errors even when unreachable', () async {
        isReachable = false;
        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri('https://cdn.salla.sa/img/product.jpg'),
            isForMainFrame: false,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
            description: 'net::ERR_INTERNET_DISCONNECTED',
          ),
        );

        expect(cubit.state.isOffline, false);
        expect(cubit.state.failedUrl, isNull);
      });

      test('ignores cancelled navigations and unsupported schemes', () async {
        isReachable = false;
        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri('https://velinaboutiquesa.com/ar/bags/p1'),
            isForMainFrame: true,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.CANCELLED,
            description: 'NSURLErrorCancelled',
          ),
        );
        expect(cubit.state.isOffline, false);

        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri('https://velinaboutiquesa.com/ar/bags/p2'),
            isForMainFrame: true,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.UNKNOWN,
            description: 'net::ERR_ABORTED',
          ),
        );
        expect(cubit.state.isOffline, false);

        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri('whatsapp://send?phone=966500000000'),
            isForMainFrame: true,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.UNSUPPORTED_SCHEME,
            description: 'net::ERR_UNKNOWN_URL_SCHEME',
          ),
        );
        expect(cubit.state.isOffline, false);
      });

      test('does not flash offline on transient error when internet is reachable', () async {
        isReachable = true;
        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri('https://velinaboutiquesa.com/ar/bags'),
            isForMainFrame: true,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.NETWORK_CONNECTION_LOST,
            description: 'The network connection was lost.',
          ),
        );

        expect(cubit.state.isOffline, false);
        expect(cubit.state.failedUrl, isNull);
        expect(cubit.state.isPageLoading, false);
      });

      test('shows offline and preserves failedUrl on genuine main-frame failure', () async {
        isReachable = false;
        const failed = 'https://velinaboutiquesa.com/ar/product/velina-bag';
        await cubit.handleReceivedError(
          request: WebResourceRequest(
            url: WebUri(failed),
            isForMainFrame: true,
          ),
          error: WebResourceError(
            type: WebResourceErrorType.HOST_LOOKUP,
            description: 'net::ERR_NAME_NOT_RESOLVED',
          ),
        );

        expect(cubit.state.isOffline, true);
        expect(cubit.state.failedUrl, failed);
        expect(cubit.state.isPageLoading, false);

        expect(cubit.consumeFailedUrl(), failed);
        expect(cubit.state.failedUrl, isNull);
      });
    });
  });
}
