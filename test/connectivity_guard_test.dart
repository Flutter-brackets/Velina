import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/features/webview/cubit/webview_cubit.dart';
import 'package:velina/features/webview/services/connectivity_guard.dart';
import 'package:velina/features/webview/services/webview_offline_delegate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConnectivityGuard', () {
    test('ignores transient drops shorter than debounce window', () async {
      final streamCtrl = StreamController<List<ConnectivityResult>>.broadcast();
      var currentResults = [ConnectivityResult.wifi];
      var probeCalls = 0;

      final guard = ConnectivityGuard(
        offlineDebounce: const Duration(milliseconds: 120),
        streamFactory: () => streamCtrl.stream,
        checkConnectivity: () async => currentResults,
        reachabilityProbe: () async {
          probeCalls++;
          return false;
        },
      );

      final emissions = <bool>[];
      final sub = guard.onOfflineChanged.listen(emissions.add);
      addTearDown(() async {
        await sub.cancel();
        await guard.dispose();
        await streamCtrl.close();
      });

      guard.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Drop Wi-Fi briefly, then recover on mobile before debounce fires.
      currentResults = [ConnectivityResult.none];
      streamCtrl.add(currentResults);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      currentResults = [ConnectivityResult.mobile];
      streamCtrl.add(currentResults);
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(guard.isOffline, isFalse);
      expect(emissions, isEmpty);
      expect(probeCalls, 0);
    });

    test('emits offline after debounce when reachability probe fails, then recovers online', () async {
      final streamCtrl = StreamController<List<ConnectivityResult>>.broadcast();
      var currentResults = [ConnectivityResult.wifi];
      var reachable = true;

      final guard = ConnectivityGuard(
        offlineDebounce: const Duration(milliseconds: 80),
        streamFactory: () => streamCtrl.stream,
        checkConnectivity: () async => currentResults,
        reachabilityProbe: () async => reachable,
      );

      final emissions = <bool>[];
      final sub = guard.onOfflineChanged.listen(emissions.add);
      addTearDown(() async {
        await sub.cancel();
        await guard.dispose();
        await streamCtrl.close();
      });

      guard.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Sustained drop with no reachability
      final offlineFuture = guard.onOfflineChanged.firstWhere((v) => v);
      reachable = false;
      currentResults = [ConnectivityResult.none];
      streamCtrl.add(currentResults);

      await offlineFuture.timeout(const Duration(seconds: 2));
      expect(guard.isOffline, isTrue);
      expect(emissions, [true]);

      // Network returns and probe succeeds
      final onlineFuture = guard.onOfflineChanged.firstWhere((v) => !v);
      reachable = true;
      currentResults = [ConnectivityResult.wifi];
      streamCtrl.add(currentResults);

      await onlineFuture.timeout(const Duration(seconds: 2));
      expect(guard.isOffline, isFalse);
      expect(emissions, [true, false]);
    });

    test('does not emit offline if reachability probe still succeeds after debounce', () async {
      final streamCtrl = StreamController<List<ConnectivityResult>>.broadcast();
      var currentResults = [ConnectivityResult.wifi];

      final guard = ConnectivityGuard(
        offlineDebounce: const Duration(milliseconds: 60),
        streamFactory: () => streamCtrl.stream,
        checkConnectivity: () async => currentResults,
        reachabilityProbe: () async => true,
      );

      final emissions = <bool>[];
      final sub = guard.onOfflineChanged.listen(emissions.add);
      addTearDown(() async {
        await sub.cancel();
        await guard.dispose();
        await streamCtrl.close();
      });

      guard.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      currentResults = [ConnectivityResult.none];
      streamCtrl.add(currentResults);

      await Future<void>.delayed(const Duration(milliseconds: 110));
      expect(guard.isOffline, isFalse);
      expect(emissions, isEmpty);
    });
  });

  group('WebviewOfflineDelegate', () {
    test('switches Android cache mode dynamically and updates WebViewCubit', () async {
      final streamCtrl = StreamController<List<ConnectivityResult>>.broadcast();
      var currentResults = [ConnectivityResult.wifi];
      var reachable = true;
      final appliedModes = <bool>[];

      final guard = ConnectivityGuard(
        offlineDebounce: const Duration(milliseconds: 60),
        streamFactory: () => streamCtrl.stream,
        checkConnectivity: () async => currentResults,
        reachabilityProbe: () async => reachable,
      );
      final cubit = WebViewCubit(reachabilityProbe: () async => reachable);
      final delegate = WebviewOfflineDelegate(
        cubit: cubit,
        guard: guard,
        applyCacheMode: (_, {required bool isOffline, bool isTablet = false}) async {
          appliedModes.add(isOffline);
        },
      );

      addTearDown(() async {
        await delegate.dispose();
        await guard.dispose();
        await cubit.close();
        await streamCtrl.close();
      });

      delegate.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Go offline
      final offlineStateFuture = cubit.stream.firstWhere((s) => s.isOffline);
      reachable = false;
      currentResults = [ConnectivityResult.none];
      streamCtrl.add(currentResults);
      await offlineStateFuture.timeout(const Duration(seconds: 2));

      expect(cubit.state.isOffline, isTrue);
      expect(appliedModes, [true]);

      // Main-frame failure while offline preserves failedUrl
      await delegate.handleReceivedError(
        request: WebResourceRequest(
          url: WebUri('https://velinaboutiquesa.com/ar/product/123'),
          isForMainFrame: true,
        ),
        error: WebResourceError(
          type: WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
          description: 'net::ERR_INTERNET_DISCONNECTED',
        ),
      );
      expect(
        cubit.state.failedUrl,
        'https://velinaboutiquesa.com/ar/product/123',
      );

      // Manual retry while still unreachable stays offline
      expect(await delegate.retry(), isFalse);
      expect(cubit.state.isOffline, isTrue);

      // Restore internet and retry
      reachable = true;
      expect(await delegate.retry(), isTrue);
      expect(cubit.state.isOffline, isFalse);
      expect(cubit.state.failedUrl, isNull);
      expect(appliedModes.last, isFalse);
    });
  });
}
