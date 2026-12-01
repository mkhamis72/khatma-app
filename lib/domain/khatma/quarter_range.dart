import '../quran/quran.dart';
import 'division_unit.dart';

/// A contiguous, inclusive range of quarters, e.g. a member's share.
final class QuarterRange implements Comparable<QuarterRange> {
  QuarterRange(this.first, this.last) {
    if (first < 1 || last > Quran.quarterCount || first > last) {
      throw ArgumentError('Invalid quarter range $first..$last');
    }
  }

  /// A range covering units [firstUnit]..[lastUnit] (1-based) of [unit].
  factory QuarterRange.ofUnits(
    DivisionUnit unit,
    int firstUnit, [
    int? lastUnit,
  ]) {
    final end = lastUnit ?? firstUnit;
    return QuarterRange(
      (firstUnit - 1) * unit.quarters + 1,
      end * unit.quarters,
    );
  }

  final int first;
  final int last;

  int get length => last - first + 1;

  bool contains(int quarter) => quarter >= first && quarter <= last;

  bool overlaps(QuarterRange other) =>
      first <= other.last && other.first <= last;

  /// True when the range starts and ends on boundaries of [unit].
  bool isAlignedTo(DivisionUnit unit) =>
      (first - 1) % unit.quarters == 0 && last % unit.quarters == 0;

  Iterable<int> get quarters sync* {
    for (var q = first; q <= last; q++) {
      yield q;
    }
  }

  @override
  int compareTo(QuarterRange other) =>
      first != other.first ? first - other.first : last - other.last;

  @override
  bool operator ==(Object other) =>
      other is QuarterRange && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'QuarterRange($first..$last)';
}
