import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/quran/quran.dart';
import 'package:khatma/domain/quran/quran_data.dart';

void main() {
  test('has 240 quarters and 114 surahs with 6236 ayahs', () {
    expect(kQuarterStarts, hasLength(240));
    expect(kSurahs, hasLength(114));
    expect(kSurahs.fold<int>(0, (s, e) => s + e.$2), 6236);
  });

  test('quarter starts move strictly forward through the Mushaf', () {
    for (var i = 1; i < kQuarterStarts.length; i++) {
      final (ps, pa, pp) = kQuarterStarts[i - 1];
      final (s, a, p) = kQuarterStarts[i];
      expect(s > ps || (s == ps && a > pa), isTrue, reason: 'quarter ${i + 1}');
      expect(p, greaterThanOrEqualTo(pp));
      expect(a, inInclusiveRange(1, Quran.ayahCount(s)));
    }
  });

  test('known juz starts match the Madani Mushaf', () {
    // (juz, surah, ayah, page)
    const known = [
      (1, 1, 1, 1),
      (2, 2, 142, 22),
      (3, 2, 253, 42),
      (15, 17, 1, 282),
      (30, 78, 1, 582),
    ];
    for (final (juz, surah, ayah, page) in known) {
      final q = Quran.quarter((juz - 1) * 8 + 1);
      expect(q.juz, juz);
      expect(
        (q.startSurah, q.startAyah, q.startPage),
        (surah, ayah, page),
        reason: 'juz $juz',
      );
    }
  });

  test('quarter numbering maps to hizb and juz', () {
    final q = Quran.quarter(13);
    expect(q.hizb, 4);
    expect(q.positionInHizb, 1);
    expect(q.juz, 2);
    expect(Quran.quarter(240).hizb, 60);
    expect(Quran.quarter(240).juz, 30);
    expect(Quran.quarter(240).endPage, 604);
  });

  test('quarterAtPage finds the quarter being read', () {
    expect(Quran.quarterAtPage(1).number, 1);
    expect(Quran.quarterAtPage(22).number, 9);
    expect(Quran.quarterAtPage(604).number, 240);
    for (final q in Quran.quarters) {
      expect(
        Quran.quarterAtPage(q.startPage).number,
        greaterThanOrEqualTo(q.number),
      );
    }
  });

  test('surah names', () {
    expect(Quran.surahName(1), 'الفَاتِحة');
    expect(() => Quran.surahName(0), throwsRangeError);
  });
}
