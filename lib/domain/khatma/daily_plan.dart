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

/// Splits [total] quarters (the 240 of the Quran by default) over [days]
/// days for a personal khatma, so each day's portion can be logged like a
/// group share. Day i (0-based) gets quarters [first, last]; earlier days
/// never get more than later ones.
List<({int first, int last})> dailyQuarterPlan(
  int days, {
  int total = Quran.quarterCount,
}) {
  RangeError.checkValueInInterval(days, 1, total, 'days');
  return List.generate(days, (i) {
    final start = 1 + (i * total) ~/ days;
    final end = ((i + 1) * total) ~/ days;
    return (first: start, last: end);
  });
}

/// Where a personal reader stands against their plan.
class PlanStatus {
  PlanStatus({
    required this.plan,
    required this.startDate,
    required this.today,
    required Set<int> readQuarters,
  }) : _read = readQuarters;

  final List<({int first, int last})> plan;
  final DateTime startDate;
  final DateTime today;
  final Set<int> _read;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 0-based plan day for today, clamped to the plan.
  int get todayIndex {
    final i = _day(today).difference(_day(startDate)).inDays;
    return i.clamp(0, plan.length - 1);
  }

  bool isDayDone(int i) {
    final d = plan[i];
    for (var q = d.first; q <= d.last; q++) {
      if (!_read.contains(q)) return false;
    }
    return true;
  }

  /// The earliest day not fully read, or null when the khatma is done.
  int? get nextDay {
    for (var i = 0; i < plan.length; i++) {
      if (!isDayDone(i)) return i;
    }
    return null;
  }

  /// Days behind schedule (0 when on time or ahead).
  int get daysBehind {
    var behind = 0;
    for (var i = 0; i < todayIndex; i++) {
      if (!isDayDone(i)) behind++;
    }
    return behind;
  }
}
