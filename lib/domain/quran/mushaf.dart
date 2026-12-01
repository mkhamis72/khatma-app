import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'quran.dart';

/// One printed line of a Mushaf page.
sealed class MushafLine {
  const MushafLine();
}

/// Words of the Quran as printed on the line, with waqf signs and
/// end-of-ayah marks (۝٢٥٥).
final class TextLine extends MushafLine {
  const TextLine(this.text);
  final String text;
}

/// The title box of a surah.
final class SurahTitle extends MushafLine {
  const SurahTitle(this.surah);
  final int surah;
}

final class Basmalah extends MushafLine {
  const Basmalah();
}

/// The 604 pages of the Madani Mushaf, King Fahd Complex Hafs text, with
/// the printed line breaks.
class Mushaf {
  Mushaf._(this._pages) {
    var surah = 1;
    for (final page in _pages) {
      if (page.firstOrNull is SurahTitle) {
        surah = (page.first as SurahTitle).surah;
      }
      _surahAtTop.add(surah);
      for (final line in page) {
        if (line is SurahTitle) surah = line.surah;
      }
    }
  }

  factory Mushaf.fromJson(String json) {
    final pages = (jsonDecode(json) as Map<String, dynamic>)['pages'] as List;
    return Mushaf._([
      for (final p in pages)
        [
          for (final l in p as List)
            switch (l) {
              final String text => TextLine(text),
              {'surah': final int s} => SurahTitle(s),
              _ => const Basmalah(),
            },
        ],
    ]);
  }

  static Future<Mushaf>? _loading;

  /// Loads the bundled Mushaf once.
  static Future<Mushaf> load() => _loading ??= rootBundle
      .loadString('assets/quran/hafs_pages.json')
      .then(Mushaf.fromJson);

  final List<List<MushafLine>> _pages;
  final _surahAtTop = <int>[];

  /// Lines of [page] (1..604).
  List<MushafLine> page(int page) {
    RangeError.checkValueInInterval(page, 1, Quran.pageCount, 'page');
    return _pages[page - 1];
  }

  /// The surah being read at the top of [page].
  int surahAt(int page) => _surahAtTop[page - 1];

  /// The first page of [surah].
  int pageOfSurah(int surah) {
    for (var p = 0; p < _pages.length; p++) {
      if (_pages[p].any((l) => l is SurahTitle && l.surah == surah)) {
        return p + 1;
      }
    }
    throw RangeError.range(surah, 1, Quran.surahCount, 'surah');
  }
}
