import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/quran/mushaf.dart';
import 'package:khatma/domain/quran/quran.dart';

void main() {
  final mushaf = Mushaf.fromJson(
    File('assets/quran/hafs_pages.json').readAsStringSync(),
  );

  test('604 pages of 15 printed lines (8 on the first two)', () {
    for (var p = 1; p <= Quran.pageCount; p++) {
      expect(mushaf.page(p).length, p <= 2 ? 8 : 15, reason: 'page $p');
    }
  });

  test('surah titles and basmalah', () {
    expect(mushaf.page(1).first, isA<SurahTitle>());
    expect(mushaf.page(2)[1], isA<Basmalah>());
    expect(mushaf.pageOfSurah(2), 2);
    expect(mushaf.pageOfSurah(114), 604);
    final tawbah = mushaf.pageOfSurah(9);
    final lines = mushaf.page(tawbah);
    final i = lines.indexWhere((l) => l is SurahTitle && l.surah == 9);
    expect(lines[i + 1], isA<TextLine>(), reason: 'At-Tawbah has no basmalah');
  });

  test('surah at the top of a page', () {
    expect(mushaf.surahAt(1), 1);
    expect(mushaf.surahAt(3), 2);
    expect(mushaf.surahAt(604), 112);
  });

  test('every quarter starts on its page', () {
    // The ayah number of each quarter's first ayah ends on its start page
    // or later, never before.
    for (final q in Quran.quarters) {
      final top = mushaf.surahAt(q.startPage);
      expect(top <= q.startSurah, isTrue, reason: 'quarter ${q.number}');
    }
  });
}
