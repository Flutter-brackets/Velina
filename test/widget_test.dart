import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/core/constants/app_strings.dart';
import 'package:velina/features/splash/widgets/splash_monogram_section.dart';
import 'package:velina/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('VelinaApp launches fast splash screen and navigates to onboarding', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const VelinaApp());

    // Verify monogram section and footer badge
    expect(find.byType(SplashMonogramSection), findsOneWidget);
    expect(find.text(AppStrings.poweredBy), findsOneWidget);

    // Pump past short (~700ms) splash intro to settle navigation
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    // Verify navigating to Onboarding
    expect(find.text(AppStrings.onboarding1Title), findsOneWidget);
    expect(find.text(AppStrings.next), findsOneWidget);
  });
}
