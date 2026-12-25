import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/core/constants/app_strings.dart';
import 'package:velina/core/responsive/breakpoints.dart';
import 'package:velina/core/responsive/responsive.dart';
import 'package:velina/core/theme/app_theme.dart';
import 'package:velina/features/onboarding/onboarding_screen.dart';
import 'package:velina/features/splash/splash_screen.dart';
import 'package:velina/features/webview/cubit/webview_cubit.dart';
import 'package:velina/features/webview/services/webview_offline_delegate.dart';
import 'package:velina/features/webview/widgets/custom_bottom_nav.dart';
import 'package:velina/features/webview/widgets/glass_navbar_decoration.dart';
import 'package:velina/features/webview/widgets/offline_screen.dart';
import 'package:velina/features/webview/widgets/webview_popup_dialog.dart';
import 'package:velina/features/webview/widgets/webview_status_overlay.dart';
import 'package:velina/features/webview/widgets/webview_viewport.dart';

class _CountingFakeWebViewWidget extends PlatformInAppWebViewWidget {
  _CountingFakeWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      controller as T;

  @override
  void dispose() {}
}

class _CountingFakeWebViewPlatform extends InAppWebViewPlatform {
  int createCount = 0;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    createCount++;
    return _CountingFakeWebViewWidget(params);
  }
}

const List<({String name, Size size})> _viewportMatrix = [
  (name: 'compactPhone 320x568 (iPhone SE)', size: Size(320, 568)),
  (name: 'standardAndroid 360x800', size: Size(360, 800)),
  (name: 'standardIOS 390x844', size: Size(390, 844)),
  (name: 'largePhone 430x932 (Pro Max)', size: Size(430, 932)),
  (name: 'tabletPortrait 768x1024 (iPad)', size: Size(768, 1024)),
  (name: 'tabletLandscape 1024x768 (iPad)', size: Size(1024, 768)),
  (name: 'largeTabletPortrait 1024x1366 (iPad Pro)', size: Size(1024, 1366)),
  (name: 'largeTabletLandscape 1366x1024 (iPad Pro)', size: Size(1366, 1024)),
];

const List<Locale> _locales = [Locale('ar'), Locale('en')];

Widget _buildResponsiveHarness({
  required Widget child,
  required Locale locale,
  required TextScaler textScaler,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    locale: locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, appChild) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(
          textScaler: textScaler,
          padding: padding,
          viewPadding: padding,
        ),
        child: appChild!,
      );
    },
    home: child,
  );
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
}

void _resetViewport(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Breakpoints & Responsive foundation', () {
    test('classifies all 5 device classes cleanly by shortestSide', () {
      expect(Breakpoints.classify(320), DeviceClass.compactPhone);
      expect(Breakpoints.classify(359.9), DeviceClass.compactPhone);
      expect(Breakpoints.classify(360), DeviceClass.phone);
      expect(Breakpoints.classify(390), DeviceClass.phone);
      expect(Breakpoints.classify(419.9), DeviceClass.phone);
      expect(Breakpoints.classify(420), DeviceClass.largePhone);
      expect(Breakpoints.classify(430), DeviceClass.largePhone);
      expect(Breakpoints.classify(599.9), DeviceClass.largePhone);
      expect(Breakpoints.classify(600), DeviceClass.tablet);
      expect(Breakpoints.classify(768), DeviceClass.tablet);
      expect(Breakpoints.classify(839.9), DeviceClass.tablet);
      expect(Breakpoints.classify(840), DeviceClass.largeTablet);
      expect(Breakpoints.classify(1024), DeviceClass.largeTablet);
    });

    test('maintains stable classification across portrait and landscape', () {
      const iPadPortrait = Responsive(Size(768, 1024));
      const iPadLandscape = Responsive(Size(1024, 768));

      expect(iPadPortrait.deviceClass, DeviceClass.tablet);
      expect(iPadLandscape.deviceClass, DeviceClass.tablet);
      expect(iPadPortrait.isTablet, isTrue);
      expect(iPadLandscape.isTablet, isTrue);
      expect(iPadPortrait.isLandscape, isFalse);
      expect(iPadLandscape.isLandscape, isTrue);

      const iPadProPortrait = Responsive(Size(1024, 1366));
      const iPadProLandscape = Responsive(Size(1366, 1024));
      expect(iPadProPortrait.deviceClass, DeviceClass.largeTablet);
      expect(iPadProLandscape.deviceClass, DeviceClass.largeTablet);
    });

    test('constrains tablet maxContentWidth (480-560) and bottomNavMaxWidth (500-540)', () {
      const compact = Responsive(Size(320, 568));
      const phone = Responsive(Size(390, 844));
      const largePhone = Responsive(Size(430, 932));
      const tablet = Responsive(Size(768, 1024));
      const largeTablet = Responsive(Size(1024, 1366));

      expect(compact.isCompactPhone, isTrue);
      expect(largePhone.isLargePhone, isTrue);
      expect(phone.isTablet, isFalse);

      expect(tablet.maxContentWidth, inInclusiveRange(480.0, 560.0));
      expect(largeTablet.maxContentWidth, inInclusiveRange(480.0, 560.0));
      expect(tablet.bottomNavMaxWidth, inInclusiveRange(500.0, 540.0));
      expect(largeTablet.bottomNavMaxWidth, inInclusiveRange(500.0, 540.0));
      expect(phone.bottomNavMaxWidth, double.infinity);

      // Clamped typography & spacing remain bounded across extremes.
      expect(compact.sp(16.0), lessThan(phone.sp(16.0)));
      expect(largeTablet.sp(16.0), greaterThan(phone.sp(16.0)));
      expect(largeTablet.sp(16.0), lessThanOrEqualTo(20.0));
      expect(compact.bottomNavHeight, greaterThanOrEqualTo(56.0));
    });

    testWidgets('clamps compact (0.85-1.15) and body (0.90-1.30) TextScalers', (
      tester,
    ) async {
      late TextScaler compactHigh;
      late TextScaler bodyHigh;
      late TextScaler compactLow;
      late TextScaler bodyLow;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: Builder(
            builder: (context) {
              compactHigh = context.compactTextScaler;
              bodyHigh = context.bodyTextScaler;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(compactHigh.scale(10.0), closeTo(11.5, 0.01));
      expect(bodyHigh.scale(10.0), closeTo(13.0, 0.01));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(0.5)),
          child: Builder(
            builder: (context) {
              compactLow = context.compactTextScaler;
              bodyLow = context.bodyTextScaler;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(compactLow.scale(10.0), closeTo(8.5, 0.01));
      expect(bodyLow.scale(10.0), closeTo(9.0, 0.01));
    });
  });

  group('Multi-device responsive layout matrix (0 overflow across 8 viewports x AR/EN x 1.0/1.3x)', () {
    testWidgets('CustomBottomNav renders cleanly with >=48dp height and tablet dock cap', (
      tester,
    ) async {
      addTearDown(() => _resetViewport(tester));

      for (final vp in _viewportMatrix) {
        _setViewport(tester, vp.size);
        for (final locale in _locales) {
          for (final scale in const [1.0, 1.3]) {
            await tester.pumpWidget(
              _buildResponsiveHarness(
                locale: locale,
                textScaler: TextScaler.linear(scale),
                padding: const EdgeInsets.only(bottom: 24.0),
                child: Scaffold(
                  extendBody: true,
                  body: const SizedBox.expand(),
                  bottomNavigationBar: CustomBottomNav(
                    key: ValueKey('nav_${vp.name}_${locale.languageCode}_$scale'),
                    selectedIndex: 2,
                    onTabSelected: (_) {},
                    barLanguage: locale.languageCode,
                    cartCount: 12,
                    showBack: true,
                    onBack: () {},
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'CustomBottomNav overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
            );

            final barDec = tester.widget<GlassNavbarDecoration>(
              find.byType(GlassNavbarDecoration),
            );
            expect(barDec.height, greaterThanOrEqualTo(56.0));
            if (vp.size.shortestSide >= Breakpoints.tabletMin) {
              expect(
                barDec.maxWidth,
                inInclusiveRange(500.0, 540.0),
                reason: 'Tablet bottom nav must constrain width at ${vp.name}',
              );
            } else {
              expect(
                barDec.maxWidth,
                double.infinity,
                reason: 'Phone bottom nav uses viewport width minus margins at ${vp.name}',
              );
            }
          }
        }
      }
    });

    testWidgets('SplashScreen renders cleanly across all viewports, locales, and 1.3x scale', (
      tester,
    ) async {
      addTearDown(() => _resetViewport(tester));

      for (final vp in _viewportMatrix) {
        _setViewport(tester, vp.size);
        for (final locale in _locales) {
          for (final scale in const [1.0, 1.3]) {
            await tester.pumpWidget(
              _buildResponsiveHarness(
                locale: locale,
                textScaler: TextScaler.linear(scale),
                child: SplashScreen(
                  key: ValueKey('splash_${vp.name}_${locale.languageCode}_$scale'),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 300));
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'SplashScreen overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
            );
            expect(find.text(AppStrings.poweredBy), findsOneWidget);

            // Dispose SplashScreen before its 700ms timer fires to leave no pending timers.
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      }
    });

    testWidgets('OnboardingScreen (slide 1 & final slide) renders cleanly across all viewports', (
      tester,
    ) async {
      addTearDown(() => _resetViewport(tester));

      for (final vp in _viewportMatrix) {
        _setViewport(tester, vp.size);
        for (final locale in _locales) {
          for (final scale in const [1.0, 1.3]) {
            await tester.pumpWidget(
              _buildResponsiveHarness(
                locale: locale,
                textScaler: TextScaler.linear(scale),
                child: OnboardingScreen(
                  key: ValueKey('ob_${vp.name}_${locale.languageCode}_$scale'),
                  onFinished: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Onboarding slide 1 overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
            );

            // Verify CTA button is constrained on tablets (never full 1024-1366px width).
            if (vp.size.shortestSide >= Breakpoints.tabletMin) {
              final btnSize = tester.getSize(find.byType(ElevatedButton));
              expect(
                btnSize.width,
                lessThanOrEqualTo(560.0),
                reason: 'Tablet onboarding CTA must not stretch full width at ${vp.name}',
              );
            }

            // Advance to final slide (with OnboardingLegalNotice) on 1.3x pass.
            if (scale == 1.3) {
              await tester.tap(find.text(AppStrings.next));
              await tester.pumpAndSettle();
              await tester.tap(find.text(AppStrings.next));
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason:
                    'Onboarding final slide overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
              );
              expect(find.text(AppStrings.startShopping), findsOneWidget);
            }
          }
        }
      }
    });

    testWidgets('OfflineScreen & WebviewStatusOverlay render cleanly across all viewports', (
      tester,
    ) async {
      addTearDown(() => _resetViewport(tester));

      for (final vp in _viewportMatrix) {
        _setViewport(tester, vp.size);
        for (final locale in _locales) {
          for (final scale in const [1.0, 1.3]) {
            final cubit = WebViewCubit(
              isTablet: Breakpoints.isTabletShortestSide(vp.size.shortestSide),
            );

            await tester.pumpWidget(
              _buildResponsiveHarness(
                locale: locale,
                textScaler: TextScaler.linear(scale),
                child: BlocProvider(
                  create: (_) => cubit,
                  child: Scaffold(
                    body: Stack(
                      children: [WebviewStatusOverlay(onRetry: () {})],
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'WebviewStatusOverlay backdrop overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
            );

            // Flip to OfflineScreen and verify zero overflow.
            cubit.setOfflineStatus(true);
            await tester.pumpAndSettle();
            expect(find.byType(OfflineScreen), findsOneWidget);
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'OfflineScreen overflow at ${vp.name} locale=${locale.languageCode} scale=$scale',
            );

            // Dispose cleanly before next iteration.
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      }
    });
  });

  group('Zero WebView recreation & responsive popup dialog', () {
    testWidgets(
      'WebViewViewport does not recreate InAppWebView across tablet orientation or keyboard changes',
      (tester) async {
        final fakePlatform = _CountingFakeWebViewPlatform();
        InAppWebViewPlatform.instance = fakePlatform;
        addTearDown(() => _resetViewport(tester));

        final cubit = WebViewCubit(isTablet: true);
        final delegate = WebviewOfflineDelegate(cubit: cubit);
        addTearDown(tester.view.resetViewInsets);

        _setViewport(tester, const Size(768, 1024));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WebViewViewport(
                key: const ValueKey('velina_stable_vp'),
                cubit: cubit,
                offlineDelegate: delegate,
                isTablet: true,
                onCreated: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(fakePlatform.createCount, 1);

        // Rotate tablet from Portrait (768x1024) to Landscape (1024x768).
        _setViewport(tester, const Size(1024, 768));
        await tester.pump();
        expect(fakePlatform.createCount, 1);

        // Simulate keyboard opening and closing (viewInsets.bottom 0 -> 300 -> 0).
        tester.view.viewInsets = const FakeViewPadding(bottom: 300.0);
        await tester.pump();
        expect(fakePlatform.createCount, 1);

        tester.view.resetViewInsets();
        await tester.pump();
        expect(fakePlatform.createCount, 1);

        // Rotate back to Portrait.
        _setViewport(tester, const Size(768, 1024));
        await tester.pump();
        expect(fakePlatform.createCount, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await delegate.dispose();
        await cubit.close();
      },
    );

    testWidgets(
      'WebviewPopupDialog uses full-bleed sheet on phones and constrained 520x740 dialog on tablets without recreating WebView on rotation',
      (tester) async {
        final fakePlatform = _CountingFakeWebViewPlatform();
        InAppWebViewPlatform.instance = fakePlatform;
        addTearDown(() => _resetViewport(tester));

        // Phone: full-bleed sheet
        _setViewport(tester, const Size(390, 844));
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: WebviewPopupDialog(windowId: 12, isTablet: false),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final phoneDialog = tester.widget<Dialog>(find.byType(Dialog));
        expect(phoneDialog.insetPadding, EdgeInsets.zero);

        // Tablet Portrait -> Landscape: constrained <= 520x740, WebView created once
        fakePlatform.createCount = 0;
        _setViewport(tester, const Size(768, 1024));
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: WebviewPopupDialog(windowId: 15, isTablet: true),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(fakePlatform.createCount, 1);
        final portraitBox = tester.getSize(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(ConstrainedBox),
          ).first,
        );
        expect(portraitBox.width, lessThanOrEqualTo(520.0));
        expect(portraitBox.height, lessThanOrEqualTo(740.0));

        // Rotate to Landscape 1024x768: WebView stays alive (createCount remains 1)
        _setViewport(tester, const Size(1024, 768));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(fakePlatform.createCount, 1);
      },
    );
  });
}
