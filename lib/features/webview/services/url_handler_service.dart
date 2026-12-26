import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_urls.dart';

class UrlHandlerService {
  const UrlHandlerService._();

  static Future<bool> launchExternalUri(Uri uri) async {
    try {
      final launchableUri = Uri.parse(uri.toString());
      if (await canLaunchUrl(launchableUri)) {
        return await launchUrl(
          launchableUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      // Prevent WebView crash on unhandled intent/scheme.
    }
    return false;
  }

  /// Returns `true` when [navigationAction] is a forward main-frame navigation
  /// to a Velina product URL (`/p<digits>`) that should open in the dedicated
  /// keep-alive `ProductWebViewScreen` instead of replacing the main WebView.
  static bool shouldOpenInProductScreen(NavigationAction navigationAction) {
    final uri = navigationAction.request.url;
    if (uri == null) return false;
    if (navigationAction.isForMainFrame == false) return false;

    final navType = navigationAction.navigationType;
    if (navType == NavigationType.RELOAD ||
        navType == NavigationType.BACK_FORWARD) {
      return false;
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return false;
    if (!AppUrls.isStoreHost(uri.host)) return false;

    return AppUrls.isProductUri(uri);
  }

  /// Returns `true` when [uri] points to Velina's storefront Home (`/`, `/ar`,
  /// `/en` with no query parameters), used by `ProductWebViewScreen` to pop
  /// cleanly back to the underlying main WebView when the user taps the logo.
  static bool isStoreHomeUri(Uri? uri) {
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return false;
    if (!AppUrls.isStoreHost(uri.host)) return false;
    if (uri.query.isNotEmpty) return false;

    final normalizedPath = uri.path.toLowerCase().replaceAll(
      RegExp(r'/+$'),
      '',
    );
    return normalizedPath.isEmpty ||
        normalizedPath == '/ar' ||
        normalizedPath == '/en';
  }

  static Future<NavigationActionPolicy> handleUrl(
    NavigationAction navigationAction,
  ) async {
    final uri = navigationAction.request.url;
    if (uri == null) return NavigationActionPolicy.ALLOW;

    if (AppUrls.isExternalSchemeOrWhatsApp(uri)) {
      await launchExternalUri(uri);
      return NavigationActionPolicy.CANCEL;
    }

    if (uri.scheme == 'about' ||
        uri.scheme == 'data' ||
        uri.scheme == 'blob' ||
        AppUrls.isAllowedInAppHost(uri.host)) {
      return NavigationActionPolicy.ALLOW;
    }

    return NavigationActionPolicy.ALLOW;
  }
}
