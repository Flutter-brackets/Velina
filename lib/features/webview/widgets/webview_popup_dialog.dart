import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_urls.dart';
import '../../../core/responsive/responsive.dart';
import '../services/url_handler_service.dart';
import '../services/webview_settings.dart';

/// Result reported to the parent [WebViewViewport] when [WebviewPopupDialog] closes.
class PopupCloseResult {
  final bool visitedAuthFlow;
  final bool closedByScript;
  final WebUri? completedStoreUrl;

  const PopupCloseResult({
    required this.visitedAuthFlow,
    required this.closedByScript,
    this.completedStoreUrl,
  });
}

/// Modal child [InAppWebView] dialog used for OAuth / Salla sign-in and 3DS
/// popups created via `onCreateWindow` (`windowId`).
///
/// Strictly preserves `window.opener` and native `WebViewTransport` by:
/// - passing ONLY `windowId` (never `initialUrlRequest`),
/// - omitting storefront `initialUserScripts` (`DomCleanerScript`), and
/// - never intercepting HTTP/HTTPS navigations (`useShouldOverrideUrlLoading: false`).
class WebviewPopupDialog extends StatefulWidget {
  final int windowId;
  final bool isTablet;

  const WebviewPopupDialog({
    super.key,
    required this.windowId,
    required this.isTablet,
  });

  /// Returns `true` when [uri] is an OAuth provider, Salla Accounts host, or
  /// mid-handoff auth/callback path that must NOT trigger early popup closure.
  static bool isAuthOrCallbackUri(Uri? uri) {
    if (uri == null) return false;
    if (AppUrls.isAuthPopupUri(uri)) return true;
    final host = uri.host.toLowerCase();
    if (host.contains('accounts.salla.com') ||
        host.contains('accounts.google.com') ||
        host.contains('appleid.apple.com')) {
      return true;
    }
    final path = uri.path.toLowerCase();
    return path == '/login' ||
        path.startsWith('/ar/login') ||
        path.startsWith('/en/login') ||
        path.contains('/oauth') ||
        path.contains('/auth') ||
        path.contains('/callback') ||
        path.contains('/social/') ||
        path.contains('/sso') ||
        path.contains('/signin');
  }

  /// Returns `true` when [uri] is a completed storefront destination on
  /// `velinaboutiquesa.com` (NOT an auth/oauth/login/callback handoff URL).
  static bool isCompletedStorefrontUri(Uri? uri) {
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    if (!AppUrls.isStoreHost(uri.host)) return false;
    return !isAuthOrCallbackUri(uri);
  }

  /// Returns `true` when [uri] looks like a Salla OAuth callback page where
  /// inspecting `window.opener` is useful in debug diagnostics.
  static bool isSallaCallbackUri(Uri? uri) {
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    return (host.contains('salla.com') || AppUrls.isStoreHost(host)) &&
        (path.contains('callback') ||
            path.contains('oauth') ||
            path.contains('social') ||
            path.contains('auth'));
  }

  @override
  State<WebviewPopupDialog> createState() => _WebviewPopupDialogState();
}

class _WebviewPopupDialogState extends State<WebviewPopupDialog> {
  final ValueNotifier<double> _progress = ValueNotifier<double>(0.15);
  bool _isClosing = false;
  bool _visitedAuthFlow = false;

  void _closeSafely({
    bool closedByScript = false,
    WebUri? completedStoreUrl,
  }) {
    if (_isClosing || !mounted) return;
    _isClosing = true;

    unawaited(WebviewSettings.flushCookies());
    Navigator.of(context).pop(
      PopupCloseResult(
        visitedAuthFlow: _visitedAuthFlow,
        closedByScript: closedByScript,
        completedStoreUrl: completedStoreUrl,
      ),
    );
  }

  Future<bool?> _handleNestedCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction createWindowAction,
  ) async {
    final uri = createWindowAction.request.url;
    if (uri != null && AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await UrlHandlerService.launchExternalUri(uri);
      return false;
    }

    if (!mounted) return false;
    if (kDebugMode) {
      debugPrint(
        '[OAuth Popup] nested onCreateWindow: windowId=${createWindowAction.windowId} url=$uri',
      );
    }

    unawaited(
      showDialog<PopupCloseResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WebviewPopupDialog(
          windowId: createWindowAction.windowId,
          isTablet: widget.isTablet,
        ),
      ),
    );
    return true;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        const _PopupHeaderBar(),
        ValueListenableBuilder<double>(
          valueListenable: _progress,
          builder: (_, value, _) {
            if (value >= 1.0 || value <= 0.0) {
              return const SizedBox.shrink();
            }
            return LinearProgressIndicator(
              value: value,
              minHeight: 2.0,
              backgroundColor: Colors.transparent,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.warmMocha,
              ),
            );
          },
        ),
        Expanded(
          child: InAppWebView(
            // Strictly pass windowId ONLY (never initialUrlRequest or
            // storefront initialUserScripts) to preserve window.opener
            // and native WebViewTransport.
            windowId: widget.windowId,
            initialSettings: WebviewSettings.buildPopupSettings(
              isTablet: widget.isTablet,
            ),
            onCreateWindow: _handleNestedCreateWindow,
            onLoadStart: (_, uri) {
              if (kDebugMode) {
                debugPrint('[OAuth Popup] onLoadStart: $uri');
              }
              if (WebviewPopupDialog.isAuthOrCallbackUri(uri)) {
                _visitedAuthFlow = true;
              }
            },
            onProgressChanged: (_, p) {
              _progress.value = p >= 100
                  ? 1.0
                  : (p / 100.0).clamp(0.1, 0.95);
            },
            onLoadStop: (controller, uri) async {
              if (kDebugMode) {
                debugPrint('[OAuth Popup] onLoadStop: $uri');
              }
              if (WebviewPopupDialog.isAuthOrCallbackUri(uri)) {
                _visitedAuthFlow = true;
              }

              // Persist cross-site cookies immediately after callback loads.
              await WebviewSettings.flushCookies();
              if (!mounted || _isClosing) return;

              if (kDebugMode &&
                  WebviewPopupDialog.isSallaCallbackUri(uri)) {
                try {
                  final hasOpener = await controller.evaluateJavascript(
                    source: 'Boolean(window.opener)',
                  );
                  debugPrint('[OAuth Popup] hasOpener: $hasOpener');
                } catch (_) {}
              }

              // Safety net: if Salla redirected the popup directly to a
              // completed storefront page after OAuth (rather than closing
              // via window.close()), flush cookies, close the popup, and
              // hand the destination back to the parent WebView.
              if (_visitedAuthFlow &&
                  WebviewPopupDialog.isCompletedStorefrontUri(uri)) {
                _closeSafely(completedStoreUrl: uri);
              }
            },
            onConsoleMessage: kDebugMode
                ? (_, consoleMessage) {
                    debugPrint(
                      '[OAuth Popup] onConsoleMessage: [${consoleMessage.messageLevel}] ${consoleMessage.message}',
                    );
                  }
                : null,
            onReceivedError: kDebugMode
                ? (_, request, error) {
                    debugPrint(
                      '[OAuth Popup] onReceivedError: ${request.url} -> ${error.type} (${error.description})',
                    );
                  }
                : null,
            onReceivedHttpError: kDebugMode
                ? (_, request, errorResponse) {
                    debugPrint(
                      '[OAuth Popup] onReceivedHttpError: ${request.url} -> ${errorResponse.statusCode} ${errorResponse.reasonPhrase}',
                    );
                  }
                : null,
            onCloseWindow: (_) {
              if (kDebugMode) {
                debugPrint('[OAuth Popup] onCloseWindow fired');
              }
              _closeSafely(closedByScript: true);
            },
            onRenderProcessGone: (_, _) => _closeSafely(),
            onWebContentProcessDidTerminate: (_) => _closeSafely(),
          ),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _closeSafely();
        }
      },
      child: _ResponsivePopupShell(
        isTablet: widget.isTablet,
        child: content,
      ),
    );
  }
}

class _PopupHeaderBar extends StatelessWidget {
  const _PopupHeaderBar();

  @override
  Widget build(BuildContext context) {
    final compactScaler = context.compactTextScaler;
    final state = context.findAncestorStateOfType<_WebviewPopupDialogState>();

    return Container(
      height: 44.0,
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      decoration: const BoxDecoration(
        color: AppColors.creamBackground,
        border: Border(
          bottom: BorderSide(color: AppColors.softSand, width: 1.0),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 16.0,
            color: AppColors.warmMocha,
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: Text(
              'Velina',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textScaler: compactScaler,
              style: const TextStyle(
                color: AppColors.deepEspresso,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.close_rounded,
              size: 20.0,
              color: AppColors.deepEspresso,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: 32.0,
              minHeight: 32.0,
            ),
            onPressed: state?._closeSafely,
          ),
        ],
      ),
    );
  }
}

/// Outer responsive dialog/sheet container isolated from [_WebviewPopupDialogState]
/// so MediaQuery size/padding changes on rotation never rebuild the inner [InAppWebView].
class _ResponsivePopupShell extends StatelessWidget {
  final bool isTablet;
  final Widget child;

  const _ResponsivePopupShell({
    required this.isTablet,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final viewPadding = MediaQuery.paddingOf(context);
    final useTabletDialog = isTablet || r.isTablet;

    if (useTabletDialog) {
      final maxW = (r.width - viewPadding.horizontal - 48.0)
          .clamp(280.0, 520.0)
          .toDouble();
      final maxH = (r.height - viewPadding.vertical - 48.0)
          .clamp(320.0, 740.0)
          .toDouble();

      return Dialog(
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24.0,
          vertical: 24.0,
        ),
        backgroundColor: AppColors.creamBackground,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
          child: child,
        ),
      );
    }

    return Dialog(
      insetPadding: EdgeInsets.zero,
      backgroundColor: Colors.transparent,
      elevation: 0.0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 12.0),
          child: SizedBox.expand(
            child: Material(
              color: AppColors.creamBackground,
              clipBehavior: Clip.antiAlias,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(20.0),
                ),
              ),
              child: SafeArea(top: false, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
