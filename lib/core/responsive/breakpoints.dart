import 'dart:ui' show PlatformDispatcher;

/// Device form-factor classes derived solely from logical `shortestSide`
/// so classification remains stable across Portrait and Landscape rotations.
enum DeviceClass {
  /// Compact phones: `shortestSide < 360` (e.g., iPhone SE 320x568, small Android).
  compactPhone,

  /// Standard phones: `360 <= shortestSide < 420` (e.g., iPhone 14/15/16, 360-412dp Android).
  phone,

  /// Large phones & phablets: `420 <= shortestSide < 600` (e.g., iPhone Pro Max 430-440dp).
  largePhone,

  /// Tablets & standard iPads: `600 <= shortestSide < 840` (e.g., iPad Mini/Air/10th, 8-10" Android).
  tablet,

  /// Large tablets & iPad Pro: `shortestSide >= 840` (e.g., iPad Pro 12.9"/13").
  largeTablet,
}

/// Pure, zero-overhead breakpoint thresholds shared across orientation setup,
/// responsive layouts, and WebView tablet detection.
abstract final class Breakpoints {
  static const double compactPhoneMax = 360.0;
  static const double phoneMax = 420.0;
  static const double tabletMin = 600.0;
  static const double largeTabletMin = 840.0;

  /// Classifies a viewport strictly by its logical `shortestSide`.
  static DeviceClass classify(double shortestSide) {
    if (shortestSide < compactPhoneMax) {
      return DeviceClass.compactPhone;
    }
    if (shortestSide < phoneMax) {
      return DeviceClass.phone;
    }
    if (shortestSide < tabletMin) {
      return DeviceClass.largePhone;
    }
    if (shortestSide < largeTabletMin) {
      return DeviceClass.tablet;
    }
    return DeviceClass.largeTablet;
  }

  /// Returns true when the logical `shortestSide` qualifies as a tablet/iPad.
  static bool isTabletShortestSide(double shortestSide) =>
      shortestSide >= tabletMin;

  /// Reads the primary platform view dimensions directly from
  /// [PlatformDispatcher] without subscribing any widget to [MediaQuery].
  ///
  /// Used during startup orientation setup, headless WebView pre-warming, and
  /// `InAppWebView` initialization so orientation changes never recreate the
  /// active WebView.
  static bool isTabletFromPlatform() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return false;
    final view = views.first;
    final dpr = view.devicePixelRatio;
    if (dpr <= 0) return false;
    final logicalSize = view.physicalSize / dpr;
    return isTabletShortestSide(logicalSize.shortestSide);
  }
}
