import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/khatma/claims.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';

void main() {
  group('DivisionUnit', () {
    test('unit sizes', () {
      expect(DivisionUnit.juz.unitsInQuran, 30);
      expect(DivisionUnit.hizb.unitsInQuran, 60);
      expect(DivisionUnit.halfHizb.unitsInQuran, 120);
      expect(DivisionUnit.quarter.unitsInQuran, 240);
    });
  });

  group('QuarterRange', () {
    test('rejects invalid ranges', () {
      expect(() => QuarterRange(0, 3), throwsArgumentError);
      expect(() => QuarterRange(5, 4), throwsArgumentError);
      expect(() => QuarterRange(1, 241), throwsArgumentError);
    });

    test('ofUnits converts juz numbers to quarters', () {
      expect(QuarterRange.ofUnits(DivisionUnit.juz, 1), QuarterRange(1, 8));
      expect(
        QuarterRange.ofUnits(DivisionUnit.juz, 3, 5),
        QuarterRange(17, 40),
      );
      expect(
        QuarterRange.ofUnits(DivisionUnit.hizb, 60),
        QuarterRange(237, 240),
      );
    });

    test('overlap and alignment', () {
      expect(QuarterRange(1, 8).overlaps(QuarterRange(8, 9)), isTrue);
      expect(QuarterRange(1, 8).overlaps(QuarterRange(9, 16)), isFalse);
      expect(QuarterRange(9, 24).isAlignedTo(DivisionUnit.juz), isTrue);
      expect(QuarterRange(9, 20).isAlignedTo(DivisionUnit.juz), isFalse);
      expect(QuarterRange(9, 20).isAlignedTo(DivisionUnit.hizb), isTrue);
    });
  });

  group('validateClaim', () {
    final existing = [QuarterRange(1, 8), QuarterRange(25, 40)];

    test('allows a free, aligned, unequal share', () {
      expect(
        validateClaim(QuarterRange(9, 24), DivisionUnit.juz, existing),
        isNull,
      );
    });

    test('rejects a share that is not on unit boundaries', () {
      expect(
        validateClaim(QuarterRange(9, 12), DivisionUnit.juz, existing),
        ClaimError.notAligned,
      );
    });

    test('rejects overlapping shares', () {
      expect(
        validateClaim(QuarterRange(17, 32), DivisionUnit.juz, existing),
        ClaimError.overlapsExisting,
      );
    });
  });

  group('freeRanges', () {
    test('everything free when nothing claimed', () {
      expect(freeRanges([]), [QuarterRange(1, 240)]);
    });

    test('gaps between unsorted claims', () {
      expect(
        freeRanges([
          QuarterRange(25, 40),
          QuarterRange(1, 8),
          QuarterRange(233, 240),
        ]),
        [QuarterRange(9, 24), QuarterRange(41, 232)],
      );
    });

    test('nothing free when fully claimed', () {
      expect(
        freeRanges([QuarterRange(1, 120), QuarterRange(121, 240)]),
        isEmpty,
      );
    });
  });
}
