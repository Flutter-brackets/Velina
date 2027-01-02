import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velina/core/cache/webview_asset_cache.dart';

WebResourceRequest _req(
  String url, {
  String method = 'GET',
  bool isForMainFrame = false,
}) {
  return WebResourceRequest(
    url: WebUri(url),
    method: method,
    isForMainFrame: isForMainFrame,
  );
}

void main() {
  group('WebviewAssetCache allowlists & bloat blocking', () {
    test('blocks ONLY non-essential ad/heatmap bloat and moatmt widget.js with 204', () async {
      final tempDir = await Directory.systemTemp.createTemp('velina_bloat_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final cache = WebviewAssetCache.forTesting(cacheRoot: tempDir);
      await cache.ensureInitialized();

      for (final blocked in [
        'https://googleads.g.doubleclick.net/pagead/id',
        'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',
        'https://www.googleadservices.com/pagead/conversion.js',
        'https://static.hotjar.com/c/hotjar-1234.js',
        'https://www.clarity.ms/tag/abc123',
        'https://moatmt.sa/widget.js?v=04',
      ]) {
        final res = await cache.shouldInterceptRequest(null, _req(blocked));
        expect(res, isNotNull, reason: 'Expected 204 block for $blocked');
        expect(res!.statusCode, 204, reason: 'Expected 204 for $blocked');
        expect(res.data, isEmpty);
      }

      // NEVER block Facebook Pixel, Salla, Google Fonts CSS, reCAPTCHA, WhatsApp deep links, or payments.
      for (final allowed in [
        'https://connect.facebook.net/en_US/fbevents.js',
        'https://velinaboutiquesa.com/ar',
        'https://velinaboutiquesa.com/ar/cart',
        'https://velinaboutiquesa.com/ar/checkout',
        'https://checkout.salla.sa/session',
        'https://checkout.tabby.ai/pay',
        'https://checkout.tamara.co/pay',
        'https://www.google.com/recaptcha/api.js',
        'https://fonts.googleapis.com/css2?family=Cairo',
        'https://wa.me/966511044320',
        'https://api.whatsapp.com/send?phone=966511044320',
      ]) {
        final res = await cache.shouldInterceptRequest(null, _req(allowed));
        expect(res, isNull, reason: 'Must NEVER block or intercept $allowed');
      }
    });

    test('never intercepts HTML, JS, CSS, JSON, non-GET, main-frame, or /cart /checkout /auth paths', () {
      for (final nonCacheable in [
        _req('https://cdn.salla.sa/product/banner.webp', isForMainFrame: true),
        _req('https://cdn.salla.sa/product/banner.webp', method: 'POST'),
        _req('https://cdn.salla.sa/product/app.js'),
        _req('https://cdn.salla.sa/product/style.css'),
        _req('https://cdn.salla.sa/product/index.html'),
        _req('https://cdn.salla.sa/cart/image.webp'),
        _req('https://cdn.salla.sa/checkout/logo.png'),
        _req('https://cdn.salla.sa/auth/avatar.jpg'),
        _req('https://velinaboutiquesa.com/ar/image.webp'),
        _req('https://cdn.assets.salla.network/static/js/app.js'),
        _req('https://fonts.gstatic.com/s/font.css'),
      ]) {
        expect(
          WebviewAssetCache.resolveCacheableMimeType(nonCacheable),
          isNull,
          reason: 'Should not cache ${nonCacheable.url} (${nonCacheable.method})',
        );
      }
    });

    test('resolves exact MIME types for allowed static CDN hosts and extensions', () {
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://cdn.salla.sa/abc/item.webp?w=600'),
        ),
        'image/webp',
      );
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://cdn.assets.salla.network/img/hero.jpg'),
        ),
        'image/jpeg',
      );
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://cdn.salla.cloud/media/pic.jpeg'),
        ),
        'image/jpeg',
      );
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://cdn.salla.sa/icons/logo.png'),
        ),
        'image/png',
      );
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://fonts.gstatic.com/s/ibmplexsansarabic/v11/font.woff2'),
        ),
        'font/woff2',
      );
      expect(
        WebviewAssetCache.resolveCacheableMimeType(
          _req('https://fonts.gstatic.com/s/ibmplexsansarabic/v11/font.woff'),
        ),
        'font/woff',
      );
    });
  });

  group('WebviewAssetCache disk persistence, TTL & LRU eviction', () {
    test('returns null immediately on miss, populates asynchronously, and serves cached MIME + CORS on hit', () async {
      final tempDir = await Directory.systemTemp.createTemp('velina_hit_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final sampleBytes = Uint8List.fromList([82, 73, 70, 70, 1, 2, 3, 4]);
      var fetchCalls = 0;

      final cache = WebviewAssetCache.forTesting(
        cacheRoot: tempDir,
        httpFetcher: (_) async {
          fetchCalls++;
          return sampleBytes;
        },
      );
      await cache.ensureInitialized();

      final request = _req('https://cdn.salla.sa/img/bag_01.webp');

      // 1. Miss -> returns null immediately (0ms stall) and kicks off async fetch.
      final miss = await cache.shouldInterceptRequest(null, request);
      expect(miss, isNull);

      // Wait briefly for background write to finish.
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(fetchCalls, 1);
      expect(cache.entryCount, 1);

      // 2. Hit -> serves local disk bytes with exact MIME and CORS header.
      final hit = await cache.shouldInterceptRequest(null, request);
      expect(hit, isNotNull);
      expect(hit!.statusCode, 200);
      expect(hit.contentType, 'image/webp');
      expect(hit.headers?['Access-Control-Allow-Origin'], '*');
      expect(hit.data, sampleBytes);
      expect(fetchCalls, 1);
    });

    test('expires entries older than 7-day TTL and evicts least-recently-used entries past cap', () async {
      final tempDir = await Directory.systemTemp.createTemp('velina_lru_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      var fakeNowMs = 1700000000000;
      final payload = Uint8List(60); // 60 bytes per asset

      final cache = WebviewAssetCache.forTesting(
        cacheRoot: tempDir,
        maxCacheBytes: 150, // Allows at most 2 items (120B); 3rd item (180B) triggers LRU eviction.
        ttl: const Duration(days: 7),
        httpFetcher: (_) async => payload,
        nowMs: () => fakeNowMs,
      );
      await cache.ensureInitialized();

      final reqA = _req('https://cdn.salla.sa/a.webp');
      final reqB = _req('https://cdn.salla.sa/b.webp');
      final reqC = _req('https://cdn.salla.sa/c.webp');

      // Populate A, then B.
      await cache.shouldInterceptRequest(null, reqA);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      fakeNowMs += 1000;
      await cache.shouldInterceptRequest(null, reqB);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cache.entryCount, 2);

      // Touch A so B becomes least-recently-used.
      fakeNowMs += 1000;
      final hitA = await cache.shouldInterceptRequest(null, reqA);
      expect(hitA, isNotNull);

      // Populate C -> total becomes 180B > 150B cap -> B (LRU) is evicted.
      fakeNowMs += 1000;
      await cache.shouldInterceptRequest(null, reqC);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cache.totalBytes, lessThanOrEqualTo(150));
      expect(await cache.shouldInterceptRequest(null, reqA), isNotNull);
      expect(await cache.shouldInterceptRequest(null, reqC), isNotNull);

      // Advance clock past 7-day TTL -> A expires and returns null (triggers refresh).
      fakeNowMs += const Duration(days: 8).inMilliseconds;
      final expiredA = await cache.shouldInterceptRequest(null, reqA);
      expect(expiredA, isNull);
      // Let background refresh settle before Windows tempDir teardown deletes files.
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    test('fails safely to null if background fetcher throws', () async {
      final tempDir = await Directory.systemTemp.createTemp('velina_err_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final cache = WebviewAssetCache.forTesting(
        cacheRoot: tempDir,
        httpFetcher: (_) => Future<Uint8List?>.error(Exception('boom')),
      );
      await cache.ensureInitialized();

      final res = await cache.shouldInterceptRequest(
        null,
        _req('https://cdn.salla.sa/fail.png'),
      );
      expect(res, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cache.entryCount, 0);
    });
  });
}
