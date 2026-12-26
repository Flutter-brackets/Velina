import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_strings.dart';
import 'onesignal_service.dart';

typedef NotificationPermissionCheckFn = bool Function();
typedef NotificationPermissionRequestFn =
    Future<bool> Function(bool fallbackToSettings);
typedef NotificationOptInFn = Future<void> Function();

/// Manages the OS notification permission prompt lifecycle so it runs ONLY
/// after the Flutter UI is mounted and active on `MainWebViewScreen` (never
/// before `runApp()`), and never spams users who already granted or declined.
class NotificationPromptManager {
  static final NotificationPromptManager instance = NotificationPromptManager();

  final NotificationPermissionCheckFn _hasPermission;
  final NotificationPermissionRequestFn _requestPermission;
  final NotificationOptInFn _optIn;
  final bool Function() _isSupportedPlatform;

  bool _inFlight = false;

  NotificationPromptManager({
    NotificationPermissionCheckFn? hasPermission,
    NotificationPermissionRequestFn? requestPermission,
    NotificationOptInFn? optIn,
    bool Function()? isSupportedPlatform,
  }) : _hasPermission = hasPermission ?? _defaultHasPermission,
       _requestPermission = requestPermission ?? _defaultRequestPermission,
       _optIn = optIn ?? _defaultOptIn,
       _isSupportedPlatform =
           isSupportedPlatform ?? (() => OneSignalService.isSupportedPlatform);

  static bool _defaultHasPermission() => OneSignal.Notifications.permission;

  static Future<bool> _defaultRequestPermission(bool fallbackToSettings) =>
      OneSignal.Notifications.requestPermission(fallbackToSettings);

  static Future<void> _defaultOptIn() =>
      OneSignal.User.pushSubscription.optIn();

  /// Schedules a non-blocking permission check after [delay] once the active
  /// storefront screen has mounted. Cancel the returned [Timer] in `dispose()`.
  Timer? schedulePrompt({
    Duration delay = const Duration(milliseconds: 1200),
  }) {
    if (!_isSupportedPlatform()) return null;
    return Timer(delay, () {
      unawaited(promptIfEligible());
    });
  }

  /// Requests OS notification permission once if eligible, guarded via
  /// [SharedPreferences] so previously prompted users are never spammed.
  ///
  /// Returns `true` when notification permission is granted.
  Future<bool> promptIfEligible() async {
    if (!_isSupportedPlatform() || _inFlight) return false;
    _inFlight = true;

    try {
      final prefs = await SharedPreferences.getInstance();

      // If OS permission is already granted (e.g. enabled in Settings or earlier
      // install), ensure push subscription is opted in and record prompted state.
      if (_safeHasPermission()) {
        await _safeOptIn();
        await prefs.setBool(AppStrings.keyNotificationPrompted, true);
        return true;
      }

      // Never re-prompt users who already completed or declined the prompt.
      final alreadyPrompted =
          prefs.getBool(AppStrings.keyNotificationPrompted) ?? false;
      if (alreadyPrompted) {
        return false;
      }

      // Persist before/during prompt so even an abrupt dismissal does not spam.
      await prefs.setBool(AppStrings.keyNotificationPrompted, true);

      final granted = await _requestPermission(true);
      if (granted) {
        await _safeOptIn();
      }
      return granted;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[NotificationPromptManager] promptIfEligible skipped: $e');
      }
      return false;
    } finally {
      _inFlight = false;
    }
  }

  bool _safeHasPermission() {
    try {
      return _hasPermission();
    } catch (_) {
      return false;
    }
  }

  Future<void> _safeOptIn() async {
    try {
      await _optIn();
    } catch (_) {}
  }
}
