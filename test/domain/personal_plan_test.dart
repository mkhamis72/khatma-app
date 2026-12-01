import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/khatma/daily_plan.dart';

void main() {
  test('quarter plan covers 240 quarters in order', () {
    for (final days in [1, 7, 10, 30, 60, 240]) {
      final plan = dailyQuarterPlan(days);
      expect(plan, hasLength(days));
      expect(plan.first.first, 1);
      expect(plan.last.last, 240);
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].first, plan[i - 1].last + 1);
      }
    }
    expect(dailyQuarterPlan(30).first, (first: 1, last: 8)); // a juz a day
  });

  test('plan status: next day, behind, done', () {
    final plan = dailyQuarterPlan(30);
    final start = DateTime(2026, 12, 1, 9);
    PlanStatus at(DateTime today, Set<int> read) => PlanStatus(
      plan: plan,
      startDate: start,
      today: today,
      readQuarters: read,
    );

    final day1 = at(DateTime(2026, 12, 1, 20), {});
    expect(day1.todayIndex, 0);
    expect(day1.nextDay, 0);
    expect(day1.daysBehind, 0);

    final day4 = at(DateTime(2026, 12, 4, 8), {for (var q = 1; q <= 8; q++) q});
    expect(day4.todayIndex, 3);
    expect(day4.nextDay, 1);
    expect(day4.daysBehind, 2);

    final ahead = at(DateTime(2026, 12, 1), {for (var q = 1; q <= 24; q++) q});
    expect(ahead.nextDay, 3);
    expect(ahead.daysBehind, 0);

    final done = at(DateTime(2027, 2, 1), {for (var q = 1; q <= 240; q++) q});
    expect(done.nextDay, isNull);
    expect(done.todayIndex, 29);
  });
}
