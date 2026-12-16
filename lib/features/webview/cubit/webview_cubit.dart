import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../services/webview_settings.dart';
import 'webview_state.dart';

/// Cubit managing state, navigation, modal sync, and auto-hide for Velina WebView.
class WebViewCubit extends Cubit<WebViewState> {
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _safetyTimer;
  WebUri? _lastKnownUri;
  int _lastScrollY = 0;
  double _currentScrollY = 0.0;
  bool _pendingBackRestore = false;
  final List<({String url, double scrollY})> _scrollHistory = [];

  WebViewCubit() : super(const WebViewState()) {
    _connSub = Connectivity().onConnectivityChanged.listen((res) {
      final off = res.isEmpty || res.every((r) => r == ConnectivityResult.none);
      if (off != state.isOffline) emit(state.copyWith(isOffline: off));
    });
    _armColdStartSafetyTimer();
  }

  WebUri? get lastKnownUri => _lastKnownUri;
  double get currentScrollY => _currentScrollY;

  static String? normalizeUrl(WebUri? uri) {
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return null;
    final scheme = uri.scheme.isEmpty ? 'https' : uri.scheme.toLowerCase();
    final path = uri.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    final query = uri.query.isNotEmpty ? '?${uri.query}' : '';
    return '$scheme://$host$path$query';
  }

  void updateCssScrollY(double y) => _currentScrollY = y > 0 ? y : 0.0;

  void saveScrollPosition(WebUri? uri, double scrollY) {
    final key = normalizeUrl(uri);
    if (key == null) return;
    final clamped = scrollY > 0 ? scrollY : 0.0;
    if (_scrollHistory.isNotEmpty && _scrollHistory.last.url == key) {
      _scrollHistory[_scrollHistory.length - 1] = (url: key, scrollY: clamped);
      return;
    }
    _scrollHistory.add((url: key, scrollY: clamped));
    if (_scrollHistory.length > 30) _scrollHistory.removeAt(0);
  }

  bool hasSavedScrollFor(WebUri? uri) {
    final key = normalizeUrl(uri);
    if (key == null) return false;
    return _scrollHistory.any((entry) => entry.url == key);
  }

  void markBackNavigation() => _pendingBackRestore = true;

  double? consumeSavedScrollY(WebUri? uri) {
    final key = normalizeUrl(uri);
    if (key == null || _scrollHistory.isEmpty) {
      _pendingBackRestore = false;
      return null;
    }
    for (int i = _scrollHistory.length - 1; i >= 0; i--) {
      if (_scrollHistory[i].url == key) {
        final y = _scrollHistory[i].scrollY;
        _scrollHistory.removeRange(i, _scrollHistory.length);
        _pendingBackRestore = false;
        return y > 0 ? y : null;
      }
    }
    _pendingBackRestore = false;
    return null;
  }

  void _armColdStartSafetyTimer() {
    _safetyTimer?.cancel();
    _safetyTimer = Timer(const Duration(milliseconds: 4000), () {
      if (!isClosed) {
        emit(
          state.copyWith(
            hasCompletedInitialLoad: true,
            showInitialLoader: false,
            isPageLoading: false,
            progress: 1.0,
          ),
        );
      }
    });
  }

  void triggerTransitionLoader() {
    emit(state.copyWith(isPageLoading: true, progress: 0.25));
    _safetyTimer?.cancel();
    _safetyTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!isClosed && state.isPageLoading) {
        emit(state.copyWith(isPageLoading: false, progress: 1.0));
      }
    });
  }

  void onPageCommitVisible(WebUri? uri) => !state.hasCompletedInitialLoad
      ? emit(
          state.copyWith(
            hasCompletedInitialLoad: true,
            showInitialLoader: false,
          ),
        )
      : null;

  void _syncNavigation(WebUri? uri, {required bool loading, double? progress}) {
    if (uri != null) _lastKnownUri = uri;
    final path = uri?.path.toLowerCase() ?? '';
    final host = uri?.host.toLowerCase() ?? '';
    final isCheckout = path.contains('/checkout') || host.contains('checkout');
    final isStoreHost = host.isEmpty || host.contains('velinaboutiquesa.com');

    bool nextIsArabic = state.isArabic;
    if (uri != null && !isCheckout && isStoreHost) {
      if (path == '/en' || path.startsWith('/en/')) {
        nextIsArabic = false;
      } else if (path == '/ar' || path.startsWith('/ar/')) {
        nextIsArabic = true;
      }
    }

    final isMainTab = uri != null && VelinaWebViewSettings.isMainTabUrl(uri);

    emit(
      state.copyWith(
        isPageLoading: loading,
        progress: progress ?? (loading ? 0.25 : 1.0),
        isModalOpen: false,
        isDrawerOpen: false,
        currentTab: path.contains('/cart') ? 1 : 0,
        isCheckout: isCheckout,
        isArabic: nextIsArabic,
        canGoBack: isMainTab ? false : state.canGoBack,
      ),
    );
  }

  void syncTabWithUrl(WebUri? uri) => _syncNavigation(
    uri,
    loading: state.isPageLoading,
    progress: state.progress,
  );
  void setDrawerOpen(bool open) => open != state.isDrawerOpen
      ? emit(state.copyWith(isDrawerOpen: open))
      : null;
  void updateCartCount(int count) =>
      count != state.cartCount ? emit(state.copyWith(cartCount: count)) : null;

  void updateCanGoBack(bool value, {WebUri? uri}) {
    final targetUri = uri ?? _lastKnownUri;
    final allowed =
        value &&
        (targetUri == null || !VelinaWebViewSettings.isMainTabUrl(targetUri));
    if (!isClosed && allowed != state.canGoBack) {
      emit(state.copyWith(canGoBack: allowed));
    }
  }

  void setModalOpen(bool open) {
    int tab = state.currentTab;
    bool navVisible = state.isNavBarVisible;
    if (!open) {
      final p = _lastKnownUri?.path.toLowerCase() ?? '';
      tab = p.contains('/cart') ? 1 : 0;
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
    if (!_pendingBackRestore &&
        _lastKnownUri != null &&
        normalizeUrl(_lastKnownUri) != normalizeUrl(uri) &&
        !hasSavedScrollFor(uri)) {
      final prevKey = normalizeUrl(_lastKnownUri);
      if (prevKey != null &&
          (_scrollHistory.isEmpty || _scrollHistory.last.url != prevKey)) {
        saveScrollPosition(_lastKnownUri, _currentScrollY);
      }
    }
    if (!state.hasCompletedInitialLoad) _armColdStartSafetyTimer();
    _syncNavigation(uri, loading: true);
  }

  void onProgressChanged(int p) {
    final norm = (p / 100.0).clamp(0.15, 1.0);
    final initialDone = state.hasCompletedInitialLoad || p >= 60;
    if (p >= 75) {
      _safetyTimer?.cancel();
      emit(
        state.copyWith(
          progress: 1.0,
          isPageLoading: false,
          hasCompletedInitialLoad: true,
          showInitialLoader: false,
        ),
      );
    } else {
      emit(
        state.copyWith(
          progress: norm,
          isPageLoading: true,
          hasCompletedInitialLoad: initialDone,
          showInitialLoader: !initialDone,
        ),
      );
    }
  }

  void onPageLoaded(WebUri? uri) {
    _safetyTimer?.cancel();
    emit(
      state.copyWith(
        hasCompletedInitialLoad: true,
        showInitialLoader: false,
        isPageLoading: false,
        progress: 1.0,
      ),
    );
    _syncNavigation(uri, loading: false);
  }

  void selectTab(int index) {
    if (index == 0 || index == 1) {
      _pendingBackRestore = false;
      if (index == 0) _scrollHistory.clear();
      triggerTransitionLoader();
      emit(state.copyWith(currentTab: index, canGoBack: false));
    } else if (index == 2 || index == 3) {
      emit(state.copyWith(currentTab: index, isModalOpen: true));
    }
  }

  void updateScroll(int y) {
    final showTop = y > 350;
    final delta = y - _lastScrollY;
    bool? newNavVisible;
    if (y < 60) {
      newNavVisible = true;
      _lastScrollY = y;
    } else if (delta > 25 && state.isNavBarVisible) {
      newNavVisible = false;
      _lastScrollY = y;
    } else if (delta < -25 && !state.isNavBarVisible) {
      newNavVisible = true;
      _lastScrollY = y;
    }
    if (showTop != state.showScrollToTop ||
        (newNavVisible != null && newNavVisible != state.isNavBarVisible)) {
      emit(
        state.copyWith(
          showScrollToTop: showTop,
          isNavBarVisible: newNavVisible ?? state.isNavBarVisible,
        ),
      );
    }
  }

  void updateStoreMeta({int? cartCount, bool? isArabic}) {
    final newCart = (cartCount != null && cartCount != state.cartCount)
        ? cartCount
        : null;
    final newAr =
        (!state.isCheckout && isArabic != null && isArabic != state.isArabic)
        ? isArabic
        : null;
    if (newCart != null || newAr != null) {
      emit(state.copyWith(cartCount: newCart, isArabic: newAr));
    }
  }

  @override
  Future<void> close() {
    _connSub?.cancel();
    _safetyTimer?.cancel();
    return super.close();
  }
}
