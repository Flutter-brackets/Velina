import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/features/webview/cubit/webview_cubit.dart';
import 'package:velina/features/webview/product_webview_screen.dart';
import 'package:velina/features/webview/services/url_handler_service.dart';
import 'package:velina/features/webview/services/webview_offline_delegate.dart';
import 'package:velina/features/webview/services/webview_scripts.dart';
import 'package:velina/features/webview/services/webview_settings.dart';
import 'package:velina/features/webview/widgets/custom_bottom_nav.dart';
import 'package:velina/features/webview/widgets/webview_viewport.dart';

class _RecordingWebViewController extends PlatformInAppWebViewController {
  _RecordingWebViewController(int id)
    : super.implementation(PlatformInAppWebViewControllerCreationParams(id: id));

  final List<String> evaluatedScripts = [];
  int reloadCalls = 0;
  int loadUrlCalls = 0;
  bool canGoBackResult = false;
  int goBackCalls = 0;

  @override
  void addJavaScriptHandler({
    required String handlerName,
    required JavaScriptHandlerCallback callback,
  }) {}

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    evaluatedScripts.add(source);
    return 4;
  }

  @override
  Future<void> reload() async {
    reloadCalls++;
  }

  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    // ignore: deprecated_member_use
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    loadUrlCalls++;
  }

  @override
  Future<bool> canGoBack() async => canGoBackResult;

  @override
  Future<void> goBack() async {
    goBackCalls++;
  }
}

class _RecordingWebViewWidget extends PlatformInAppWebViewWidget {
  final _RecordingWebViewController fakeController;

  _RecordingWebViewWidget(super.params, this.fakeController)
    : super.implementation() {
    final controller = InAppWebViewController.fromPlatform(
      platform: fakeController,
    );
    Future<void>.microtask(() {
      params.onWebViewCreated?.call(controller);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      controller as T;

  @override
  void dispose() {}
}

class _RecordingWebViewPlatform extends InAppWebViewPlatform {
  final List<PlatformInAppWebViewWidgetCreationParams> createdParams = [];
  final List<_RecordingWebViewController> controllers = [];

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    final controller = _RecordingWebViewController(createdParams.length);
    createdParams.add(params);
    controllers.add(controller);
    return _RecordingWebViewWidget(params, controller);
  }
}

NavigationAction _navAction(
  String url, {
  bool isForMainFrame = true,
  NavigationType? navigationType,
}) {
  return NavigationAction(
    request: URLRequest(url: WebUri(url)),
    isForMainFrame: isForMainFrame,
    navigationType: navigationType ?? NavigationType.LINK_ACTIVATED,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('UrlHandlerService product & home routing classifiers', () {
    test('routes main-frame Velina product URLs (/p<digits>) to ProductWebViewScreen', () {
      for (final url in const [
        'https://velinaboutiquesa.com/ar/velina-bag/p12345',
        'https://velinaboutiquesa.com/en/luxury-watch/p99881?variant=gold',
        'https://www.velinaboutiquesa.com/ar/p42',
        'https://velinaboutiquesa.com/ar/item/p100#details',
      ]) {
        expect(
          UrlHandlerService.shouldOpenInProductScreen(_navAction(url)),
          isTrue,
          reason: 'Expected product screen route for $url',
        );
      }
    });

    test('keeps non-product, external, subframe, reload, and back/forward URLs in main WebView', () {
      for (final url in const [
        'https://velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com/ar/categories',
        'https://velinaboutiquesa.com/ar/cart',
        'https://velinaboutiquesa.com/ar/profile',
        'https://velinaboutiquesa.com/ar/offers',
        'https://velinaboutiquesa.com/ar/products',
        'https://other-store.com/ar/item/p12345',
      ]) {
        expect(
          UrlHandlerService.shouldOpenInProductScreen(_navAction(url)),
          isFalse,
          reason: 'Must not open ProductWebViewScreen for $url',
        );
      }

      const productUrl = 'https://velinaboutiquesa.com/ar/bag/p12345';
      expect(
        UrlHandlerService.shouldOpenInProductScreen(
          _navAction(productUrl, isForMainFrame: false),
        ),
        isFalse,
      );
      expect(
        UrlHandlerService.shouldOpenInProductScreen(
          _navAction(productUrl, navigationType: NavigationType.RELOAD),
        ),
        isFalse,
      );
      expect(
        UrlHandlerService.shouldOpenInProductScreen(
          _navAction(productUrl, navigationType: NavigationType.BACK_FORWARD),
        ),
        isFalse,
      );
    });

    test('identifies storefront Home URLs cleanly for ProductWebViewScreen logo handoff', () {
      for (final url in const [
        'https://velinaboutiquesa.com/',
        'https://velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com/ar/',
        'https://velinaboutiquesa.com/en',
      ]) {
        expect(UrlHandlerService.isStoreHomeUri(Uri.parse(url)), isTrue);
      }

      for (final url in const [
        'https://velinaboutiquesa.com/ar/cart',
        'https://velinaboutiquesa.com/ar/bag/p12345',
        'https://velinaboutiquesa.com/ar?q=watch',
        'https://accounts.salla.com/ar',
      ]) {
        expect(UrlHandlerService.isStoreHomeUri(Uri.parse(url)), isFalse);
      }
    });
  });

  group('Keep-alive ProductWebViewScreen handoff & silent cart sync', () {
    testWidgets(
      'pushes ProductWebViewScreen on product tap, keeps single extra WebView cap, pops on Home without reloading main WebView, and refreshes cart silently',
      (tester) async {
        final platform = _RecordingWebViewPlatform();
        InAppWebViewPlatform.instance = platform;

        final cubit = WebViewCubit(isTablet: false);
        final delegate = WebviewOfflineDelegate(cubit: cubit);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WebViewViewport(
                key: const ValueKey('velina_stable_vp'),
                cubit: cubit,
                offlineDelegate: delegate,
                isTablet: false,
                onCreated: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(platform.createdParams.length, 1);

        final mainParams = platform.createdParams.first;
        final mainController = InAppWebViewController.fromPlatform(
          platform: platform.controllers.first,
        );

        // 1. Non-product URL stays in the main WebView.
        final categoryPolicy = await mainParams.shouldOverrideUrlLoading!(
          mainController,
          _navAction('https://velinaboutiquesa.com/ar/categories'),
        );
        expect(categoryPolicy, NavigationActionPolicy.ALLOW);
        await tester.pumpAndSettle();
        expect(find.byType(ProductWebViewScreen), findsNothing);
        expect(platform.createdParams.length, 1);

        // 2. Product URL cancels main WebView navigation and pushes ProductWebViewScreen.
        final productPolicy = await mainParams.shouldOverrideUrlLoading!(
          mainController,
          _navAction('https://velinaboutiquesa.com/ar/velina-bag/p556677'),
        );
        expect(productPolicy, NavigationActionPolicy.CANCEL);
        await tester.pumpAndSettle();

        expect(find.byType(ProductWebViewScreen), findsOneWidget);
        expect(find.byType(CustomBottomNav), findsNothing);
        expect(platform.createdParams.length, 2);

        final productParams = platform.createdParams[1];
        final productController = InAppWebViewController.fromPlatform(
          platform: platform.controllers[1],
        );

        // Verify exact settings & script parity on ProductWebViewScreen.
        expect(
          productParams.initialUrlRequest?.url?.toString(),
          'https://velinaboutiquesa.com/ar/velina-bag/p556677',
        );
        expect(productParams.initialSettings?.allowsLinkPreview, isFalse);
        expect(
          productParams.initialSettings?.cacheMode,
          CacheMode.LOAD_DEFAULT,
        );
        expect(productParams.initialSettings?.sharedCookiesEnabled, isTrue);
        expect(productParams.initialSettings?.thirdPartyCookiesEnabled, isTrue);
        expect(
          productParams.initialSettings?.userAgent,
          WebviewSettings.build(isTablet: false).userAgent,
        );
        expect(
          productParams.initialUserScripts?.length,
          WebviewScripts.initialUserScripts.length,
        );
        expect(productParams.onCreateWindow, isNotNull);
        expect(productParams.onRenderProcessGone, isNotNull);
        expect(productParams.onWebContentProcessDidTerminate, isNotNull);

        // 3. Single extra WebView cap: related products & /cart navigate inside ProductWebViewScreen.
        final relatedPolicy = await productParams.shouldOverrideUrlLoading!(
          productController,
          _navAction('https://velinaboutiquesa.com/ar/other-bag/p889900'),
        );
        expect(relatedPolicy, NavigationActionPolicy.ALLOW);
        final cartPolicy = await productParams.shouldOverrideUrlLoading!(
          productController,
          _navAction('https://velinaboutiquesa.com/ar/cart'),
        );
        expect(cartPolicy, NavigationActionPolicy.ALLOW);
        await tester.pump();
        expect(platform.createdParams.length, 2);

        // 4. Tapping store Home pops cleanly back to the untouched main WebView.
        final homePolicy = await productParams.shouldOverrideUrlLoading!(
          productController,
          _navAction('https://velinaboutiquesa.com/ar'),
        );
        expect(homePolicy, NavigationActionPolicy.CANCEL);
        await tester.pumpAndSettle();

        expect(find.byType(ProductWebViewScreen), findsNothing);
        // Main WebView was NEVER recreated or reloaded!
        expect(platform.createdParams.length, 2);
        expect(platform.controllers.first.reloadCalls, 0);
        expect(platform.controllers.first.loadUrlCalls, 0);

        // Silent cart refresh JS ran on main WebView and updated cubit cartCount.
        expect(
          platform.controllers.first.evaluatedScripts.any(
            (s) => s.contains('salla.cart.details'),
          ),
          isTrue,
        );
        expect(cubit.state.cartCount, 4);

        // Clean teardown before Flutter test timer invariant check.
        await tester.pumpWidget(const SizedBox.shrink());
        await delegate.dispose();
        await cubit.close();
      },
    );
  });
}
