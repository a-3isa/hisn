part of '/quran.dart';

/// خدمة تحميل كسول (lazy) وتسجيل خطوط QCF4 المضغوطة (tajweed).
///
/// الخطوط غير مضمّنة في التطبيق (~69 MB): تُنزَّل كل صفحة كملف `.ttf.gz` عند
/// الحاجة وتُحفظ مضغوطة على القرص، ثم تُسجَّل عبر [loadFontFromList].
class QuranFontsService {
  QuranFontsService._();

  static const int _totalPages = 604;

  /// الصفحات المحمّلة في هذا التشغيل (1-based).
  static final Set<int> _loadedPages = {};

  /// Futures لمنع تكرار تحميل نفس الصفحة عند الاستدعاء المتزامن.
  static final Map<int, Future<void>> _pageLoadFutures = {};

  /// الصفحات التي فشل آخر تحميل لها (1-based).
  static final Set<int> _failedPages = {};

  /// مجلد الخطوط المضغوطة (يُهيّأ مرة واحدة).
  static Future<Directory?>? _cacheDirFuture;

  /// التنزيلات الجارية: تمنع القراءة والتنزيل الخلفي من كتابة نفس الملف معًا.
  static final Map<int, Future<Uint8List>> _downloads = {};

  static Future<void>? _backgroundDownload;

  /// The app's public GitHub repo, pinned to a commit so the files never change.
  /// The repo must stay public and this commit must stay in its history.
  @visibleForTesting
  static String baseUrl =
      'https://raw.githubusercontent.com/a-3isa/hisn/95326a870718a5bf3d98558eeea1e4bb40c2d742/packages/quran_library/assets/fonts/quran_fonts_qfc4';

  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    responseType: ResponseType.bytes,
  ));

  /// هل الصفحة المحددة جاهزة للعرض؟ (1-based)
  static bool isPageReady(int page) => _loadedPages.contains(page);

  /// هل فشل آخر تحميل للصفحة؟ (1-based)
  static bool hasPageFailed(int page) => _failedPages.contains(page);

  /// Clears the failure so the page shows its spinner and loads again. (1-based)
  static void clearFailure(int page) => _failedPages.remove(page);

  /// عدد الصفحات المحمّلة حتى الآن.
  static int get loadedCount => _loadedPages.length;

  /// اسم عائلة الخط للصفحة المحددة (page1 .. page604).
  static String getFontFamily(int pageIndex) => 'page${pageIndex + 1}';

  /// اسم عائلة الخط الداكن للصفحة المحددة (page1d .. page604d).
  static String getDarkFontFamily(int pageIndex) => 'page${pageIndex + 1}d';

  /// اسم عائلة الخط بدون تجويد فاتح (page1n .. page604n).
  static String getNoTajweedFontFamily(int pageIndex) =>
      'page${pageIndex + 1}n';

  /// اسم عائلة الخط بدون تجويد داكن (page1nd .. page604nd).
  static String getNoTajweedDarkFontFamily(int pageIndex) =>
      'page${pageIndex + 1}nd';

  /// اسم عائلة الخط الأحمر للخلاف (page1nr .. page604nr).
  static String getRedFontFamily(int pageIndex) => 'page${pageIndex + 1}nr';

  static String _fileName(int page) =>
      'QCF4_tajweed_${page.toString().padLeft(3, '0')}.ttf.gz';

  // ---------------------------------------------------------------------------
  // تهيئة مجلد الكاش
  // ---------------------------------------------------------------------------

  static Future<Directory?> _ensureCacheDir() =>
      _cacheDirFuture ??= _initCacheDir();

  static Future<Directory?> _initCacheDir() async {
    if (kIsWeb) return null;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${appDir.path}/quran_fonts_gz');
      await dir.create(recursive: true);
      final legacyDir = Directory('${appDir.path}/quran_fonts_cache');
      if (legacyDir.existsSync()) {
        try {
          await compute(_compressLegacyCache, (legacyDir.path, dir.path));
        } catch (e) {
          log('QuranFontsService: legacy cache migration failed: $e',
              name: 'QuranFontsService');
        }
      }
      return dir;
    } catch (e) {
      log('QuranFontsService: failed to create cache dir: $e',
          name: 'QuranFontsService');
      return null;
    }
  }

  /// Older versions cached unpacked fonts (up to 167 MB): compress them so
  /// pages already on the device keep working offline.
  static void _compressLegacyCache((String, String) paths) {
    final (from, to) = paths;
    for (final file in Directory(from).listSync().whereType<File>()) {
      final match = RegExp(r'page(\d+)\.ttf$').firstMatch(file.path);
      if (match != null) {
        final target = File('$to/${_fileName(int.parse(match[1]!))}');
        if (!target.existsSync()) {
          final tmp = File('${target.path}.tmp')
            ..writeAsBytesSync(gzip.encode(file.readAsBytesSync()));
          tmp.renameSync(target.path);
        }
      }
      file.deleteSync();
    }
    Directory(from).deleteSync(recursive: true);
  }

  // ---------------------------------------------------------------------------
  // التحميل الكسول: تحميل صفحات قريبة فقط
  // ---------------------------------------------------------------------------

  /// تحميل الصفحات القريبة من [centerPage] (1-based) بنصف قطر [radius].
  ///
  /// مثال: `ensurePagesLoaded(100, radius: 10)` يحمّل الصفحات 90–110.
  /// يتم تخطّي الصفحات المحمّلة مسبقًا. يُنتظر حتى انتهاء التحميل.
  static Future<void> ensurePagesLoaded(
    int centerPage, {
    int radius = 10,
  }) async {
    final cacheDir = await _ensureCacheDir();
    final start = (centerPage - radius).clamp(1, _totalPages);
    final end = (centerPage + radius).clamp(1, _totalPages);

    final futures = <Future<void>>[];
    for (int p = start; p <= end; p++) {
      if (!_loadedPages.contains(p)) {
        futures.add(_loadSinglePage(p, cacheDir));
      }
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  // ---------------------------------------------------------------------------
  // تنزيل بقية المصحف عبر Wi-Fi للقراءة دون إنترنت
  // ---------------------------------------------------------------------------

  /// Saves every page not on disk yet, without loading it into memory. Stops
  /// when Wi-Fi is lost or downloads fail; the next call resumes.
  static Future<void> downloadRemainingOnWifi() =>
      _backgroundDownload ??= _downloadRemaining().catchError((Object e) {
        log('QuranFontsService: background download failed: $e',
            name: 'QuranFontsService');
      }).whenComplete(() {
        _backgroundDownload = null;
      });

  static Future<void> _downloadRemaining() async {
    final cacheDir = await _ensureCacheDir();
    if (cacheDir == null) return;
    final saved =
        await cacheDir.list().map((f) => f.uri.pathSegments.last).toSet();
    final missing = [
      for (int p = 1; p <= _totalPages; p++)
        if (!saved.contains(_fileName(p))) p,
    ];

    for (int i = 0; i < missing.length; i += 4) {
      final network = await Connectivity().checkConnectivity();
      if (!network.contains(ConnectivityResult.wifi) ||
          network.contains(ConnectivityResult.mobile)) {
        return;
      }
      final results = await Future.wait(missing.skip(i).take(4).map((page) async {
        final file = File('${cacheDir.path}/${_fileName(page)}');
        try {
          if (!file.existsSync()) await _download(page, file);
        } catch (e) {
          log('QuranFontsService: background page $page failed: $e',
              name: 'QuranFontsService');
        }
        // Also false when the disk is full, so we don't download for nothing.
        return file.existsSync();
      }));
      if (!results.contains(true)) return;
    }
  }

  // ---------------------------------------------------------------------------
  // تحميل صفحة واحدة مع كل المتغيرات (4 خطوط)
  // ---------------------------------------------------------------------------

  /// تحميل صفحة واحدة (1-based) مع متغيراتها الأربعة.
  ///
  /// - `page{N}` — فاتح مع تجويد
  /// - `page{N}d` — داكن مع تجويد (CPAL: أسود→أبيض)
  /// - `page{N}n` — فاتح بدون تجويد (CPAL: كل الألوان→أسود)
  /// - `page{N}nd` — داكن بدون تجويد (CPAL: كل الألوان→أبيض)
  static Future<void> _loadSinglePage(int page, Directory? cacheDir) {
    // منع التكرار عند الاستدعاء المتزامن لنفس الصفحة
    return _pageLoadFutures.putIfAbsent(page, () async {
      final familyName = 'page$page';
      final cachedFile =
          cacheDir == null ? null : File('${cacheDir.path}/${_fileName(page)}');
      try {
        final fontBytes = await _readOrDownload(page, cachedFile);

        // 1. خط فاتح أصلي
        await loadFontFromList(fontBytes, fontFamily: familyName);

        // 2. خط داكن: CPAL أسود → أبيض
        final darkBytes = _modifyCpalBaseColor(
          Uint8List.fromList(fontBytes),
          const Color(0xFFFFFFFF),
        );
        await loadFontFromList(darkBytes, fontFamily: '${familyName}d');

        // 3. بدون تجويد فاتح: كل الألوان → أسود
        final ntBytes = _modifyCpalAllColors(
          Uint8List.fromList(fontBytes),
          const Color(0xFF000000),
        );
        await loadFontFromList(ntBytes, fontFamily: '${familyName}n');

        // 4. بدون تجويد داكن: كل الألوان → أبيض
        final ntdBytes = _modifyCpalAllColors(
          Uint8List.fromList(fontBytes),
          const Color(0xFFFFFFFF),
        );
        await loadFontFromList(ntdBytes, fontFamily: '${familyName}nd');

        // 5. أحمر للخلاف (القراءات العشر): كل الألوان → أحمر
        final nrBytes = _modifyCpalAllColors(
          Uint8List.fromList(fontBytes),
          const Color(0xFFFF0000),
        );
        await loadFontFromList(nrBytes, fontFamily: '${familyName}nr');

        _loadedPages.add(page);
        _failedPages.remove(page);
      } catch (e, st) {
        log('QuranFontsService: failed to load font page $page: $e',
            name: 'QuranFontsService', stackTrace: st);
        _failedPages.add(page);
        // Drop the future and any corrupt file so the next attempt starts over.
        unawaited(_pageLoadFutures.remove(page));
        try {
          if (cachedFile != null && cachedFile.existsSync()) {
            cachedFile.deleteSync();
          }
        } catch (_) {}
      }
    });
  }

  /// يقرأ خط الصفحة من القرص، أو ينزّله ويحفظه مضغوطًا.
  static Future<Uint8List> _readOrDownload(int page, File? cachedFile) async {
    if (cachedFile != null && cachedFile.existsSync()) {
      return _decompress(await cachedFile.readAsBytes());
    }
    return _download(page, cachedFile);
  }

  static Future<Uint8List> _download(int page, File? cachedFile) =>
      _downloads.putIfAbsent(
        page,
        () => _fetchAndSave(page, cachedFile).whenComplete(() {
          _downloads.remove(page);
        }),
      );

  static Future<Uint8List> _fetchAndSave(int page, File? cachedFile) async {
    final response = await _dio.get<List<int>>('$baseUrl/${_fileName(page)}');
    final gzBytes = Uint8List.fromList(response.data!);
    final fontBytes = await compute(_decompress, gzBytes);
    if (cachedFile != null) {
      try {
        final tmp = File('${cachedFile.path}.tmp');
        await tmp.writeAsBytes(gzBytes, flush: true);
        await tmp.rename(cachedFile.path);
      } catch (e) {
        log('QuranFontsService: cache write failed for page $page: $e',
            name: 'QuranFontsService');
      }
    }
    return fontBytes;
  }

  static Uint8List _decompress(Uint8List gzBytes) {
    if (gzBytes.length < 18) throw const FormatException('Truncated font');
    final font = Uint8List.fromList(const GZipDecoder().decodeBytes(gzBytes));
    // The decoder accepts truncated input; gzip's last 4 bytes hold the size.
    final expected = ByteData.sublistView(gzBytes, gzBytes.length - 4)
        .getUint32(0, Endian.little);
    if (font.length != expected) throw const FormatException('Truncated font');
    return font;
  }

  // ---------------------------------------------------------------------------
  // تعديل جدول CPAL في ملف TTF/OTF
  // ---------------------------------------------------------------------------

  /// يبحث عن جدول `CPAL` في بيانات الخط ويستبدل اللون الأسود الأساسي
  /// (الطبقة الأساسية لنص القرآن) بـ [newBaseColor].
  ///
  /// ألوان التجويد (أحمر، أخضر، أزرق، إلخ) تبقى كما هي تماماً.
  /// إذا لم يُعثر على جدول CPAL، تُرجع البيانات بدون تعديل.
  static Uint8List _modifyCpalBaseColor(
      Uint8List fontBytes, Color newBaseColor) {
    final bd = ByteData.view(
        fontBytes.buffer, fontBytes.offsetInBytes, fontBytes.lengthInBytes);

    if (fontBytes.length < 12) return fontBytes;
    final numTables = bd.getUint16(4);

    int? cpalOffset;
    int? cpalLength;
    const cpalTag = 0x4350414C; // 'CPAL' in ASCII
    for (int t = 0; t < numTables; t++) {
      final recordOffset = 12 + t * 16;
      if (recordOffset + 16 > fontBytes.length) break;
      final tag = bd.getUint32(recordOffset);
      if (tag == cpalTag) {
        cpalOffset = bd.getUint32(recordOffset + 8);
        cpalLength = bd.getUint32(recordOffset + 12);
        break;
      }
    }

    if (cpalOffset == null || cpalLength == null) return fontBytes;
    if (cpalOffset + cpalLength > fontBytes.length) return fontBytes;

    if (cpalOffset + 12 > fontBytes.length) return fontBytes;
    final numColorRecords = bd.getUint16(cpalOffset + 6);
    final colorRecordsArrayOffset = bd.getUint32(cpalOffset + 8);

    final absColorRecordsOffset = cpalOffset + colorRecordsArrayOffset;

    final newR = (newBaseColor.r * 255).round();
    final newG = (newBaseColor.g * 255).round();
    final newB = (newBaseColor.b * 255).round();
    final newA = (newBaseColor.a * 255).round();

    for (int c = 0; c < numColorRecords; c++) {
      final colorOffset = absColorRecordsOffset + c * 4;
      if (colorOffset + 4 > fontBytes.length) break;

      final b = fontBytes[colorOffset];
      final g = fontBytes[colorOffset + 1];
      final r = fontBytes[colorOffset + 2];
      final a = fontBytes[colorOffset + 3];

      // اكتشاف اللون الأسود: RGB ≤ 30 و Alpha ≥ 200
      if (r <= 30 && g <= 30 && b <= 30 && a >= 200) {
        fontBytes[colorOffset] = newB;
        fontBytes[colorOffset + 1] = newG;
        fontBytes[colorOffset + 2] = newR;
        fontBytes[colorOffset + 3] = newA;
      }
    }

    return fontBytes;
  }

  /// يستبدل **جميع** ألوان CPAL بلون واحد موحّد.
  ///
  /// يُستخدم لإنشاء نسخة "بدون تجويد" حيث يُرسم كل شيء بلون واحد.
  static Uint8List _modifyCpalAllColors(Uint8List fontBytes, Color color) {
    final bd = ByteData.view(
        fontBytes.buffer, fontBytes.offsetInBytes, fontBytes.lengthInBytes);

    if (fontBytes.length < 12) return fontBytes;
    final numTables = bd.getUint16(4);

    int? cpalOffset;
    int? cpalLength;
    const cpalTag = 0x4350414C;
    for (int t = 0; t < numTables; t++) {
      final recordOffset = 12 + t * 16;
      if (recordOffset + 16 > fontBytes.length) break;
      final tag = bd.getUint32(recordOffset);
      if (tag == cpalTag) {
        cpalOffset = bd.getUint32(recordOffset + 8);
        cpalLength = bd.getUint32(recordOffset + 12);
        break;
      }
    }

    if (cpalOffset == null || cpalLength == null) return fontBytes;
    if (cpalOffset + cpalLength > fontBytes.length) return fontBytes;
    if (cpalOffset + 12 > fontBytes.length) return fontBytes;

    final numColorRecords = bd.getUint16(cpalOffset + 6);
    final colorRecordsArrayOffset = bd.getUint32(cpalOffset + 8);
    final absColorRecordsOffset = cpalOffset + colorRecordsArrayOffset;

    final newR = (color.r * 255).round();
    final newG = (color.g * 255).round();
    final newB = (color.b * 255).round();
    final newA = (color.a * 255).round();

    for (int c = 0; c < numColorRecords; c++) {
      final colorOffset = absColorRecordsOffset + c * 4;
      if (colorOffset + 4 > fontBytes.length) break;
      fontBytes[colorOffset] = newB;
      fontBytes[colorOffset + 1] = newG;
      fontBytes[colorOffset + 2] = newR;
      fontBytes[colorOffset + 3] = newA;
    }

    return fontBytes;
  }

  /// حذف كاش الخطوط من القرص.
  static Future<void> clearCache() async {
    if (kIsWeb) return;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory('${appDir.path}/quran_fonts_gz');
      if (cacheDir.existsSync()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (e) {
      log('QuranFontsService: clearCache failed: $e',
          name: 'QuranFontsService');
    }
    _loadedPages.clear();
    _pageLoadFutures.clear();
    _failedPages.clear();
    _cacheDirFuture = null;
  }
}
