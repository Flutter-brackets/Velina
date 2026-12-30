<div align="center">

# VELINA

**Official cross-platform Flutter mobile shopping application for Velina Boutique.**

[![Flutter](https://img.shields.io/badge/Flutter-Cross--Platform-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%5E3.12.2-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![BLoC](https://img.shields.io/badge/State-BLoC%20%2F%20Cubit-00B4AB?style=flat-square)](https://bloclibrary.dev)
[![InAppWebView](https://img.shields.io/badge/WebView-flutter__inappwebview%206-1E1916?style=flat-square)](https://inappwebview.dev)
[![OneSignal](https://img.shields.io/badge/Push-OneSignal%20v5-E54B4D?style=flat-square&logo=onesignal&logoColor=white)](https://onesignal.com)
[![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20Android-8B725A?style=flat-square)](#overview)

[![Download on the App Store](https://img.shields.io/badge/App%20Store-Available%20Now-000000?style=for-the-badge&logo=apple&logoColor=white)](https://apps.apple.com/us/app/velina/id6836986780)

</div>

---

## Overview

Velina is the official cross-platform mobile shopping application for [Velina Boutique](https://velinaboutiquesa.com), engineered with Flutter to deliver a fast, native-feeling Arabic RTL shopping experience on iOS and Android with bilingual Arabic/English support, dynamic caching, connectivity resilience, and real-time push notifications.

| Aspect | Details |
| :--- | :--- |
| **Storefront** | [velinaboutiquesa.com](https://velinaboutiquesa.com) (Salla platform) |
| **Platform Support** | iOS and Android (phones and tablets/iPads in portrait and landscape) |
| **Store Availability** | iOS: Live on the [Apple App Store](https://apps.apple.com/us/app/velina/id6836986780) / Android: Under review on Google Play |
| **State Management** | `flutter_bloc` (`WebViewCubit` + `Equatable` immutable `WebViewState`) |
| **Localization & Typography** | Arabic RTL default (`ar`) with English (`en`) support and locally bundled `IBMPlexSansArabic` font |
| **Automated Test Suite** | 78 passing unit and widget tests across 12 test files (`flutter test`) |

---

## Features

- **High-Performance Hybrid WebView Engine**:
  - Background pre-warming during splash via `HeadlessInAppWebView` (`WebviewPrewarmer`) so the storefront attaches to an already-loading native WebView.
  - Keep-alive `ProductWebViewScreen` for product URLs (`/p<digits>`), keeping the main storefront WebView intact in memory for instant back navigation with preserved scroll position and silent cart badge sync on return.
  - Dynamic Android caching (`CacheMode.LOAD_DEFAULT` online, switching automatically to `CacheMode.LOAD_CACHE_ELSE_NETWORK` only while offline), Android hybrid composition (`useHybridComposition: true`), hardware acceleration, offscreen pre-rasterization, and safe renderer-crash recovery (`onRenderProcessGone` on Android and `onWebContentProcessDidTerminate` on iOS).
  - Document-start CDN `preconnect` hints, Chromium Speculation Rules (`eagerness: moderate`), WebKit/iOS touch-intent `<link rel="prefetch">`, iOS link-preview crash protection (`allowsLinkPreview: false`), and host-scoped DOM/CSS cleanup (`DomCleanerCss` and `DomCleanerScript`).
  - Dedicated modal child WebView (`WebviewPopupDialog`) bound to `windowId` with a linear loading indicator and Android cookie flushing (`MethodChannel`) for OAuth and 3DS payment popups without breaking `window.opener`.
- **Connectivity Monitoring & Offline Recovery**:
  - `ConnectivityGuard` combines `connectivity_plus` with a 1500ms debounce window and a lightweight TCP port 443 reachability probe to prevent false offline flashes during brief Wi-Fi/cellular switches.
  - `WebviewOfflineDelegate` coordinates dynamic cache mode switching, ignores benign sub-resource or cancelled request errors, preserves the last failed URL for targeted retry, and displays a branded `OfflineScreen` when upstream connectivity is genuinely unavailable.
- **External Link, Checkout & Support Routing**:
  - Intercepts and launches external communication schemes natively via `url_launcher`: `whatsapp` (including `wa.me` and `whatsapp.com`), `tel`, `mailto`, `sms`, and `intent` (with `LSApplicationQueriesSchemes` configured on iOS and `<queries>` configured on Android).
  - Keeps Salla storefront, Salla Accounts (`accounts.salla.com`), OAuth providers (`accounts.google.com`, `appleid.apple.com`), and Saudi payment/BNPL gateways (including Tabby, Tamara, Moyasar, Tap, HyperPay, PayTabs, STC Pay, Urpay, Mada, Checkout.com, Stripe, PayFort, and Amazon Payment Services) seamlessly inside the in-app WebView flow.
- **Real-Time Push Notifications (OneSignal v5)**:
  - Non-blocking `OneSignalService` initialization at startup with a deferred, `SharedPreferences`-guarded OS permission prompt (`NotificationPromptManager`) triggered only after `MainWebViewScreen` mounts.
  - Guaranteed foreground banner display via `addForegroundWillDisplayListener` (`event.notification.display()`) and reliable push subscription opt-in via `addPermissionObserver`.
  - Storefront-validated push deep linking across foreground, background, and terminated cold-start launches (extracting and validating `velinaboutiquesa.com` URLs from `launchUrl` or `additionalData`).
  - Code-driven Android heads-up banners via `NotificationChannelHelper.kt` (`velina_high_importance`, `IMPORTANCE_HIGH`, vibration, lights, badge, default sound, public lockscreen visibility), `NotificationServiceExtension.kt` (`@Keep`, protected by `proguard-rules.pro`), `POST_NOTIFICATIONS` permission, and monochrome status-bar notification icons (`ic_stat_onesignal_default.png`).
  - iOS push support configured with `UIBackgroundModes` (`remote-notification`) in `Info.plist`, `aps-environment` (`production`) in `Runner.entitlements`, and an unobtrusive `AppDelegate.swift` (`FlutterImplicitEngineDelegate`).
- **Native Branded UX & Responsive Architecture**:
  - Fast branded `SplashScreen`, 3-slide `OnboardingScreen` with privacy policy sheet, floating pill `CustomBottomNav` synced with live cart count and confirmed page language (`ar`/`en`), adaptive launcher icons (`flutter_launcher_icons`), and a pure-Dart responsive layout layer (`lib/core/responsive/`) covering compact phones through large tablets/iPads with clamped accessibility text scaling.
  - Automated unit and widget tests covering connectivity debouncing, WebView state management, settings/allowlists, DOM scripts, OAuth popup handling, keep-alive product routing, OneSignal deep linking/permissions, bottom navigation, onboarding, status overlays, and a multi-viewport responsive layout matrix.

---

## Architecture

Velina uses a Cubit/BLoC-driven WebView architecture that separates UI rendering, state transitions, caching, connectivity probing, URL routing, and push notification handling into isolated services.

```mermaid
flowchart TD
    UI["MainWebViewScreen & CustomBottomNav"] --> VP["WebViewViewport & ProductWebViewScreen"]
    UI --> Cubit["WebViewCubit & WebViewState"]
    VP --> Cubit
    VP --> Engine["InAppWebView (Settings, Prewarmer, DOM Scripts & Popup Dialog)"]
    VP --> URL["UrlHandlerService (External Schemes & Product Handoff)"]
    Off["WebviewOfflineDelegate & ConnectivityGuard (TCP 443 Probe)"] --> Cubit
    Off --> Engine
    Engine --> Store["Velina Boutique Storefront (velinaboutiquesa.com)"]
    OS["OneSignalService & NotificationPromptManager"] --> Push["FCM (Android Heads-Up Channel) / APNs (iOS)"]
    OS -->|"Validated Storefront Deep Links"| UI
```

Isolating WebView state (`WebViewCubit`), dynamic caching (`WebviewSettings` + `WebviewOfflineDelegate`), and debounced reachability checks (`ConnectivityGuard`) outside the `InAppWebView` widget tree prevents progress/scroll/keyboard updates from rebuilding the underlying native WebView, avoids false offline interruptions during network handoffs, and keeps renderer crash recovery and push deep linking predictable on physical iOS and Android devices.

---

## Project Structure

```text
lib/
├── main.dart
├── core/
│   ├── constants/
│   │   ├── app_colors.dart
│   │   ├── app_strings.dart
│   │   ├── app_urls.dart
│   │   └── salla_injection.dart
│   ├── responsive/
│   │   ├── breakpoints.dart
│   │   └── responsive.dart
│   ├── services/
│   │   ├── notification_prompt_manager.dart
│   │   └── onesignal_service.dart
│   ├── theme/
│   │   └── app_theme.dart
│   └── widgets/
│       ├── luxury_button.dart
│       ├── powered_by_hout.dart
│       └── privacy_policy_sheet.dart
└── features/
    ├── onboarding/
    │   ├── onboarding_screen.dart
    │   ├── models/
    │   │   └── onboarding_item.dart
    │   └── widgets/
    │       ├── editorial_glass_card.dart
    │       ├── fashion_artwork_painter.dart
    │       ├── fashion_vector_artwork.dart
    │       ├── handbag_drawer.dart
    │       ├── onboarding_dots.dart
    │       ├── onboarding_header.dart
    │       ├── onboarding_legal_notice.dart
    │       ├── onboarding_page_content.dart
    │       └── watch_jewelry_drawer.dart
    ├── splash/
    │   ├── splash_screen.dart
    │   └── widgets/
    │       └── splash_monogram_section.dart
    └── webview/
        ├── main_webview_screen.dart
        ├── product_webview_screen.dart
        ├── cubit/
        │   ├── webview_cubit.dart
        │   └── webview_state.dart
        ├── services/
        │   ├── connectivity_guard.dart
        │   ├── dom_cleaner_css.dart
        │   ├── dom_cleaner_script.dart
        │   ├── url_handler_service.dart
        │   ├── webview_offline_delegate.dart
        │   ├── webview_prewarmer.dart
        │   ├── webview_scripts.dart
        │   └── webview_settings.dart
        └── widgets/
            ├── custom_bottom_nav.dart
            ├── glass_navbar_decoration.dart
            ├── liquid_glass_pill.dart
            ├── nav_cart_icon.dart
            ├── offline_screen.dart
            ├── webview_popup_dialog.dart
            ├── webview_status_overlay.dart
            └── webview_viewport.dart
```

---

## Tech Stack

| Category | Package / SDK | Version | Purpose |
| :--- | :--- | :--- | :--- |
| Framework | `flutter` / `flutter_localizations` | Dart SDK `^3.12.2` | Cross-platform UI and Arabic RTL / English localization |
| State Management | `flutter_bloc` | `^9.1.1` | `WebViewCubit` reactive state management |
| Value Equality | `equatable` | `^3.0.0` | Immutable `WebViewState` comparison |
| WebView Engine | `flutter_inappwebview` | `^6.1.5` | Hybrid WebView, headless pre-warming, user scripts, and popups |
| Push Notifications | `onesignal_flutter` (`com.onesignal:OneSignal`) | `^5.2.6` (`5.11.0` Android) | Cross-platform push delivery, foreground banners, and deep linking |
| Connectivity | `connectivity_plus` | `^7.3.2` | Network interface monitoring paired with TCP reachability probing |
| External Routing | `url_launcher` | `^6.3.3` | Native handoff for `whatsapp`, `tel`, `mailto`, `sms`, and external links |
| Persistence | `shared_preferences` | `^2.5.6` | Onboarding status, confirmed bar language, and notification prompt guard |
| Icons | `cupertino_icons` | `^1.0.8` | iOS-style icon assets |
| Tooling & Testing | `flutter_lints`, `flutter_launcher_icons`, `flutter_test` | `^6.0.0`, `^0.14.4`, SDK | Static analysis, adaptive icon generation, and unit/widget test suite |

---

## Getting Started

### Prerequisites

- Flutter SDK compatible with Dart `^3.12.2`
- Android Studio / Android SDK (Java 17) for Android builds
- Xcode and CocoaPods on macOS for iOS builds

### Setup & Local Development

```bash
git clone https://github.com/M-I-Fekry/Velina.git
cd Velina
flutter pub get
flutter test
flutter run
```

### Configuration Paths

- **Storefront URLs & Host Allowlists**: `lib/core/constants/app_urls.dart`
- **OneSignal App ID & Push Lifecycle**: `lib/core/services/onesignal_service.dart`
- **Android Notification Channel & Extension**: `android/app/src/main/kotlin/com/velinaboutiquesa/app/NotificationChannelHelper.kt` and `android/app/src/main/kotlin/com/velinaboutiquesa/app/NotificationServiceExtension.kt`
- **Android Release Signing**: Configure `android/key.properties` locally (ignored from version control; never commit keystores or signing credentials).

### Release Builds

```bash
# Android App Bundle (Google Play)
flutter build appbundle --release

# iOS IPA (App Store Connect / TestFlight, macOS required)
flutter build ipa --release
```

---

## Roadmap

- [x] Hybrid WebView storefront with headless pre-warming and keep-alive product screen
- [x] Dynamic caching, CDN preconnects, prefetching, and renderer crash recovery
- [x] Debounced connectivity monitoring and offline recovery screen
- [x] OneSignal v5 push notifications with foreground/heads-up banners
- [x] Deep linking from push notifications to validated storefront and product pages
- [x] Apple App Store release ([live](https://apps.apple.com/us/app/velina/id6836986780))
- [ ] Google Play Store release (currently under review)
- [ ] Rich-media promotional notifications (iOS Notification Service Extension for image attachments)
- [ ] Native app analytics tracking

---

## Contributing

Contributions, bug reports, and performance improvements are welcome. Please open an issue describing the proposed change or submit a focused pull request with passing `flutter analyze` and `flutter test` checks.

---

## Author

Maintained by [M-I-Fekry](https://github.com/M-I-Fekry).
