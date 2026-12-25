import 'package:equatable/equatable.dart';

class WebViewState extends Equatable {
  final int currentTab;
  final int cartCount;
  final bool isPageLoading;
  final bool isOffline;
  final String? failedUrl;
  final String barLanguage;
  final bool isModalOpen;
  final bool isDrawerOpen;
  final bool isCheckout;
  final bool isProductPage;
  final bool hasStickyBottomActionBar;
  final bool isNavBarVisible;
  final bool hasLoadedOnce;
  final bool canGoBack;

  const WebViewState({
    this.currentTab = 0,
    this.cartCount = 0,
    this.isPageLoading = true,
    this.isOffline = false,
    this.failedUrl,
    this.barLanguage = 'ar',
    this.isModalOpen = false,
    this.isDrawerOpen = false,
    this.isCheckout = false,
    this.isProductPage = false,
    this.hasStickyBottomActionBar = false,
    this.isNavBarVisible = true,
    this.hasLoadedOnce = false,
    this.canGoBack = false,
  });

  bool get isArabic => barLanguage == 'ar';

  /// True on Checkout/Payment pages, Product pages, and active Cart pages
  /// with a visible sticky checkout bar so [CustomBottomNav] stays out of the
  /// way of Salla's purchase & checkout CTAs.
  bool get hideBottomNavForPage =>
      isCheckout || isProductPage || hasStickyBottomActionBar;

  WebViewState copyWith({
    int? currentTab,
    int? cartCount,
    bool? isPageLoading,
    bool? isOffline,
    String? failedUrl,
    bool clearFailedUrl = false,
    String? barLanguage,
    bool? isModalOpen,
    bool? isDrawerOpen,
    bool? isCheckout,
    bool? isProductPage,
    bool? hasStickyBottomActionBar,
    bool? isNavBarVisible,
    bool? hasLoadedOnce,
    bool? canGoBack,
  }) {
    return WebViewState(
      currentTab: currentTab ?? this.currentTab,
      cartCount: cartCount ?? this.cartCount,
      isPageLoading: isPageLoading ?? this.isPageLoading,
      isOffline: isOffline ?? this.isOffline,
      failedUrl: clearFailedUrl ? null : (failedUrl ?? this.failedUrl),
      barLanguage: barLanguage ?? this.barLanguage,
      isModalOpen: isModalOpen ?? this.isModalOpen,
      isDrawerOpen: isDrawerOpen ?? this.isDrawerOpen,
      isCheckout: isCheckout ?? this.isCheckout,
      isProductPage: isProductPage ?? this.isProductPage,
      hasStickyBottomActionBar:
          hasStickyBottomActionBar ?? this.hasStickyBottomActionBar,
      isNavBarVisible: isNavBarVisible ?? this.isNavBarVisible,
      hasLoadedOnce: hasLoadedOnce ?? this.hasLoadedOnce,
      canGoBack: canGoBack ?? this.canGoBack,
    );
  }

  @override
  List<Object?> get props => [
    currentTab,
    cartCount,
    isPageLoading,
    isOffline,
    failedUrl,
    barLanguage,
    isModalOpen,
    isDrawerOpen,
    isCheckout,
    isProductPage,
    hasStickyBottomActionBar,
    isNavBarVisible,
    hasLoadedOnce,
    canGoBack,
  ];
}
