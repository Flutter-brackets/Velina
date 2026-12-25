/// Salla store endpoints and host allowlists for VELINA.
class AppUrls {
  const AppUrls._();

  static const String storeHost = 'velinaboutiquesa.com';
  static const String baseUrl = 'https://velinaboutiquesa.com/ar';
  static const String offersUrl = 'https://velinaboutiquesa.com/ar/offers';
  static const String cartUrl = 'https://velinaboutiquesa.com/ar/cart';
  static const String profileUrl = 'https://velinaboutiquesa.com/ar/profile';

  static final RegExp _productPathRegex = RegExp(
    r'/p\d+($|[/?#])',
    caseSensitive: false,
  );

  /// Hosts permitted to load inside the in-app WebView (storefront, Salla
  /// accounts/CDN/checkout, and Saudi payment/3DS gateways).
  static const List<String> allowedInAppHosts = [
    'velinaboutiquesa.com',
    'accounts.salla.com',
    'salla.com',
    'salla.sa',
    'salla.dev',
    'salla.cloud',
    'tap.company',
    'moyasar.com',
    'hyperpay.com',
    'paytabs.com',
    'tabby.ai',
    'tamara.co',
    'stcpay.com.sa',
    'urpay.com.sa',
    'mada.com.sa',
    'checkout.com',
    'stripe.com',
    'payfort.com',
    'amazon.sa',
    'accounts.google.com',
    'apis.google.com',
    'oauth2.googleapis.com',
    'appleid.apple.com',
  ];

  /// Hosts that belong to OAuth / Salla sign-in popups.
  static const List<String> authPopupHosts = [
    'accounts.salla.com',
    'accounts.google.com',
    'apis.google.com',
    'oauth2.googleapis.com',
    'appleid.apple.com',
    'login.microsoftonline.com',
  ];

  static const List<String> externalSchemes = [
    'tel',
    'mailto',
    'sms',
    'whatsapp',
    'intent',
  ];

  static bool _matchesHost(String host, String domain) {
    final normalized = host.toLowerCase();
    return normalized == domain || normalized.endsWith('.$domain');
  }

  static bool isStoreHost(String host) => _matchesHost(host, storeHost);

  static bool isProductUri(Uri? uri) {
    if (uri == null) return false;
    return _productPathRegex.hasMatch(uri.path);
  }

  static bool isCheckoutUri(Uri? uri) {
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    return path.contains('/checkout') ||
        path.contains('/payment') ||
        host.contains('checkout') ||
        host.contains('payment');
  }

  static bool isSallaHost(String host) =>
      _matchesHost(host, 'salla.sa') ||
      _matchesHost(host, 'salla.com') ||
      _matchesHost(host, 'salla.dev') ||
      _matchesHost(host, 'salla.cloud');

  static bool isAllowedInAppHost(String host) {
    if (host.isEmpty) return false;
    return allowedInAppHosts.any((domain) => _matchesHost(host, domain));
  }

  static bool isAuthPopupUri(Uri? uri) {
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    if (authPopupHosts.any((domain) => _matchesHost(host, domain))) {
      return true;
    }
    final path = uri.path.toLowerCase();
    return path.contains('/oauth') ||
        path == '/auth' ||
        path.contains('/auth/') ||
        path.contains('/callback') ||
        path.contains('/social/') ||
        path.contains('/signin') ||
        path.contains('/sso') ||
        path.contains('/login/');
  }

  static bool isExternalSchemeOrWhatsApp(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final isWhatsAppWeb =
        _matchesHost(host, 'wa.me') || _matchesHost(host, 'whatsapp.com');
    final isCustomScheme =
        externalSchemes.contains(scheme) ||
        !const ['http', 'https', 'about', 'data', 'blob'].contains(scheme);
    return isCustomScheme || isWhatsAppWeb;
  }
}
