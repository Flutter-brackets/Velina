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
