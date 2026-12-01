import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:khatma/domain/quran/quran.dart';
import 'package:khatma/domain/quran/reading_tracker.dart';

void main() {
  // Quarter 2 (Al-Baqarah 26) runs from page 5 to page 7, where quarter 3
  // starts.
  test('a quarter is read once all its pages are turned', () {
    final t = ReadingTracker(QuarterRange(2, 2));
    expect(t.firstPage, 5);
    expect(t.lastPage, 7);
    expect(t.pageShown(5), isEmpty);
    expect(t.pageShown(6), isEmpty);
    expect(t.pageShown(7), isEmpty);
    expect(t.pageShown(8), [2]);
    expect(t.pageShown(9), isEmpty, reason: 'reported once');
  });

  test('jumping over pages does not count them', () {
    final t = ReadingTracker(QuarterRange(2, 2));
    t.pageShown(5);
    t.pageShown(7);
    expect(t.pageShown(8), isEmpty);
  });

  test('going back and forward again still reads the page', () {
    final t = ReadingTracker(QuarterRange(2, 2));
    t.pageShown(5);
    t.pageShown(6);
    t.pageShown(5);
    t.pageShown(6);
    t.pageShown(7);
    expect(t.finishedCurrentPage(), [2]);
  });

  test('a juz share reports each quarter as it is finished', () {
    final share = QuarterRange(1, 8); // juz 1: pages 1..22
    final t = ReadingTracker(share);
    final read = <int>[];
    for (var p = t.firstPage; p <= t.lastPage; p++) {
      read.addAll(t.pageShown(p));
    }
    read.addAll(t.finishedCurrentPage());
    expect(read, [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(Quran.quarter(8).endPage, t.lastPage);
  });

  test('quarters already read are not reported again; undo re-arms', () {
    final t = ReadingTracker(QuarterRange(2, 3), alreadyRead: {2});
    // Quarter 3 runs from page 7 to page 9.
    for (var p = 5; p <= 9; p++) {
      expect(t.pageShown(p), isEmpty);
    }
    expect(t.pageShown(10), [3]);
    t.forget(3);
    expect(t.finishedCurrentPage(), [3]);
  });
}
