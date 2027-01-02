import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/core/constants/app_colors.dart';
import 'package:velina/core/theme/app_theme.dart';
import 'package:velina/features/webview/widgets/custom_bottom_nav.dart';
import 'package:velina/features/webview/widgets/glass_navbar_decoration.dart';

void main() {
  testWidgets(
    'CustomBottomNav renders 4 Arabic tabs (Home, Categories, Cart, Account) with cart badge and RTL tap indices',
    (WidgetTester tester) async {
      int selectedIndex = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return CustomBottomNav(
                  selectedIndex: selectedIndex,
                  onTabSelected: (i) => setState(() => selectedIndex = i),
                  barLanguage: 'ar',
                  cartCount: 3,
                );
              },
            ),
          ),
        ),
      );

      // Arabic labels
      expect(find.text('الرئيسية'), findsOneWidget);
      expect(find.text('الأقسام'), findsOneWidget);
      expect(find.text('السلة'), findsOneWidget);
      expect(find.text('حسابي'), findsOneWidget);

      // Verify bundled storefront font family and crisp weights
      expect(
        AppTheme.darkTheme.textTheme.bodyMedium?.fontFamily,
        AppTheme.primaryFontFamily,
      );
      final homeText = tester.widget<Text>(find.text('الرئيسية'));
      final categoriesText = tester.widget<Text>(find.text('الأقسام'));
      expect(homeText.style?.fontFamily, AppTheme.primaryFontFamily);
      expect(homeText.style?.fontWeight, FontWeight.w700);
      expect(categoriesText.style?.fontFamily, AppTheme.primaryFontFamily);
      expect(categoriesText.style?.fontWeight, FontWeight.w500);

      // Verify navbar capsule matches live storefront --color-primary (#60563D)
      final glassContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(GlassNavbarDecoration),
          matching: find.byType(Container),
        ),
      );
      final capsuleColors = glassContainers
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.color)
          .whereType<Color>()
          .toList();
      expect(
        capsuleColors.any(
          (c) => (c.toARGB32() & 0x00FFFFFF) == (AppColors.storefrontPrimary.toARGB32() & 0x00FFFFFF),
        ),
        isTrue,
      );

      // Cart badge count
      expect(find.text('3'), findsOneWidget);

      // Tap "الأقسام" (index 1)
      await tester.tap(find.text('الأقسام'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);

      // Tap "السلة" (index 2)
      await tester.tap(find.text('السلة'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 2);

      // Tap "حسابي" (index 3)
      await tester.tap(find.text('حسابي'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 3);

      // Tap "الرئيسية" (index 0)
      await tester.tap(find.text('الرئيسية'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 0);
    },
  );

  testWidgets('CustomBottomNav renders English tabs when barLanguage is en', (
    WidgetTester tester,
  ) async {
    int selectedIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return CustomBottomNav(
                selectedIndex: selectedIndex,
                onTabSelected: (i) => setState(() => selectedIndex = i),
                barLanguage: 'en',
                cartCount: 0,
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);

    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    expect(selectedIndex, 2);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(selectedIndex, 3);
  });

  testWidgets(
    'CustomBottomNav integrates back button cleanly without overflow',
    (WidgetTester tester) async {
      bool backTapped = false;

      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            bottomNavigationBar: CustomBottomNav(
              selectedIndex: 0,
              onTabSelected: (_) {},
              barLanguage: 'ar',
              cartCount: 2,
              showBack: true,
              onBack: () => backTapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
      expect(find.text('رجوع'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
      expect(backTapped, isTrue);
    },
  );
}
