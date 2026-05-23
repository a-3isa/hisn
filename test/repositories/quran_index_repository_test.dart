import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/repositories/quran_index_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuranIndexRepository', () {
    test('loads JSON index and resolves ayah lookup', () async {
      final repository = QuranIndexRepository();

      final ayah = await repository.getAyah(1, 1);

      expect(ayah, isNotNull);
      expect(ayah!.surahNumber, 1);
      expect(ayah.ayaNumber, 1);
      expect(ayah.page, 1);
      expect(ayah.text, isNotEmpty);
      expect(repository.resolveLinearIndex(1, 1), 0);
    });

    test('returns chunk, page, and linear-index lookups', () async {
      final repository = QuranIndexRepository();

      final chunk = await repository.getChunk(1, 1);
      final pageVerses = await repository.getVersesForPage(1);
      final resolved = await repository.resolveVerseFromLinearIndex(0);

      expect(chunk, isNotNull);
      expect(chunk!.isQuran, isTrue);
      expect(chunk.page, 1);
      expect(chunk.endSurahNum, greaterThanOrEqualTo(1));
      expect(pageVerses, isNotEmpty);
      expect(pageVerses.first.surahNumber, 1);
      expect(resolved, equals({'surah': 1, 'ayah': 1, 'page': 1}));
    });
  });
}
