import '../quran/quran.dart';
import 'division_unit.dart';
import 'quarter_range.dart';

enum ClaimError {
  /// The range does not start and end on the khatma's division unit.
  notAligned,

  /// Part of the range is already claimed by someone else.
  overlapsExisting,
}

/// Checks a new claim against the khatma's unit and the existing claims.
/// Returns null when the claim is allowed.
///
/// The database enforces no-overlap too; this check gives the user a
/// clear message before anything is sent.
ClaimError? validateClaim(
  QuarterRange candidate,
  DivisionUnit unit,
  Iterable<QuarterRange> existing,
) {
  if (!candidate.isAlignedTo(unit)) return ClaimError.notAligned;
  if (existing.any(candidate.overlaps)) return ClaimError.overlapsExisting;
  return null;
}

/// The unclaimed parts of the Quran, as sorted contiguous ranges.
List<QuarterRange> freeRanges(Iterable<QuarterRange> claimed) {
  final sorted = claimed.toList()..sort();
  final free = <QuarterRange>[];
  var next = 1;
  for (final r in sorted) {
    if (r.first > next) free.add(QuarterRange(next, r.first - 1));
    if (r.last + 1 > next) next = r.last + 1;
  }
  if (next <= Quran.quarterCount) {
    free.add(QuarterRange(next, Quran.quarterCount));
  }
  return free;
}
