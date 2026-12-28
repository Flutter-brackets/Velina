import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/app_urls.dart';
import '../../../core/responsive/breakpoints.dart';
import '../services/connectivity_guard.dart';
import '../services/webview_settings.dart';
import 'webview_state.dart';

/// Cubit managing state, navigation, modal sync, confirmed language sync,
/// page-aware bottom-nav visibility, and error/offline state for Velina WebView.
class WebViewCubit extends Cubit<WebViewState> {
  final ReachabilityProbeFn _reachabilityProbe;

  /// Form-factor flag (`shortestSide >= 600`) resolved once without subscribing
  /// the WebView tree to [MediaQuery] updates.
  final bool isTablet;

  Timer? _safetyTimer;
  WebUri? _lastKnownUri;
  int _lastScrollY = 0;

  static final Set<WebResourceErrorType> _ignoredErrorTypes = {
    WebResourceErrorType.CANCELLED,
    WebResourceErrorType.USER_CANCELLED_AUTHENTICATION,
    WebResourceErrorType.UNSUPPORTED_SCHEME,
  };

  WebViewCubit({
    ReachabilityProbeFn? reachabilityProbe,
    bool? isTablet,
  }) : _reachabilityProbe =
           reachabilityProbe ?? ConnectivityGuard.defaultReachabilityProbe,
       isTablet = isTablet ?? Breakpoints.isTabletFromPlatform(),
       super(const WebViewState()) {
    _armColdStartSafetyTimer();
    unawaited(loadPersistedLanguage());
  }

  WebUri? get lastKnownUri => _lastKnownUri;

  /// Maps a storefront URI to the corresponding 4-tab index:
  /// `0` Home, `1` Categories, `2` Cart, `3` Account.
  static int tabIndexForUri(WebUri? uri) {
    if (uri == null) return 0;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    if (host.contains('accounts.salla.com')) return 3;
    final stripped = path.replaceFirst(RegExp(r'^/(ar|en)(?=/|$)'), '');
    if (stripped == '/cart' || stripped.startsWith('/cart/')) return 2;
    if (stripped == '/categories' ||
        stripped.startsWith('/categories/') ||
        stripped == '/offers' ||
        stripped.startsWith('/offers/')) {
      return 1;
    }
    if (stripped == '/login' ||
        stripped.startsWith('/login/') ||
        stripped == '/account' ||
        stripped.startsWith('/account/') ||
        stripped == '/profile' ||
        stripped.startsWith('/profile/') ||
        stripped == '/orders' ||
        stripped.startsWith('/orders/') ||
        stripped == '/wishlist' ||
        stripped.startsWith('/wishlist/')) {
      return 3;
    }
    return 0;
  }

  /// Resolves confirmed storefront language (`'ar'` or `'en'`) strictly from
  /// a loaded storefront document (`lang`/`dir` attributes and URL path).
  static String? resolveConfirmedLanguage({
    String? htmlLang,
    String? htmlDir,
    WebUri? uri,
  }) {
    if (uri != null) {
      final host = uri.host.toLowerCase();
      final isCheckoutOrExternal =
          AppUrls.isCheckoutUri(uri) ||
          (host.isNotEmpty && !AppUrls.isStoreHost(host));
      if (isCheckoutOrExternal) return null;
    }

    final normalizedLang = htmlLang?.trim().toLowerCase() ?? '';
    if (normalizedLang == 'en' || normalizedLang.startsWith('en-')) {
      return 'en';
    }
    if (normalizedLang == 'ar' || normalizedLang.startsWith('ar-')) {
      return 'ar';
    }

    final normalizedDir = htmlDir?.trim().toLowerCase() ?? '';
    if (normalizedDir == 'ltr') return 'en';
    if (normalizedDir == 'rtl') return 'ar';

    final path = uri?.path.toLowerCase() ?? '';
    if (path == '/en' || path.startsWith('/en/')) return 'en';
    if (path == '/ar' || path.startsWith('/ar/')) return 'ar';
    return null;
  }

  /// Loads the last confirmed bottom-bar language from [SharedPreferences].
  Future<void> loadPersistedLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(AppStrings.keyBarLanguage);
      if (isClosed) return;
      if ((saved == 'ar' || saved == 'en') && saved != state.barLanguage) {
        emit(state.copyWith(barLanguage: saved));
      }
    } catch (_) {}
  }

  /// Confirms and persists `barLanguage` strictly from a loaded storefront page
  /// so the bottom bar never flips prematurely before the page finishes switching.
  Future<void> confirmStoreLanguage({
    String? htmlLang,
    String? htmlDir,
    WebUri? uri,
  }) async {
    if (isClosed || state.isCheckout) return;
    final resolved = resolveConfirmedLanguage(
      htmlLang: htmlLang,
      htmlDir: htmlDir,
      uri: uri ?? _lastKnownUri,
    );
    if (resolved == null || resolved == state.barLanguage) return;
    emit(state.copyWith(barLanguage: resolved));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppStrings.keyBarLanguage, resolved);
    } catch (_) {}
  }

  /// Syncs confirmed store metadata (cart count + confirmed page language)
  /// from `onLoadStop`.
  Future<void> syncConfirmedStoreMeta({
    int? cartCount,
    String? htmlLang,
    String? htmlDir,
    WebUri? uri,
  }) async {
    if (isClosed) return;
    final newCart = (cartCount != null && cartCount != state.cartCount)
        ? cartCount
        : null;
    final resolvedLang = !state.isCheckout
        ? resolveConfirmedLanguage(
            htmlLang: htmlLang,
            htmlDir: htmlDir,
            uri: uri ?? _lastKnownUri,
          )
        : null;
    final nextLang = (resolvedLang != null && resolvedLang != state.barLanguage)
        ? resolvedLang
        : null;

    if (newCart != null || nextLang != null) {
      emit(state.copyWith(cartCount: newCart, barLanguage: nextLang));
    }
    if (nextLang != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppStrings.keyBarLanguage, nextLang);
      } catch (_) {}
    }
  }

  void _armColdStartSafetyTimer() {
    _safetyTimer?.cancel();
    _safetyTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!isClosed && !state.hasLoadedOnce) {
        emit(state.copyWith(hasLoadedOnce: true, isPageLoading: false));
      }
    });
  }

  void setStickyBottomActionBar(bool visible) {
    final tab = tabIndexForUri(_lastKnownUri);
    if (visible && (tab == 2 || tab == 3) && !state.isCheckout) {
      return;
    }
    if (!isClosed && visible != state.hasStickyBottomActionBar) {
      emit(state.copyWith(hasStickyBottomActionBar: visible));
    }
  }

  void setOfflineStatus(bool offline, {String? failedUrl}) {
    if (isClosed) return;
    if (offline) {
      final preservedUrl =
          failedUrl ??
          state.failedUrl ??
          _lastKnownUri?.toString() ??
          AppUrls.baseUrl;
      if (!state.isOffline || state.failedUrl != preservedUrl) {
        emit(
          state.copyWith(
            isOffline: true,
            failedUrl: preservedUrl,
            isPageLoading: false,
          ),
        );
      }
    } else if (state.isOffline || state.failedUrl != null) {
      emit(state.copyWith(isOffline: false, clearFailedUrl: true));
    }
  }

  /// Returns and clears the last preserved failed URL for retry navigation.
  String? consumeFailedUrl() {
    final url = state.failedUrl;
    if (url != null && !isClosed) {
      emit(state.copyWith(clearFailedUrl: true));
    }
    return url;
  }

  static bool _isBenignErrorDescription(String description) {
    final lower = description.toLowerCase();
    return lower.contains('err_aborted') ||
        lower.contains('frame load interrupted') ||
        lower.contains('plug-in handled load') ||
        lower.contains('cancelled') ||
        lower.contains('canceled');
  }

  /// Evaluates WebView resource errors by main-frame flag, error type, and
  /// real reachability so sub-resource errors and cancelled navigations are
  /// ignored while genuine main-frame network failures show [OfflineScreen]
  /// and preserve `failedUrl`.
  Future<void> handleReceivedError({
    required WebResourceRequest request,
    required WebResourceError error,
    ReachabilityProbeFn? reachabilityCheck,
  }) async {
    if (isClosed) return;

    // 1. Ignore sub-resource failures (images, analytics, third-party scripts).
    if (request.isForMainFrame != true) return;

    // 2. Ignore non-http(s) URLs and benign/cancelled navigations.
    final uri = request.url;
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isNotEmpty && scheme != 'http' && scheme != 'https') return;
    if (_ignoredErrorTypes.contains(error.type) ||
        _isBenignErrorDescription(error.description)) {
      return;
    }

    _safetyTimer?.cancel();

    // 3. Probe real upstream reachability before displaying OfflineScreen.
    bool isReachable;
    try {
      isReachable = await (reachabilityCheck ?? _reachabilityProbe)();
    } catch (_) {
      isReachable = false;
    }
    if (isClosed) return;

    if (!isReachable) {
      final rawUrl = uri.toString();
      final preservedUrl = rawUrl.isNotEmpty
          ? rawUrl
          : (_lastKnownUri?.toString() ?? AppUrls.baseUrl);
      emit(
        state.copyWith(
          isOffline: true,
          failedUrl: preservedUrl,
          isPageLoading: false,
        ),
      );
    } else if (state.isPageLoading) {
      emit(state.copyWith(isPageLoading: false));
    }
  }

  void onPageCommitVisible(WebUri? uri) {
    if (uri != null) _lastKnownUri = uri;
    if (!state.hasLoadedOnce || state.isOffline || state.failedUrl != null) {
      _safetyTimer?.cancel();
      emit(
        state.copyWith(
          hasLoadedOnce: true,
          isOffline: false,
          clearFailedUrl: true,
        ),
      );
    }
  }

  void _syncNavigation(
    WebUri? uri, {
    required bool loading,
    bool? hasLoadedOnce,
    bool clearOffline = false,
    bool resetStickyBar = false,
  }) {
    if (uri != null) _lastKnownUri = uri;
    if (resetStickyBar) _lastScrollY = 0;
    final isCheckout = AppUrls.isCheckoutUri(uri);
    final isProduct = AppUrls.isProductUri(uri);
    final isMainTab = uri != null && WebviewSettings.isMainTabUrl(uri);
    final nextTab = tabIndexForUri(uri);

    // Note: barLanguage is intentionally NOT updated here on navigation start;
    // it syncs strictly from confirmed loaded pages via syncConfirmedStoreMeta /
    // confirmStoreLanguage so the bottom bar never flips prematurely.
    emit(
      state.copyWith(
        isPageLoading: loading,
        hasLoadedOnce: hasLoadedOnce ?? state.hasLoadedOnce,
        isOffline: clearOffline ? false : state.isOffline,
        clearFailedUrl: clearOffline,
        isModalOpen: false,
        isDrawerOpen: false,
        currentTab: nextTab,
        isCheckout: isCheckout,
        isProductPage: isProduct,
        hasStickyBottomActionBar:
            (resetStickyBar || nextTab == 2 || nextTab == 3)
            ? false
            : state.hasStickyBottomActionBar,
        isNavBarVisible:
            (resetStickyBar || nextTab == 2 || nextTab == 3 || !loading)
            ? true
            : state.isNavBarVisible,
        canGoBack: isMainTab ? false : state.canGoBack,
      ),
    );
  }

  static bool _isFragmentOnlyChange(WebUri? prev, WebUri? next) {
    if (prev == null || next == null) return false;
    return prev.scheme.toLowerCase() == next.scheme.toLowerCase() &&
        prev.host.toLowerCase() == next.host.toLowerCase() &&
        prev.port == next.port &&
        prev.path == next.path &&
        prev.query == next.query;
  }

  void syncTabWithUrl(WebUri? uri) {
    if (_isFragmentOnlyChange(_lastKnownUri, uri)) {
      _lastKnownUri = uri;
      return;
    }
    _syncNavigation(uri, loading: state.isPageLoading);
  }

  void setDrawerOpen(bool open) => open != state.isDrawerOpen
      ? emit(state.copyWith(isDrawerOpen: open))
      : null;

  void updateCartCount(int count) =>
      count != state.cartCount ? emit(state.copyWith(cartCount: count)) : null;

  void updateCanGoBack(bool value, {WebUri? uri}) {
    final targetUri = uri ?? _lastKnownUri;
    final allowed =
        value &&
        (targetUri == null || !WebviewSettings.isMainTabUrl(targetUri));
    if (!isClosed && allowed != state.canGoBack) {
      emit(state.copyWith(canGoBack: allowed));
    }
  }

  void setModalOpen(bool open) {
    int tab = state.currentTab;
    bool navVisible = state.isNavBarVisible;
    if (!open) {
      tab = tabIndexForUri(_lastKnownUri);
      navVisible = true;
    }
    if (open != state.isModalOpen ||
        tab != state.currentTab ||
        navVisible != state.isNavBarVisible) {
      emit(
        state.copyWith(
          isModalOpen: open,
          currentTab: tab,
          isNavBarVisible: navVisible,
        ),
      );
    }
  }

  void onPageStarted(WebUri? uri) {
    if (!state.hasLoadedOnce) _armColdStartSafetyTimer();
    _syncNavigation(uri, loading: true, resetStickyBar: true);
  }

  void onPageLoaded(WebUri? uri) {
    _safetyTimer?.cancel();
    _lastScrollY = 0;
    _syncNavigation(
      uri,
      loading: false,
      hasLoadedOnce: true,
      clearOffline: true,
    );
  }

  void selectTab(int index) {
    if (index >= 0 && index <= 3) {
      emit(
        state.copyWith(
          currentTab: index,
          canGoBack: false,
          isNavBarVisible: true,
        ),
      );
    }
  }

  void updateScroll(int y) {
    final tab = tabIndexForUri(_lastKnownUri);
    if (tab == 2 || tab == 3) {
      _lastScrollY = y;
      if (!state.isNavBarVisible) {
        emit(state.copyWith(isNavBarVisible: true));
      }
      return;
    }

    final delta = y - _lastScrollY;
    bool? newNavVisible;
    if (y < 60) {
      newNavVisible = true;
      _lastScrollY = y;
    } else if (delta > 25) {
      if (state.isNavBarVisible) newNavVisible = false;
      _lastScrollY = y;
    } else if (delta < -25) {
      if (!state.isNavBarVisible) newNavVisible = true;
      _lastScrollY = y;
    }
    if (newNavVisible != null && newNavVisible != state.isNavBarVisible) {
      emit(state.copyWith(isNavBarVisible: newNavVisible));
    }
  }

  @override
  Future<void> close() {
    _safetyTimer?.cancel();
    return super.close();
  }
}
