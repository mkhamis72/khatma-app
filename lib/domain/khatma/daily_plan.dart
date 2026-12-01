import '../quran/quran.dart';

/// A contiguous, inclusive range of Mushaf pages.
typedef PageRange = ({int first, int last});

/// Splits the Mushaf's pages as evenly as possible over [days] days for an
/// individual khatma. Earlier days never get more pages than later days.
List<PageRange> dailyPagePlan(int days, {int firstPage = 1}) {
  RangeError.checkValueInInterval(firstPage, 1, Quran.pageCount, 'firstPage');
  final total = Quran.pageCount - firstPage + 1;
  RangeError.checkValueInInterval(days, 1, total, 'days');
  return List.generate(days, (i) {
    final start = firstPage + (i * total) ~/ days;
    final end = firstPage + ((i + 1) * total) ~/ days - 1;
    return (first: start, last: end);
  });
}
