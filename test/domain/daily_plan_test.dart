import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/khatma/daily_plan.dart';

void main() {
  void expectCoversMushaf(List<PageRange> plan, int firstPage) {
    expect(plan.first.first, firstPage);
    expect(plan.last.last, 604);
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].first, plan[i - 1].last + 1);
    }
  }

  test('30-day plan covers every page once, about 20 pages a day', () {
    final plan = dailyPagePlan(30);
    expect(plan, hasLength(30));
    expectCoversMushaf(plan, 1);
    for (final day in plan) {
      expect(day.last - day.first + 1, inInclusiveRange(20, 21));
    }
  });

  test('one day is the whole Mushaf', () {
    expect(dailyPagePlan(1), [(first: 1, last: 604)]);
  });

  test('can start mid-Mushaf', () {
    final plan = dailyPagePlan(7, firstPage: 300);
    expectCoversMushaf(plan, 300);
  });

  test('rejects impossible plans', () {
    expect(() => dailyPagePlan(0), throwsRangeError);
    expect(() => dailyPagePlan(605), throwsRangeError);
  });
}
