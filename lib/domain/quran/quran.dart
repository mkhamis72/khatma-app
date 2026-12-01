import 'quran_data.dart';

/// Fixed facts about the Madani Mushaf (Hafs) used across the app.
///
/// Everything in a khatma is stored as quarters (rub' al-hizb) numbered
/// 1..240. Larger units are whole multiples: a hizb is 4 quarters and a
/// juz is 8 quarters.
abstract final class Quran {
  static const int quarterCount = 240;
  static const int hizbCount = 60;
  static const int juzCount = 30;
  static const int pageCount = 604;
  static const int surahCount = 114;
  static const int quartersPerHizb = 4;
  static const int quartersPerJuz = 8;

  static final List<Quarter> quarters = List.unmodifiable(
    List.generate(quarterCount, (i) => Quarter._(i + 1)),
  );

  /// Returns quarter [number] (1..240).
  static Quarter quarter(int number) {
    RangeError.checkValueInInterval(number, 1, quarterCount, 'number');
    return quarters[number - 1];
  }

  /// Surah name (with tashkeel) for surah [number] (1..114).
  static String surahName(int number) {
    RangeError.checkValueInInterval(number, 1, surahCount, 'number');
    return kSurahs[number - 1].$1;
  }

  /// Number of ayahs in surah [number] (1..114).
  static int ayahCount(int number) {
    RangeError.checkValueInInterval(number, 1, surahCount, 'number');
    return kSurahs[number - 1].$2;
  }

  /// The quarter that is being read on [page]: the last quarter whose
  /// start page is on or before it.
  static Quarter quarterAtPage(int page) {
    RangeError.checkValueInInterval(page, 1, pageCount, 'page');
    var lo = 0, hi = quarterCount - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (kQuarterStarts[mid].$3 <= page) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return quarters[lo];
  }
}

/// One quarter of a hizb (rub' al-hizb).
final class Quarter {
  const Quarter._(this.number);

  /// 1..240.
  final int number;

  /// 1..30.
  int get juz => (number - 1) ~/ Quran.quartersPerJuz + 1;

  /// 1..60.
  int get hizb => (number - 1) ~/ Quran.quartersPerHizb + 1;

  /// Position within its hizb, 1..4.
  int get positionInHizb => (number - 1) % Quran.quartersPerHizb + 1;

  int get startSurah => kQuarterStarts[number - 1].$1;
  int get startAyah => kQuarterStarts[number - 1].$2;
  int get startPage => kQuarterStarts[number - 1].$3;

  /// Last page this quarter touches. A quarter can end on the same page
  /// where the next one starts.
  int get endPage => number == Quran.quarterCount
      ? Quran.pageCount
      : Quran.quarter(number + 1).startPage;

  String get startSurahName => Quran.surahName(startSurah);

  @override
  String toString() => 'Quarter($number)';
}
