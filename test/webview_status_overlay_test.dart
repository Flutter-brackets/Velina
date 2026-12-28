import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/features/webview/cubit/webview_cubit.dart';
import 'package:velina/features/webview/cubit/webview_state.dart';
import 'package:velina/features/webview/widgets/custom_bottom_nav.dart';
import 'package:velina/features/webview/widgets/offline_screen.dart';
import 'package:velina/features/webview/widgets/webview_status_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'WebviewStatusOverlay blocks pointer until hasLoadedOnce, then ignores pointer',
    (tester) async {
      final cubit = WebViewCubit();

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => cubit,
            child: Scaffold(
              body: Stack(
                children: [WebviewStatusOverlay(onRetry: () {})],
              ),
            ),
          ),
        ),
      );

      final ignoreFinder = find.descendant(
        of: find.byType(WebviewStatusOverlay),
        matching: find.byType(IgnorePointer),
      );
      expect(ignoreFinder, findsOneWidget);
      expect(tester.widget<IgnorePointer>(ignoreFinder).ignoring, isFalse);
      // Never renders a top LinearProgressIndicator even while isPageLoading is true
      expect(cubit.state.isPageLoading, isTrue);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      cubit.onPageCommitVisible(null);
      await tester.pumpAndSettle();

      expect(tester.widget<IgnorePointer>(ignoreFinder).ignoring, isTrue);
      expect(find.byType(OfflineScreen), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets('WebviewStatusOverlay displays OfflineScreen when offline', (
    tester,
  ) async {
    final cubit = WebViewCubit();
    bool retried = false;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(0.5),
          ),
          child: child!,
        ),
        home: BlocProvider(
          create: (_) => cubit,
          child: Scaffold(
            body: Stack(
              children: [
                WebviewStatusOverlay(onRetry: () => retried = true),
              ],
            ),
          ),
        ),
      ),
    );

    cubit.emit(cubit.state.copyWith(isOffline: true));
    await tester.pumpAndSettle();

    expect(find.byType(OfflineScreen), findsOneWidget);
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    expect(retried, isTrue);
  });

  testWidgets(
    'CustomBottomNav hides on product URL and stickyBottomBar=true, and stays visible on Home and empty /cart',
    (tester) async {
      final cubit = WebViewCubit();

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => cubit,
            child: Scaffold(
              bottomNavigationBar: BlocBuilder<WebViewCubit, WebViewState>(
                builder: (_, s) {
                  final hide =
                      s.hideBottomNavForPage ||
                      s.isModalOpen ||
                      s.isDrawerOpen ||
                      !s.isNavBarVisible;
                  return AnimatedOpacity(
                    opacity: hide ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: hide,
                      child: CustomBottomNav(
                        selectedIndex: s.currentTab,
                        onTabSelected: (_) {},
                        barLanguage: s.barLanguage,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      AnimatedOpacity navOpacity() => tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byType(CustomBottomNav),
          matching: find.byType(AnimatedOpacity),
        ),
      );

      // Home: visible
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar'));
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 1.0);

      // Product page (/p...): hidden
      cubit.onPageStarted(
        WebUri('https://velinaboutiquesa.com/ar/velina-bag/p998877'),
      );
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 0.0);

      // Cart stays visible even if stickyBottomBar(true) fires
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/cart'));
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 1.0);

      cubit.setStickyBottomActionBar(true);
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 1.0);

      // Non-cart page with sticky purchase bar hides navbar
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar/bags'));
      cubit.setStickyBottomActionBar(true);
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 0.0);

      // Back to Home: visible
      cubit.onPageStarted(WebUri('https://velinaboutiquesa.com/ar'));
      await tester.pumpAndSettle();
      expect(navOpacity().opacity, 1.0);
    },
  );
}
