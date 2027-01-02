import 'package:flutter/widgets.dart';

import 'breakpoints.dart';

/// Immutable, zero-overhead responsive metrics computed strictly from
/// `MediaQuery.sizeOf(context)` so keyboard insets or unrelated MediaQuery
/// updates never trigger unnecessary rebuilds.
@immutable
class Responsive {
  const Responsive(this.size);

  /// Reads only `MediaQuery.sizeOf(context)` (never broad `MediaQuery.of`).
  factory Responsive.of(BuildContext context) =>
      Responsive(MediaQuery.sizeOf(context));

  /// Safe text-scaling bounds for navigation bars, buttons, and compact headers.
  static const double compactMinTextScale = 0.85;
  static const double compactMaxTextScale = 1.15;

  /// Safe text-scaling bounds for body, onboarding, and offline screen copy.
  static const double bodyMinTextScale = 0.90;
  static const double bodyMaxTextScale = 1.30;

  final Size size;

  double get width => size.width;
  double get height => size.height;
  double get shortestSide => size.shortestSide;
  double get longestSide => size.longestSide;

  DeviceClass get deviceClass => Breakpoints.classify(shortestSide);

  bool get isCompactPhone => deviceClass == DeviceClass.compactPhone;
  bool get isPhone => deviceClass == DeviceClass.phone;
  bool get isLargePhone => deviceClass == DeviceClass.largePhone;
  bool get isTablet => Breakpoints.isTabletShortestSide(shortestSide);
  bool get isLargeTablet => deviceClass == DeviceClass.largeTablet;
  bool get isLandscape => width > height;
  bool get isPortrait => height >= width;

  /// Clamped text scale multiplier derived smoothly from `shortestSide`.
  double get _textFactor {
    switch (deviceClass) {
      case DeviceClass.compactPhone:
        return (shortestSide / 390.0).clamp(0.88, 0.95).toDouble();
      case DeviceClass.phone:
        return (shortestSide / 390.0).clamp(0.95, 1.03).toDouble();
      case DeviceClass.largePhone:
        return (shortestSide / 390.0).clamp(1.02, 1.07).toDouble();
      case DeviceClass.tablet:
        final t = ((shortestSide - Breakpoints.tabletMin) / 240.0).clamp(
          0.0,
          1.0,
        );
        return 1.08 + t * 0.08;
      case DeviceClass.largeTablet:
        final t = ((shortestSide - Breakpoints.largeTabletMin) / 260.0).clamp(
          0.0,
          1.0,
        );
        return 1.16 + t * 0.06;
    }
  }

  /// Clamped spacing multiplier derived smoothly from `shortestSide`.
  double get _spaceFactor {
    switch (deviceClass) {
      case DeviceClass.compactPhone:
        return (shortestSide / 390.0).clamp(0.80, 0.92).toDouble();
      case DeviceClass.phone:
        return (shortestSide / 390.0).clamp(0.94, 1.04).toDouble();
      case DeviceClass.largePhone:
        return 1.06;
      case DeviceClass.tablet:
        return 1.18;
      case DeviceClass.largeTablet:
        return 1.28;
    }
  }

  /// Clamped responsive font size helper.
  double sp(double base, {double? min, double? max}) {
    final low = min ?? base * 0.85;
    final high = max ?? base * 1.25;
    return (base * _textFactor).clamp(low, high).toDouble();
  }

  /// Clamped responsive spacing / padding helper.
  double s(double base, {double? min, double? max}) {
    final low = min ?? base * 0.78;
    final high = max ?? base * 1.35;
    return (base * _spaceFactor).clamp(low, high).toDouble();
  }

  /// Clamped responsive icon size helper.
  double icon(double base, {double? min, double? max}) {
    final factor = switch (deviceClass) {
      DeviceClass.compactPhone => 0.90,
      DeviceClass.phone => 1.0,
      DeviceClass.largePhone => 1.05,
      DeviceClass.tablet => 1.12,
      DeviceClass.largeTablet => 1.18,
    };
    return (base * factor)
        .clamp(min ?? base * 0.85, max ?? base * 1.25)
        .toDouble();
  }

  /// Clamped responsive border-radius helper.
  double radius(double base, {double? min, double? max}) {
    final factor = switch (deviceClass) {
      DeviceClass.compactPhone => 0.92,
      DeviceClass.phone => 1.0,
      DeviceClass.largePhone => 1.04,
      DeviceClass.tablet => 1.10,
      DeviceClass.largeTablet => 1.14,
    };
    return (base * factor)
        .clamp(min ?? base * 0.85, max ?? base * 1.20)
        .toDouble();
  }

  /// Adaptive horizontal page gutter.
  double get horizontalPadding => switch (deviceClass) {
    DeviceClass.compactPhone => 16.0,
    DeviceClass.phone => 22.0,
    DeviceClass.largePhone => 26.0,
    DeviceClass.tablet => 36.0,
    DeviceClass.largeTablet => 44.0,
  };

  /// Maximum width for centered forms, onboarding copy/CTAs, and offline views.
  /// Constrained to `480–560` on tablets/iPads so content never stretches edge-to-edge.
  double get maxContentWidth => switch (deviceClass) {
    DeviceClass.compactPhone => 480.0,
    DeviceClass.phone => 480.0,
    DeviceClass.largePhone => 480.0,
    DeviceClass.tablet => 520.0,
    DeviceClass.largeTablet => 560.0,
  };

  /// Maximum width for the floating bottom navigation dock on tablets/iPads
  /// (`500–540`). On phones, uses the available viewport width minus margins.
  double get bottomNavMaxWidth => switch (deviceClass) {
    DeviceClass.compactPhone => double.infinity,
    DeviceClass.phone => double.infinity,
    DeviceClass.largePhone => double.infinity,
    DeviceClass.tablet => 500.0,
    DeviceClass.largeTablet => 540.0,
  };

  /// Responsive floating bottom bar height (always >= 56dp for >= 48dp tap targets).
  double get bottomNavHeight => switch (deviceClass) {
    DeviceClass.compactPhone => 56.0,
    DeviceClass.phone => 58.0,
    DeviceClass.largePhone => 62.0,
    DeviceClass.tablet => 64.0,
    DeviceClass.largeTablet => 66.0,
  };

  /// Adaptive horizontal margin around the floating bottom bar on phones/tablets.
  double get bottomNavHorizontalMargin => switch (deviceClass) {
    DeviceClass.compactPhone => 12.0,
    DeviceClass.phone => 18.0,
    DeviceClass.largePhone => 22.0,
    DeviceClass.tablet => 24.0,
    DeviceClass.largeTablet => 24.0,
  };

  /// Bottom outer margin for the floating `CustomBottomNav`:
  /// - `bottomSafeInset + 6.0` on gesture-nav Android / notched iOS (`> 0`),
  /// - `12.0` on 3-button Android / devices with no bottom safe inset (`== 0`).
  static double bottomNavBottomMargin(double bottomSafeInset) =>
      bottomSafeInset > 0 ? bottomSafeInset + 6.0 : 12.0;

  /// Exact vertical logical pixels occupied by the floating `CustomBottomNav`
  /// from the bottom edge of the viewport (pill height + bottom margin).
  double bottomNavClearance(double bottomSafeInset) =>
      bottomNavHeight + bottomNavBottomMargin(bottomSafeInset);

  /// Clamps system accessibility [TextScaler] to `0.85–1.15` for nav bars,
  /// buttons, and compact headers using granular `MediaQuery.textScalerOf`.
  static TextScaler clampCompactTextScaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(
        minScaleFactor: compactMinTextScale,
        maxScaleFactor: compactMaxTextScale,
      );

  /// Clamps system accessibility [TextScaler] to `0.90–1.30` for body,
  /// onboarding, and offline copy using granular `MediaQuery.textScalerOf`.
  static TextScaler clampBodyTextScaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(
        minScaleFactor: bodyMinTextScale,
        maxScaleFactor: bodyMaxTextScale,
      );

  TextScaler compactTextScaler(BuildContext context) =>
      clampCompactTextScaler(context);

  TextScaler bodyTextScaler(BuildContext context) =>
      clampBodyTextScaler(context);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Responsive && other.size == size);

  @override
  int get hashCode => size.hashCode;
}

/// Zero-overhead `BuildContext` shortcuts backed strictly by granular
/// `MediaQuery.sizeOf` and `MediaQuery.textScalerOf`.
extension ResponsiveContext on BuildContext {
  Responsive get responsive => Responsive.of(this);

  TextScaler get compactTextScaler => Responsive.clampCompactTextScaler(this);

  TextScaler get bodyTextScaler => Responsive.clampBodyTextScaler(this);
}
