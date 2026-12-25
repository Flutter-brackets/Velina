import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/features/webview/services/webview_settings.dart';
import 'package:velina/features/webview/widgets/webview_popup_dialog.dart';

class _FakeInAppWebViewWidget extends PlatformInAppWebViewWidget {
  _FakeInAppWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      controller as T;

  @override
  void dispose() {}
}

class _FakeInAppWebViewPlatform extends InAppWebViewPlatform {
  PlatformInAppWebViewWidgetCreationParams? lastParams;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    lastParams = params;
    return _FakeInAppWebViewWidget(params);
  }
}

class _FakeWebViewController extends PlatformInAppWebViewController {
  _FakeWebViewController()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: 0),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WebviewPopupDialog OAuth configuration', () {
    late _FakeInAppWebViewPlatform fakePlatform;
    late int cookieFlushCalls;
    const cookieChannel = MethodChannel('com.velinaboutiquesa.app/cookies');

    setUp(() {
      fakePlatform = _FakeInAppWebViewPlatform();
      InAppWebViewPlatform.instance = fakePlatform;
      cookieFlushCalls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(cookieChannel, (call) async {
            if (call.method == 'flush') {
              cookieFlushCalls++;
              return true;
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(cookieChannel, null);
    });

    testWidgets(
      'passes ONLY windowId (no initialUrlRequest, no DomCleaner scripts, no shouldOverrideUrlLoading)',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: WebviewPopupDialog(windowId: 77, isTablet: false),
            ),
          ),
        );

        final params = fakePlatform.lastParams;
        expect(params, isNotNull);
        expect(params!.windowId, 77);
        expect(params.initialUrlRequest, isNull);
        expect(params.initialUserScripts, isNull);
        expect(params.shouldOverrideUrlLoading, isNull);
        expect(params.onCreateWindow, isNotNull);
        expect(params.onCloseWindow, isNotNull);

        final settings = params.initialSettings!;
        final parentSettings = WebviewSettings.build(isTablet: false);
        expect(settings.userAgent, parentSettings.userAgent);
        expect(settings.useShouldOverrideUrlLoading, isFalse);
        expect(settings.thirdPartyCookiesEnabled, isTrue);
        expect(settings.sharedCookiesEnabled, isTrue);
        expect(settings.domStorageEnabled, isTrue);
        expect(settings.supportMultipleWindows, isTrue);
        expect(settings.javaScriptCanOpenWindowsAutomatically, isTrue);
        expect(settings.requestedWithHeaderOriginAllowList, const <String>{});
        expect(settings.allowsLinkPreview, isFalse);
      },
    );

    testWidgets(
      'onCloseWindow guards against double-pop and returns script-closed result once',
      (tester) async {
        PopupCloseResult? closedResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    closedResult = await showDialog<PopupCloseResult>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const WebviewPopupDialog(
                        windowId: 99,
                        isTablet: false,
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(WebviewPopupDialog), findsOneWidget);

        final params = fakePlatform.lastParams!;
        final fakeController = InAppWebViewController.fromPlatform(
          platform: _FakeWebViewController(),
        );

        // Simulate Google Sign-In visit followed by duplicate onCloseWindow signals.
        params.onLoadStart?.call(
          fakeController,
          WebUri('https://accounts.google.com/o/oauth2/v2/auth'),
        );
        params.onCloseWindow?.call(fakeController);
        params.onCloseWindow?.call(fakeController);
        await tester.pumpAndSettle();

        expect(find.byType(WebviewPopupDialog), findsNothing);
        expect(closedResult, isNotNull);
        expect(closedResult!.visitedAuthFlow, isTrue);
        expect(closedResult!.closedByScript, isTrue);
        expect(closedResult!.completedStoreUrl, isNull);
        expect(cookieFlushCalls, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'safety net closes popup with completedStoreUrl when OAuth redirects directly to storefront',
      (tester) async {
        PopupCloseResult? closedResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    closedResult = await showDialog<PopupCloseResult>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const WebviewPopupDialog(
                        windowId: 101,
                        isTablet: false,
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final params = fakePlatform.lastParams!;
        final fakeController = InAppWebViewController.fromPlatform(
          platform: _FakeWebViewController(),
        );

        // First visits Google OAuth, then lands directly on completed storefront /ar/profile.
        params.onLoadStart?.call(
          fakeController,
          WebUri('https://accounts.google.com/o/oauth2/v2/auth'),
        );
        params.onLoadStop?.call(
          fakeController,
          WebUri('https://velinaboutiquesa.com/ar/profile'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WebviewPopupDialog), findsNothing);
        expect(closedResult, isNotNull);
        expect(closedResult!.visitedAuthFlow, isTrue);
        expect(
          closedResult!.completedStoreUrl?.toString(),
          'https://velinaboutiquesa.com/ar/profile',
        );
        expect(cookieFlushCalls, greaterThanOrEqualTo(1));
      },
    );
  });

  group('WebviewPopupDialog URI classification', () {
    test('does not treat OAuth or Salla callback URLs as completed storefront URLs', () {
      for (final raw in [
        'https://accounts.google.com/o/oauth2/v2/auth',
        'https://accounts.salla.com/oauth/google/callback?code=abc',
        'https://velinaboutiquesa.com/auth/google/callback?code=abc',
        'https://velinaboutiquesa.com/ar/oauth/callback',
        'https://velinaboutiquesa.com/ar/login',
        'https://velinaboutiquesa.com/social/google',
      ]) {
        final uri = Uri.parse(raw);
        expect(
          WebviewPopupDialog.isAuthOrCallbackUri(uri),
          isTrue,
          reason: 'Expected auth/callback URI for $raw',
        );
        expect(
          WebviewPopupDialog.isCompletedStorefrontUri(uri),
          isFalse,
          reason: 'Must not close early on $raw',
        );
      }
    });

    test('recognizes completed storefront destinations for OAuth safety net', () {
      for (final raw in [
        'https://velinaboutiquesa.com/',
        'https://velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com/en',
        'https://velinaboutiquesa.com/ar/profile',
        'https://velinaboutiquesa.com/ar/orders',
        'https://velinaboutiquesa.com/ar/cart',
      ]) {
        final uri = Uri.parse(raw);
        expect(
          WebviewPopupDialog.isCompletedStorefrontUri(uri),
          isTrue,
          reason: 'Expected completed storefront URI for $raw',
        );
      }
    });
  });
}
