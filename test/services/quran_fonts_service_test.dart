import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_library/quran.dart';

const _source = 'packages/quran_library/assets/fonts/quran_fonts_qfc4';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;
  late HttpServer server;
  late List<String> requests;
  late bool truncate;
  late List<String> Function() network;

  File cached(int page) => File(
    '${docs.path}/quran_fonts_gz/QCF4_tajweed_${'$page'.padLeft(3, '0')}.ttf.gz',
  );

  setUp(() async {
    HttpOverrides.global = null;
    docs = Directory.systemTemp.createTempSync('quran_fonts_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => docs.path,
        );
    network = () => ['wifi'];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => network(),
        );
    requests = [];
    truncate = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final name = request.uri.pathSegments.last;
      requests.add(name);
      final bytes = File('$_source/$name').readAsBytesSync();
      request.response.add(truncate ? bytes.sublist(0, 5000) : bytes);
      await request.response.close();
    });
    QuranFontsService.baseUrl = 'http://127.0.0.1:${server.port}';
    await QuranFontsService.clearCache();
  });

  tearDown(() async {
    await server.close(force: true);
    await QuranFontsService.clearCache();
    docs.deleteSync(recursive: true);
  });

  test('downloads only the nearby pages and caches them compressed', () async {
    await QuranFontsService.ensurePagesLoaded(1, radius: 1);

    expect(requests, hasLength(2));
    expect(QuranFontsService.isPageReady(1), isTrue);
    expect(
      cached(1).readAsBytesSync(),
      File('$_source/QCF4_tajweed_001.ttf.gz').readAsBytesSync(),
    );
  });

  test('a failed page is reported, not cached, and can be retried', () async {
    truncate = true;
    await QuranFontsService.ensurePagesLoaded(1, radius: 0);
    expect(QuranFontsService.isPageReady(1), isFalse);
    expect(QuranFontsService.hasPageFailed(1), isTrue);
    expect(cached(1).existsSync(), isFalse);

    QuranFontsService.clearFailure(1);
    expect(QuranFontsService.hasPageFailed(1), isFalse);

    truncate = false;
    await QuranFontsService.ensurePagesLoaded(1, radius: 0);
    expect(QuranFontsService.isPageReady(1), isTrue);
    expect(QuranFontsService.hasPageFailed(1), isFalse);
  });

  test('on Wi-Fi the whole Quran is saved, each page fetched once', () async {
    await Future.wait([
      QuranFontsService.downloadRemainingOnWifi(),
      QuranFontsService.downloadRemainingOnWifi(),
      QuranFontsService.ensurePagesLoaded(2, radius: 1),
    ]);

    expect(requests, hasLength(604));
    expect(requests.toSet(), hasLength(604));
    expect(cached(604).existsSync(), isTrue);
    expect(QuranFontsService.loadedCount, 3);

    await QuranFontsService.downloadRemainingOnWifi();
    expect(requests, hasLength(604));
  });

  test('no background download on mobile data, stops when Wi-Fi drops', () async {
    network = () => ['mobile'];
    await QuranFontsService.downloadRemainingOnWifi();
    expect(requests, isEmpty);

    network = () => requests.length < 8 ? ['wifi'] : ['mobile'];
    await QuranFontsService.downloadRemainingOnWifi();
    expect(requests, hasLength(8));
  });

  test('background download gives up when every download fails', () async {
    truncate = true;
    await QuranFontsService.downloadRemainingOnWifi();
    expect(requests, hasLength(4));
    expect(cached(1).existsSync(), isFalse);
  });

  test('converts the old unpacked cache without downloading', () async {
    final font = gzip.decode(
      File('$_source/QCF4_tajweed_003.ttf.gz').readAsBytesSync(),
    );
    File('${docs.path}/quran_fonts_cache/page3.ttf')
      ..createSync(recursive: true)
      ..writeAsBytesSync(font);

    await QuranFontsService.ensurePagesLoaded(3, radius: 0);

    expect(QuranFontsService.isPageReady(3), isTrue);
    expect(requests, isEmpty);
    expect(gzip.decode(cached(3).readAsBytesSync()), font);
    expect(Directory('${docs.path}/quran_fonts_cache').existsSync(), isFalse);
  });
}
