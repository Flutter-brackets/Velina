import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/app_urls.dart';

typedef ConnectivityStreamFactory = Stream<List<ConnectivityResult>> Function();
typedef ConnectivityCheckFn = Future<List<ConnectivityResult>> Function();
typedef ReachabilityProbeFn = Future<bool> Function();

/// Debounced connectivity monitor backed by a real lightweight TCP reachability
/// probe so transient Wi-Fi/cellular switches never flash an offline screen.
class ConnectivityGuard {
  final Duration offlineDebounce;
  final ConnectivityStreamFactory _streamFactory;
  final ConnectivityCheckFn _checkConnectivity;
  final ReachabilityProbeFn _reachabilityProbe;

  final StreamController<bool> _offlineController =
      StreamController<bool>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _offlineDebounceTimer;
  bool _isOffline = false;
  bool _started = false;
  bool _disposed = false;

  ConnectivityGuard({
    this.offlineDebounce = const Duration(milliseconds: 1500),
    ConnectivityStreamFactory? streamFactory,
    ConnectivityCheckFn? checkConnectivity,
    ReachabilityProbeFn? reachabilityProbe,
  }) : _streamFactory =
           streamFactory ?? (() => Connectivity().onConnectivityChanged),
       _checkConnectivity =
           checkConnectivity ?? (() => Connectivity().checkConnectivity()),
       _reachabilityProbe = reachabilityProbe ?? defaultReachabilityProbe;

  /// Current debounced offline status (`true` when confirmed unreachable).
  bool get isOffline => _isOffline;

  /// Broadcast stream emitting `true` when confirmed offline and `false` when
  /// back online.
  Stream<bool> get onOfflineChanged => _offlineController.stream;

  /// Lightweight TCP handshake to the Velina storefront (`443`) to verify real
  /// upstream internet reachability without downloading page payloads or
  /// relying on stale OS DNS caches.
  static Future<bool> defaultReachabilityProbe({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (kIsWeb) return true;
    Socket? socket;
    try {
      socket = await Socket.connect(
        AppUrls.storeHost,
        443,
        timeout: timeout,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  static bool _hasActiveInterface(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// Begins observing connectivity transitions without blocking app startup.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    try {
      _subscription = _streamFactory().listen(
        _onConnectivityChanged,
        onError: (_) {},
      );
    } catch (_) {
      // Safe fallback in test environments without connectivity plugin binding.
    }
    unawaited(checkNow());
  }

  /// Evaluates current reachability immediately (used on startup and manual retry).
  Future<bool> hasInternetReachability() async {
    try {
      return await _reachabilityProbe();
    } catch (_) {
      return false;
    }
  }

  /// Checks interface state and reconciles offline status cleanly.
  Future<bool> checkNow() async {
    if (_disposed) return !_isOffline;
    List<ConnectivityResult> results;
    try {
      results = await _checkConnectivity();
    } catch (_) {
      return !_isOffline;
    }
    if (_disposed) return !_isOffline;

    if (!_hasActiveInterface(results)) {
      final reachable = await hasInternetReachability();
      if (!_disposed) _emitOffline(!reachable);
      return reachable;
    }

    if (_isOffline) {
      final reachable = await hasInternetReachability();
      if (!_disposed && reachable) _emitOffline(false);
      return reachable;
    }
    return true;
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    if (_disposed) return;
    if (!_hasActiveInterface(results)) {
      // Wait for debounce window before verifying reachability so brief
      // Wi-Fi <-> cellular handoffs never flash OfflineScreen.
      _offlineDebounceTimer?.cancel();
      _offlineDebounceTimer = Timer(offlineDebounce, _confirmOffline);
      return;
    }

    // Interface restored: immediately cancel any pending offline transition.
    _offlineDebounceTimer?.cancel();
    _offlineDebounceTimer = null;

    if (_isOffline) {
      unawaited(_confirmOnline());
    }
  }

  Future<void> _confirmOffline() async {
    if (_disposed) return;
    _offlineDebounceTimer = null;

    try {
      final current = await _checkConnectivity();
      if (_disposed) return;
      if (_hasActiveInterface(current)) {
        final reachable = await hasInternetReachability();
        if (!_disposed && reachable) {
          _emitOffline(false);
          return;
        }
      }
    } catch (_) {}

    final reachable = await hasInternetReachability();
    if (_disposed) return;
    _emitOffline(!reachable);
  }

  Future<void> _confirmOnline() async {
    final reachable = await hasInternetReachability();
    if (_disposed) return;
    if (reachable) {
      _emitOffline(false);
    }
  }

  void _emitOffline(bool offline) {
    if (_disposed || _isOffline == offline) return;
    _isOffline = offline;
    if (!_offlineController.isClosed) {
      _offlineController.add(offline);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _offlineDebounceTimer?.cancel();
    _offlineDebounceTimer = null;
    await _subscription?.cancel();
    _subscription = null;
    if (!_offlineController.isClosed) {
      await _offlineController.close();
    }
  }
}
