import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/notification_prompt_manager.dart';
import '../../core/services/onesignal_service.dart';
import '../../core/theme/app_theme.dart';
import 'cubit/webview_cubit.dart';
import 'cubit/webview_state.dart';
import 'services/webview_offline_delegate.dart';
import 'services/webview_scripts.dart';
import 'services/webview_settings.dart';
import 'widgets/custom_bottom_nav.dart';
import 'widgets/webview_status_overlay.dart';
import 'widgets/webview_viewport.dart';

class MainWebViewScreen extends StatelessWidget {
  const MainWebViewScreen({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => WebViewCubit(),
    child: const _MainWebViewContent(),
  );
}

class _MainWebViewContent extends StatefulWidget {
  const _MainWebViewContent();
  @override
  State<_MainWebViewContent> createState() => _MainWebViewContentState();
}

class _MainWebViewContentState extends State<_MainWebViewContent> {
  InAppWebViewController? _c;
  late final WebviewOfflineDelegate _offlineDelegate;
  Timer? _notificationPromptTimer;

  @override
  void initState() {
    super.initState();
    _offlineDelegate = WebviewOfflineDelegate(
      cubit: context.read<WebViewCubit>(),
    )..start();
    OneSignalService.pendingUrl.addListener(_onPendingUrl);

    // Prompt for push permission ONLY after MainWebViewScreen is mounted and
    // active (never before runApp), guarded by SharedPreferences.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _notificationPromptTimer = NotificationPromptManager.instance
          .schedulePrompt();
    });
  }

  @override
  void dispose() {
    _notificationPromptTimer?.cancel();
    OneSignalService.pendingUrl.removeListener(_onPendingUrl);
    unawaited(_offlineDelegate.dispose());
    super.dispose();
  }

  void _onPendingUrl() {
    final controller = _c;
    if (controller == null) return;
    final target = OneSignalService.consumePendingUrl();
    final validated = OneSignalService.validateAllowedStoreUrl(target);
    if (validated == null) return;

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    unawaited(
      controller.loadUrl(
        urlRequest: URLRequest(
          url: WebUri(validated),
          cachePolicy: URLRequestCachePolicy.USE_PROTOCOL_CACHE_POLICY,
        ),
      ),
    );
  }

  Future<void> _refreshCanGoBack() async {
    if (!mounted) return;
    await WebviewSettings.syncCanGoBack(
      _c,
      context.read<WebViewCubit>().updateCanGoBack,
    );
  }

  Future<void> _goBack() async {
    if (_c == null) return;
    if (await _c!.canGoBack()) {
      await _c!.goBack();
    }
    await _refreshCanGoBack();
  }

  Future<void> _handleBack(bool didPop, dynamic _) async {
    if (didPop) return;
    final cubit = context.read<WebViewCubit>();
    final wasDrawerOpen = cubit.state.isDrawerOpen;
    if (_c != null) {
      dynamic closed;
      try {
        closed = await _c!.evaluateJavascript(
          source: WebviewScripts.closeDrawerIfOpenJs,
        );
      } catch (_) {
        closed = false;
      }
      final closedLiveDrawer =
          closed == true || closed?.toString() == 'true';
      if (closedLiveDrawer || wasDrawerOpen) {
        if (!closedLiveDrawer && wasDrawerOpen) {
          try {
            await _c!.evaluateJavascript(source: WebviewScripts.closeDrawerJs);
          } catch (_) {}
        }
        cubit.setDrawerOpen(false);
        return;
      }
    } else if (wasDrawerOpen) {
      cubit.setDrawerOpen(false);
      return;
    }
    if (await _c?.canGoBack() ?? false) {
      await _c?.goBack();
      await _refreshCanGoBack();
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WebViewCubit>();
    final isTablet = cubit.isTablet;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemUiOverlayStyle,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: _handleBack,
        child: Material(
          color: AppColors.creamBackground,
          child: Stack(
            children: [
              Scaffold(
                backgroundColor: AppColors.creamBackground,
                body: SafeArea(
                  bottom: false,
                  child: RepaintBoundary(
                    child: WebViewViewport(
                      key: const ValueKey('velina_stable_vp'),
                      cubit: cubit,
                      offlineDelegate: _offlineDelegate,
                      isTablet: isTablet,
                      onCreated: (c) {
                        _c = c;
                        _offlineDelegate.attachController(c, isTablet: isTablet);
                        _onPendingUrl();
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: BlocBuilder<WebViewCubit, WebViewState>(
                  buildWhen: (p, c) =>
                      p.isDrawerOpen != c.isDrawerOpen ||
                      p.isNavBarVisible != c.isNavBarVisible ||
                      p.hideBottomNavForPage != c.hideBottomNavForPage ||
                      p.currentTab != c.currentTab ||
                      p.isModalOpen != c.isModalOpen ||
                      p.cartCount != c.cartCount ||
                      p.barLanguage != c.barLanguage ||
                      p.canGoBack != c.canGoBack,
                  builder: (navContext, s) {
                    final isKeyboard =
                        MediaQuery.viewInsetsOf(navContext).bottom > 100;
                    final hide =
                        isKeyboard ||
                        s.hideBottomNavForPage ||
                        s.isModalOpen ||
                        s.isDrawerOpen ||
                        !s.isNavBarVisible;
                    return AnimatedSlide(
                      offset: hide ? const Offset(0, 1.5) : Offset.zero,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      child: AnimatedOpacity(
                        opacity: hide ? 0.0 : 1.0,
                        duration: const Duration(milliseconds: 200),
                        child: IgnorePointer(
                          ignoring: hide,
                          child: CustomBottomNav(
                            selectedIndex: s.currentTab,
                            onTabSelected: (i) async {
                              cubit.selectTab(i);
                              await WebviewSettings.handleTabAction(
                                _c,
                                i,
                                barLanguage: s.barLanguage,
                                currentUri: cubit.lastKnownUri,
                              );
                            },
                            barLanguage: s.barLanguage,
                            cartCount: s.cartCount,
                            showBack: s.canGoBack,
                            onBack: _goBack,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              WebviewStatusOverlay(
                onRetry: () => unawaited(_offlineDelegate.retry()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
