import '../quran/quran.dart';
import 'division_unit.dart';
import 'quarter_range.dart';

/// What a khatma reads: the whole Quran, or Surat Al-Baqarah alone.
///
/// Both are counted in the Mushaf's quarters (rub' al-hizb). Al-Baqarah is
/// quarters 1..20, except that quarter 1 starts at Al-Fatihah and quarter
/// 20 runs into Al Imran; a Baqarah khatma starts at 2:1 (page 2) and ends
/// at 2:286 (page 49).
enum KhatmaScope {
  quran(Quran.quarterCount),
  baqarah(20);

  const KhatmaScope(this.quarterCount);

  /// Quarters in the khatma, 1..[quarterCount].
  final int quarterCount;

  /// Units of [unit] in the khatma. The last one can be shorter: Al-Baqarah
  /// is two juz and half of the third.
  int unitCount(DivisionUnit unit) =>
      (quarterCount + unit.quarters - 1) ~/ unit.quarters;

  /// Unit [index] (1-based) of [unit], cut at the end of the khatma.
  QuarterRange unit(DivisionUnit unit, int index) {
    final first = (index - 1) * unit.quarters + 1;
    final last = index * unit.quarters;
    return QuarterRange(first, last > quarterCount ? quarterCount : last);
  }

  /// Units [firstIndex]..[lastIndex] of [unit].
  QuarterRange units(DivisionUnit unit, int firstIndex, int lastIndex) =>
      QuarterRange(
        this.unit(unit, firstIndex).first,
        this.unit(unit, lastIndex).last,
      );

  /// True when [range] starts and ends on boundaries of [unit] (or at the
  /// end of the khatma) and stays inside it.
  bool isAligned(QuarterRange range, DivisionUnit unit) =>
      range.last <= quarterCount &&
      (range.first - 1) % unit.quarters == 0 &&
      (range.last % unit.quarters == 0 || range.last == quarterCount);

  /// Where quarter [q] starts in this khatma: (surah, ayah, page).
  (int, int, int) start(int q) {
    if (this == baqarah && q == 1) return (2, 1, 2);
    final quarter = Quran.quarter(q);
    return (quarter.startSurah, quarter.startAyah, quarter.startPage);
  }

  int startPage(int q) => start(q).$3;

  /// Last page quarter [q] touches in this khatma.
  int endPage(int q) =>
      this == baqarah && q == quarterCount ? 49 : Quran.quarter(q).endPage;
}
