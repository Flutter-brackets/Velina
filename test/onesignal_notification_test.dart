import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velina/core/constants/app_strings.dart';
import 'package:velina/core/services/notification_prompt_manager.dart';
import 'package:velina/core/services/onesignal_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OneSignalService.resetForTesting();
  });

  group('OneSignalService deep-link extraction & host allowlist', () {
    test('extracts valid Velina URLs from launchUrl or additionalData keys', () {
      expect(
        OneSignalService.extractDeepLinkUrl(
          launchUrl: 'https://velinaboutiquesa.com/ar/offers',
        ),
        'https://velinaboutiquesa.com/ar/offers',
      );

      expect(
        OneSignalService.extractDeepLinkUrl(
          additionalData: {'url': 'https://velinaboutiquesa.com/ar/bag/p12345'},
        ),
        'https://velinaboutiquesa.com/ar/bag/p12345',
      );

      expect(
        OneSignalService.extractDeepLinkUrl(
          additionalData: {
            'launchUrl': 'https://www.velinaboutiquesa.com/en/cart',
          },
        ),
        'https://www.velinaboutiquesa.com/en/cart',
      );

      expect(
        OneSignalService.extractDeepLinkUrl(
          additionalData: {'link': 'http://velinaboutiquesa.com/ar/profile'},
        ),
        'https://velinaboutiquesa.com/ar/profile',
      );

      // Falls through an invalid launchUrl to a valid additionalData URL.
      expect(
        OneSignalService.extractDeepLinkUrl(
          launchUrl: 'https://evil.example/redirect',
          additionalData: {'url': 'https://velinaboutiquesa.com/ar/offers'},
        ),
        'https://velinaboutiquesa.com/ar/offers',
      );
    });

    test('rejects external, spoofed, and non-HTTP(S) URLs strictly', () {
      const rejectedUrls = [
        '',
        '   ',
        'https://evil.com/velinaboutiquesa.com',
        'https://evil-velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com.evil.com/ar',
        'https://velinaboutiquesa.com@evil.com/ar',
        'https://google.com',
        'javascript:alert(1)',
        'data:text/html,<h1>xss</h1>',
        'file:///etc/passwd',
        'tel:+966500000000',
        'intent://velinaboutiquesa.com/#Intent;end',
        '/ar/offers',
      ];

      for (final bad in rejectedUrls) {
        expect(
          OneSignalService.validateAllowedStoreUrl(bad),
          isNull,
          reason: 'Expected URL to be rejected: "$bad"',
        );
      }
    });

    test(
      'queues pending cold-start deep link and consumes it once WebView attaches',
      () {
        // Cold-start tap arrives before any WebView listener attaches.
        final queued = OneSignalService.handleNotificationPayload(
          launchUrl: 'https://velinaboutiquesa.com/ar/velina-watch/p99881',
        );
        expect(queued, isTrue);
        expect(
          OneSignalService.pendingUrl.value,
          'https://velinaboutiquesa.com/ar/velina-watch/p99881',
        );

        // WebView attaches and consumes the queued URL once.
        final consumed = OneSignalService.consumePendingUrl();
        expect(consumed, 'https://velinaboutiquesa.com/ar/velina-watch/p99881');
        expect(OneSignalService.pendingUrl.value, isNull);
        expect(OneSignalService.consumePendingUrl(), isNull);
      },
    );

    test(
      'notifies attached listeners on foreground/background taps including repeated URLs and ignores invalid payloads',
      () {
        final received = <String>[];
        void listener() {
          final url = OneSignalService.consumePendingUrl();
          if (url != null) received.add(url);
        }

        OneSignalService.pendingUrl.addListener(listener);
        addTearDown(() => OneSignalService.pendingUrl.removeListener(listener));

        expect(
          OneSignalService.handleNotificationPayload(
            additionalData: {'url': 'https://malicious.example/phish'},
          ),
          isFalse,
        );
        expect(received, isEmpty);

        expect(
          OneSignalService.handleNotificationPayload(
            additionalData: {'url': 'https://velinaboutiquesa.com/ar/offers'},
          ),
          isTrue,
        );
        expect(
          OneSignalService.handleNotificationPayload(
            additionalData: {'url': 'https://velinaboutiquesa.com/ar/offers'},
          ),
          isTrue,
        );
        expect(received, [
          'https://velinaboutiquesa.com/ar/offers',
          'https://velinaboutiquesa.com/ar/offers',
        ]);
      },
    );
  });

  group('NotificationPromptManager lifecycle guards', () {
    test('prompts once, opts in on grant, and persists prompted guard', () async {
      int requestCalls = 0;
      int optInCalls = 0;

      final manager = NotificationPromptManager(
        isSupportedPlatform: () => true,
        hasPermission: () => false,
        requestPermission: (fallback) async {
          expect(fallback, isTrue);
          requestCalls++;
          return true;
        },
        optIn: () async {
          optInCalls++;
        },
      );

      final firstResult = await manager.promptIfEligible();
      expect(firstResult, isTrue);
      expect(requestCalls, 1);
      expect(optInCalls, 1);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AppStrings.keyNotificationPrompted), isTrue);

      // Subsequent call must not re-prompt once recorded in SharedPreferences.
      final secondResult = await manager.promptIfEligible();
      expect(secondResult, isFalse);
      expect(requestCalls, 1);
    });

    test('does not spam user after declining notification permission', () async {
      int requestCalls = 0;
      int optInCalls = 0;

      final manager = NotificationPromptManager(
        isSupportedPlatform: () => true,
        hasPermission: () => false,
        requestPermission: (_) async {
          requestCalls++;
          return false;
        },
        optIn: () async {
          optInCalls++;
        },
      );

      expect(await manager.promptIfEligible(), isFalse);
      expect(requestCalls, 1);
      expect(optInCalls, 0);

      // Second launch must respect previous decline and never prompt again.
      expect(await manager.promptIfEligible(), isFalse);
      expect(requestCalls, 1);
      expect(optInCalls, 0);
    });

    test('skips OS dialog and ensures optIn when permission is already granted', () async {
      int requestCalls = 0;
      int optInCalls = 0;

      final manager = NotificationPromptManager(
        isSupportedPlatform: () => true,
        hasPermission: () => true,
        requestPermission: (_) async {
          requestCalls++;
          return true;
        },
        optIn: () async {
          optInCalls++;
        },
      );

      expect(await manager.promptIfEligible(), isTrue);
      expect(requestCalls, 0);
      expect(optInCalls, 1);
    });

    test('coalesces concurrent calls and no-ops on unsupported platforms', () async {
      int requestCalls = 0;
      final completer = Completer<bool>();

      final manager = NotificationPromptManager(
        isSupportedPlatform: () => true,
        hasPermission: () => false,
        requestPermission: (_) {
          requestCalls++;
          return completer.future;
        },
        optIn: () async {},
      );

      final f1 = manager.promptIfEligible();
      final f2 = manager.promptIfEligible();
      completer.complete(true);

      expect(await f1, isTrue);
      expect(await f2, isFalse);
      expect(requestCalls, 1);

      final unsupported = NotificationPromptManager(
        isSupportedPlatform: () => false,
        hasPermission: () => false,
        requestPermission: (_) async => true,
        optIn: () async {},
      );
      expect(await unsupported.promptIfEligible(), isFalse);
      expect(unsupported.schedulePrompt(), isNull);
    });
  });
}
