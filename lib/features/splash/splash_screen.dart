import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/responsive/responsive.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/powered_by_hout.dart';
import '../onboarding/onboarding_screen.dart';
import '../webview/main_webview_screen.dart';
import '../webview/services/webview_prewarmer.dart';
import 'widgets/splash_monogram_section.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _introDuration = Duration(milliseconds: 650);
  static const Duration _minDisplayDuration = Duration(milliseconds: 700);
  static const Duration _transitionDuration = Duration(milliseconds: 220);

  late final AnimationController _ctrl;
  late final Future<bool> _onboardingDoneFuture;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    unawaited(WebviewPrewarmer.instance.warmUp());
    _onboardingDoneFuture = SharedPreferences.getInstance().then(
      (prefs) => prefs.getBool(AppStrings.keyOnboardingCompleted) ?? false,
    );
    _ctrl = AnimationController(vsync: this, duration: _introDuration)
      ..forward();
    _navTimer = Timer(_minDisplayDuration, _navigateNext);
  }

  Future<void> _navigateNext() async {
    if (!mounted) return;
    final isDone = await _onboardingDoneFuture;
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: _transitionDuration,
        pageBuilder: (context, a, _) =>
            isDone ? const MainWebViewScreen() : const OnboardingScreen(),
        transitionsBuilder: (context, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final footerPadding = r.s(18.0, min: 12.0, max: 28.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFF6EFE6)],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                      child: SplashMonogramSection(controller: _ctrl),
                    ),
                  ),
                ),
                PoweredByHout(bottomPadding: footerPadding),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
