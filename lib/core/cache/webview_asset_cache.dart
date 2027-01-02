import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

typedef AssetHttpFetcher = Future<Uint8List?> Function(Uri uri);

class _CacheEntry {
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final int cachedAtMs;
  int lastAccessedMs;

  _CacheEntry({
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.cachedAtMs,
    required this.lastAccessedMs,
  });
}

/// Fail-safe Android local disk cache for immutable static Salla CDN media/font
/// assets plus empty-204 blocking for non-essential ad/heatmap bloat domains.
///
/// Safety guarantees:
/// - NEVER intercepts HTML, JS, CSS, XHR/fetch, `/cart`, `/checkout`, `/auth`,
///   non-GET requests, Meta/Facebook Pixel (`connect.facebook.net`), reCAPTCHA,
///   or any payment/shipping host.
/// - Returns `null` immediately on any cache miss, mismatch, error, or timeout
///   so first-load speed never stalls and WebView always falls back cleanly.
/// - Capped at 80 MB with 7-day TTL and LRU eviction using pure `dart:io`.
class WebviewAssetCache {
  WebviewAssetCache._({
    this._cacheRoot,
    this.maxCacheBytes = defaultMaxCacheBytes,
    this.maxSingleFileBytes = defaultMaxSingleFileBytes,
    this.ttl = defaultTtl,
    this.fetchTimeout = defaultFetchTimeout,
    this.maxConcurrentFetches = defaultMaxConcurrentFetches,
    this._httpFetcher,
    int Function()? nowMs,
  }) : _nowMs = nowMs ?? _defaultNowMs;

  @visibleForTesting
  factory WebviewAssetCache.forTesting({
    required Directory cacheRoot,
    int maxCacheBytes = defaultMaxCacheBytes,
    int maxSingleFileBytes = defaultMaxSingleFileBytes,
    Duration ttl = defaultTtl,
    Duration fetchTimeout = defaultFetchTimeout,
    int maxConcurrentFetches = defaultMaxConcurrentFetches,
    AssetHttpFetcher? httpFetcher,
    int Function()? nowMs,
  }) {
    return WebviewAssetCache._(
      cacheRoot: cacheRoot,
      maxCacheBytes: maxCacheBytes,
      maxSingleFileBytes: maxSingleFileBytes,
      ttl: ttl,
      fetchTimeout: fetchTimeout,
      maxConcurrentFetches: maxConcurrentFetches,
      httpFetcher: httpFetcher,
      nowMs: nowMs,
    );
  }

  static final WebviewAssetCache instance = WebviewAssetCache._();

  static const int defaultMaxCacheBytes = 80 * 1024 * 1024; // 80 MB
  static const int defaultMaxSingleFileBytes = 5 * 1024 * 1024; // 5 MB
  static const Duration defaultTtl = Duration(days: 7);
  static const Duration defaultFetchTimeout = Duration(seconds: 4);
  static const int defaultMaxConcurrentFetches = 4;

  /// Strict host allowlist for immutable static CDN images and fonts.
  static const Set<String> allowedAssetHosts = {
    'cdn.salla.sa',
    'cdn.assets.salla.network',
    'cdn.salla.cloud',
    'fonts.gstatic.com',
  };

  /// Strict extension -> MIME allowlist (never HTML, JS, CSS, JSON, or APIs).
  static const Map<String, String> allowedExtensions = {
    '.webp': 'image/webp',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.png': 'image/png',
    '.woff2': 'font/woff2',
    '.woff': 'font/woff',
  };

  /// Non-essential ad/heatmap bloat domains blocked with an empty 204 response.
  /// Explicitly NEVER blocks `connect.facebook.net`, Salla, Google Fonts,
  /// reCAPTCHA, or any payment/shipping provider.
  static const Set<String> blockedBloatHosts = {
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'hotjar.com',
    'clarity.ms',
  };

  static const List<String> _excludedPathPrefixes = [
    '/cart',
    '/checkout',
    '/auth',
    '/login',
    '/oauth',
    '/payment',
    '/api',
  ];

  static int _defaultNowMs() => DateTime.now().millisecondsSinceEpoch;

  final Directory? _cacheRoot;
  final int maxCacheBytes;
  final int maxSingleFileBytes;
  final Duration ttl;
  final Duration fetchTimeout;
  final int maxConcurrentFetches;
  final AssetHttpFetcher? _httpFetcher;
  final int Function() _nowMs;

  final LinkedHashMap<String, _CacheEntry> _index =
      LinkedHashMap<String, _CacheEntry>();
  final Set<String> _inFlightKeys = <String>{};

  Directory? _cacheDir;
  Future<void>? _initFuture;
  bool _initialized = false;
  int _totalBytes = 0;
  int _activeFetches = 0;
  HttpClient? _httpClient;

  @visibleForTesting
  int get entryCount => _index.length;

  @visibleForTesting
  int get totalBytes => _totalBytes;

  static bool _matchesHostOrSubdomain(String host, String domain) =>
      host == domain || host.endsWith('.$domain');

  /// Returns `true` ONLY for non-essential ad/heatmap bloat hosts or the
  /// Moatmt floating WhatsApp widget script (`moatmt.sa/widget.js`).
  static bool isBlockedBloatUri(Uri? uri) {
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;

    for (final domain in blockedBloatHosts) {
      if (_matchesHostOrSubdomain(host, domain)) return true;
    }

    // Block only the floating WhatsApp widget script (never wa.me / whatsapp links).
    if (_matchesHostOrSubdomain(host, 'moatmt.sa')) {
      final path = uri.path.toLowerCase();
      if (path.contains('widget.js')) return true;
    }

    return false;
  }

  /// Resolves the MIME type if [request] is a strictly cacheable immutable
  /// static GET media/font asset on the Salla CDN / Google Fonts allowlist;
  /// otherwise returns `null`.
  static String? resolveCacheableMimeType(WebResourceRequest request) {
    if (request.isForMainFrame == true) return null;
    final method = (request.method ?? 'GET').toUpperCase();
    if (method != 'GET') return null;

    final uri = request.url;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;

    final host = uri.host.toLowerCase();
    if (!allowedAssetHosts.contains(host)) return null;

    final path = uri.path.toLowerCase();
    if (path.isEmpty) return null;
    for (final prefix in _excludedPathPrefixes) {
      if (path == prefix ||
          path.startsWith('$prefix/') ||
          path.contains('$prefix/')) {
        return null;
      }
    }

    for (final entry in allowedExtensions.entries) {
      if (path.endsWith(entry.key)) return entry.value;
    }
    return null;
  }

  static String _extensionForMime(String mime) {
    for (final entry in allowedExtensions.entries) {
      if (entry.value == mime) return entry.key;
    }
    return '.bin';
  }

  static String? _mimeForFileName(String fileName) {
    final lower = fileName.toLowerCase();
    for (final entry in allowedExtensions.entries) {
      if (lower.endsWith(entry.key)) return entry.value;
    }
    return null;
  }

  /// Deterministic, collision-resistant 64-bit FNV-1a file key (pure Dart).
  static String cacheKeyForUrl(String url, String mimeType) {
    var h1 = 0x811c9dc5;
    var h2 = 0x01000193;
    final units = url.codeUnits;
    for (var i = 0; i < units.length; i++) {
      final c = units[i];
      h1 ^= c;
      h1 = (h1 * 0x01000193) & 0xffffffff;
      h2 ^= (c + i);
      h2 = (h2 * 0x01000193) & 0xffffffff;
    }
    final hex1 = h1.toRadixString(16).padLeft(8, '0');
    final hex2 = h2.toRadixString(16).padLeft(8, '0');
    final ext = _extensionForMime(mimeType);
    return '$hex1${hex2}_${units.length}$ext';
  }

  static WebResourceResponse _empty204Response() => WebResourceResponse(
    contentType: 'text/plain',
    contentEncoding: 'utf-8',
    statusCode: 204,
    reasonPhrase: 'No Content',
    headers: const {'Access-Control-Allow-Origin': '*'},
    data: Uint8List(0),
  );

  /// Initializes the local cache directory and loads the O(1) in-memory index
  /// asynchronously, pruning expired or excess files safely.
  Future<void> ensureInitialized() {
    if (_initialized) return Future<void>.value();
    return _initFuture ??= _init();
  }

  Future<void> _init() async {
    try {
      final root = _cacheRoot ?? Directory.systemTemp;
      final dir = Directory(
        '${root.path}${Platform.pathSeparator}velina_asset_cache',
      );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;

      final now = _nowMs();
      final ttlMs = ttl.inMilliseconds;
      final discovered = <_CacheEntry>[];

      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : entity.path.split(Platform.pathSeparator).last;

        if (name.endsWith('.tmp')) {
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }

        final mime = _mimeForFileName(name);
        if (mime == null) continue;

        try {
          final stat = await entity.stat();
          final modifiedMs = stat.modified.millisecondsSinceEpoch;
          if (stat.size <= 0 ||
              stat.size > maxSingleFileBytes ||
              now - modifiedMs > ttlMs) {
            await entity.delete();
            continue;
          }
          discovered.add(
            _CacheEntry(
              fileName: name,
              mimeType: mime,
              sizeBytes: stat.size,
              cachedAtMs: modifiedMs,
              lastAccessedMs: modifiedMs,
            ),
          );
        } catch (_) {}
      }

      // Oldest first so LinkedHashMap head holds least-recently-used items.
      discovered.sort((a, b) => a.lastAccessedMs.compareTo(b.lastAccessedMs));
      _index.clear();
      _totalBytes = 0;
      for (final entry in discovered) {
        _index[entry.fileName] = entry;
        _totalBytes += entry.sizeBytes;
      }

      await _evictIfNeeded();
      _initialized = true;
    } catch (_) {
      _initialized = false;
      _initFuture = null;
    }
  }

  /// Android `shouldInterceptRequest` handler.
  ///
  /// 1. Blocks non-essential ad/heatmap bloat & Moatmt widget script with 204.
  /// 2. Serves immutable static CDN media/fonts from disk cache on hit.
  /// 3. Returns `null` immediately on miss (populating cache asynchronously)
  ///    and on all non-matching requests or errors.
  Future<WebResourceResponse?> shouldInterceptRequest(
    InAppWebViewController? controller,
    WebResourceRequest request,
  ) async {
    try {
      // 1. Block non-essential ad/heatmap bloat and Moatmt floating widget script.
      if (request.isForMainFrame != true && isBlockedBloatUri(request.url)) {
        return _empty204Response();
      }

      // 2. Strictly filter to immutable static GET media/font assets.
      final mimeType = resolveCacheableMimeType(request);
      if (mimeType == null) return null;

      // 3. Lazy init without stalling the first frame or request.
      if (!_initialized) {
        unawaited(ensureInitialized());
        return null;
      }

      final urlStr = request.url.toString();
      final key = cacheKeyForUrl(urlStr, mimeType);
      final entry = _index[key];
      final dir = _cacheDir;

      if (entry == null || dir == null) {
        // Cache miss: return null immediately (0ms stall) and populate async.
        unawaited(_populateInBackground(request.url, key, mimeType));
        return null;
      }

      final now = _nowMs();
      if (now - entry.cachedAtMs > ttl.inMilliseconds) {
        unawaited(_deleteEntry(key));
        unawaited(_populateInBackground(request.url, key, mimeType));
        return null;
      }

      final file = File('${dir.path}${Platform.pathSeparator}${entry.fileName}');
      if (!await file.exists()) {
        _removeFromIndex(key);
        unawaited(_populateInBackground(request.url, key, mimeType));
        return null;
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        unawaited(_deleteEntry(key));
        return null;
      }

      // Refresh LRU order in O(1).
      entry.lastAccessedMs = now;
      _index.remove(key);
      _index[key] = entry;

      return WebResourceResponse(
        contentType: entry.mimeType,
        statusCode: 200,
        reasonPhrase: 'OK',
        headers: const {
          'Access-Control-Allow-Origin': '*',
          'Cache-Control': 'public, max-age=604800, immutable',
        },
        data: bytes,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _populateInBackground(
    Uri uri,
    String key,
    String mimeType,
  ) async {
    if (!_initialized || _cacheDir == null) return;
    if (_inFlightKeys.contains(key)) return;
    if (_activeFetches >= maxConcurrentFetches) return;

    _inFlightKeys.add(key);
    _activeFetches++;
    try {
      final bytes = await (_httpFetcher != null
          ? _httpFetcher(uri)
          : _downloadAsset(uri));
      if (bytes == null ||
          bytes.isEmpty ||
          bytes.length > maxSingleFileBytes) {
        return;
      }
      await _writeEntry(key, mimeType, bytes);
    } catch (_) {
      // Fail-safe: silently ignore background prefetch failures.
    } finally {
      _inFlightKeys.remove(key);
      _activeFetches--;
    }
  }

  Future<Uint8List?> _downloadAsset(Uri uri) async {
    try {
      final client = _httpClient ??= HttpClient()
        ..connectionTimeout = fetchTimeout
        ..idleTimeout = const Duration(seconds: 15);
      final req = await client.getUrl(uri).timeout(fetchTimeout);
      req.followRedirects = true;
      req.maxRedirects = 3;
      final res = await req.close().timeout(fetchTimeout);
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        return null;
      }
      if (res.contentLength > maxSingleFileBytes) {
        await res.drain<void>();
        return null;
      }

      final builder = BytesBuilder(copy: false);
      var received = 0;
      await for (final chunk in res.timeout(fetchTimeout)) {
        received += chunk.length;
        if (received > maxSingleFileBytes) return null;
        builder.add(chunk);
      }
      return builder.takeBytes();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeEntry(
    String key,
    String mimeType,
    Uint8List bytes,
  ) async {
    final dir = _cacheDir;
    if (dir == null) return;
    final tmpFile = File('${dir.path}${Platform.pathSeparator}$key.tmp');
    final targetFile = File('${dir.path}${Platform.pathSeparator}$key');
    try {
      await tmpFile.writeAsBytes(bytes, flush: false);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);

      final now = _nowMs();
      _removeFromIndex(key);
      _index[key] = _CacheEntry(
        fileName: key,
        mimeType: mimeType,
        sizeBytes: bytes.length,
        cachedAtMs: now,
        lastAccessedMs: now,
      );
      _totalBytes += bytes.length;
      await _evictIfNeeded();
    } catch (_) {
      try {
        if (await tmpFile.exists()) await tmpFile.delete();
      } catch (_) {}
    }
  }

  void _removeFromIndex(String key) {
    final existing = _index.remove(key);
    if (existing != null) {
      _totalBytes = (_totalBytes - existing.sizeBytes).clamp(0, 1 << 62);
    }
  }

  Future<void> _deleteEntry(String key) async {
    _removeFromIndex(key);
    final dir = _cacheDir;
    if (dir == null) return;
    try {
      final file = File('${dir.path}${Platform.pathSeparator}$key');
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _evictIfNeeded() async {
    if (_totalBytes <= maxCacheBytes) return;
    final targetBytes = (maxCacheBytes * 0.85).floor();
    final dir = _cacheDir;
    while (_totalBytes > targetBytes && _index.isNotEmpty) {
      final oldestKey = _index.keys.first;
      final oldest = _index.remove(oldestKey);
      if (oldest == null) break;
      _totalBytes = (_totalBytes - oldest.sizeBytes).clamp(0, 1 << 62);
      if (dir != null) {
        try {
          final file = File('${dir.path}${Platform.pathSeparator}${oldest.fileName}');
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  @visibleForTesting
  Future<void> dispose() async {
    _httpClient?.close(force: true);
    _httpClient = null;
  }
}
