import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'core/constants/app_strings.dart';
import 'core/responsive/breakpoints.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/splash_screen.dart';
import 'features/webview/services/webview_prewarmer.dart';

bool _orientationsConfigured = false;

void _configurePreferredOrientations() {
  if (_orientationsConfigured) return;
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return;

  final view = views.first;
  final dpr = view.devicePixelRatio;
  if (dpr <= 0 || view.physicalSize.isEmpty) return;

  _orientationsConfigured = true;
  final shortestSide = (view.physicalSize / dpr).shortestSide;
  if (!Breakpoints.isTabletShortestSide(shortestSide)) {
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]),
    );
  } else {
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  if (kDebugMode) {
    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
  }
  OneSignal.initialize(NotificationService.appId);
  NotificationService.initClickListener();

  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemUiOverlayStyle);
  _configurePreferredOrientations();

  runApp(const VelinaApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    _configurePreferredOrientations();
    unawaited(WebviewPrewarmer.instance.warmUp());
  });
}

class VelinaApp extends StatelessWidget {
  const VelinaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(),
    );
  }
}
