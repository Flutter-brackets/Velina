import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../constants/app_urls.dart';

/// Code-only OneSignal v5 Push Notification service for Velina Boutique.
///
/// Guarantees:
/// - Non-blocking initialization during startup (never prompts before `runApp()`).
/// - Foreground top drop-down banners on both iOS and Android via
///   `addForegroundWillDisplayListener` -> `event.notification.display()`.
/// - Reliable iOS APNs token opt-in via `addPermissionObserver`.
/// - Safe storefront-only deep linking across foreground, background, and
///   terminated cold-start launches.
class OneSignalService {
  const OneSignalService._();

  /// Live OneSignal App ID for Velina Boutique.
  static const String appId = '2a0f6f0e-ec21-4739-b861-095f4f8a6e68';

  /// Code-managed Android high-importance channel ID (must match
  /// `NotificationChannelHelper.kt` and `NotificationServiceExtension.kt`).
  static const String androidChannelId = 'velina_high_importance';

  /// Queued validated deep-link URL waiting for the active WebView controller.
  static final ValueNotifier<String?> pendingUrl = ValueNotifier<String?>(null);

  static bool _initialized = false;

  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initializes OneSignal without blocking startup and registers foreground
  /// banner display, permission lifecycle, and deep-link click listeners.
  static void initialize() {
    if (_initialized || !isSupportedPlatform) return;
    _initialized = true;

    try {
      if (kDebugMode) {
        OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
      }

      OneSignal.initialize(appId);

      // Always display incoming notifications as visible top drop-down banners
      // with sound/vibration even while the shopper is actively inside Velina.
      OneSignal.Notifications.addForegroundWillDisplayListener(
        (OSNotificationWillDisplayEvent event) {
          event.notification.display();
        },
      );

      // Automatically opt into push subscription whenever OS permission is
      // granted so iOS reliably registers its APNs device token.
      OneSignal.Notifications.addPermissionObserver((bool granted) {
        if (granted) {
          unawaited(OneSignal.User.pushSubscription.optIn());
        }
      });

      // Handle notification taps across foreground, background, and cold start.
      OneSignal.Notifications.addClickListener((OSNotificationClickEvent event) {
        handleNotificationPayload(
          launchUrl: event.notification.launchUrl,
          additionalData: event.notification.additionalData,
        );
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[OneSignalService] initialize skipped: $e');
      }
    }
  }

  /// Extracts and validates the first allowed Velina storefront URL from
  /// `launchUrl` or `additionalData` (`url`, `launchUrl`, `link`).
  static String? extractDeepLinkUrl({
    String? launchUrl,
    Map<String, dynamic>? additionalData,
  }) {
    final candidates = <Object?>[
      launchUrl,
      additionalData?['url'],
      additionalData?['launchUrl'],
      additionalData?['link'],
    ];

    for (final raw in candidates) {
      if (raw == null) continue;
      final validated = validateAllowedStoreUrl(raw.toString());
      if (validated != null) return validated;
    }
    return null;
  }

  /// Validates that [rawUrl] is an HTTP(S) URL belonging strictly to Velina's
  /// storefront host (`velinaboutiquesa.com`), rejecting external domains,
  /// non-HTTP schemes, and userinfo spoofing. Upgrades `http` to `https`.
  static String? validateAllowedStoreUrl(String? rawUrl) {
    if (rawUrl == null) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return null;

    // Reject credential-spoofed URLs like https://velinaboutiquesa.com@evil.com.
    if (uri.userInfo.isNotEmpty) return null;

    if (!AppUrls.isStoreHost(uri.host)) return null;

    return scheme == 'http'
        ? uri.replace(scheme: 'https').toString()
        : uri.toString();
  }

  /// Queues a validated deep-link URL from a tapped notification payload.
  /// Returns `true` if a valid Velina storefront URL was queued.
  static bool handleNotificationPayload({
    String? launchUrl,
    Map<String, dynamic>? additionalData,
  }) {
    final target = extractDeepLinkUrl(
      launchUrl: launchUrl,
      additionalData: additionalData,
    );
    if (target == null) return false;

    // Ensure listeners fire even if the exact same deep-link URL is tapped again.
    if (pendingUrl.value == target) {
      pendingUrl.value = null;
    }
    pendingUrl.value = target;
    return true;
  }

  /// Returns and clears the queued deep-link URL once the WebView is ready.
  static String? consumePendingUrl() {
    final target = pendingUrl.value;
    if (target != null) {
      pendingUrl.value = null;
    }
    return target;
  }

  static void clearPendingUrl() {
    pendingUrl.value = null;
  }

  @visibleForTesting
  static void resetForTesting() {
    _initialized = false;
    pendingUrl.value = null;
  }
}
