import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/domain/khatma/claims.dart';
import 'package:khatma/domain/khatma/daily_plan.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma_scope.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:khatma/domain/quran/reading_tracker.dart';
import 'package:khatma/features/khatma/personal_khatma_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

void main() {
  const baqarah = KhatmaScope.baqarah;

  test('Al-Baqarah is 20 quarters, 2:1 on page 2 to 2:286 on page 49', () {
    expect(baqarah.quarterCount, 20);
    expect(baqarah.start(1), (2, 1, 2));
    expect(KhatmaScope.quran.start(1), (1, 1, 1));
    expect(baqarah.endPage(20), 49);
    expect(baqarah.start(20).$1, 2, reason: 'quarter 20 starts in Al-Baqarah');
  });

  test('units: two whole juz and a short third', () {
    expect(baqarah.unitCount(DivisionUnit.juz), 3);
    expect(baqarah.unitCount(DivisionUnit.hizb), 5);
    expect(baqarah.unitCount(DivisionUnit.halfHizb), 10);
    expect(baqarah.unitCount(DivisionUnit.quarter), 20);
    expect(baqarah.unit(DivisionUnit.juz, 3), QuarterRange(17, 20));
    expect(baqarah.units(DivisionUnit.juz, 2, 3), QuarterRange(9, 20));
    expect(KhatmaScope.quran.unitCount(DivisionUnit.juz), 30);

    expect(baqarah.isAligned(QuarterRange(17, 20), DivisionUnit.juz), isTrue);
    expect(baqarah.isAligned(QuarterRange(1, 12), DivisionUnit.juz), isFalse);
    expect(baqarah.isAligned(QuarterRange(17, 24), DivisionUnit.juz), isFalse);
    expect(
      KhatmaScope.quran.isAligned(QuarterRange(17, 20), DivisionUnit.juz),
      isFalse,
    );
    expect(
      validateClaim(
        QuarterRange(17, 20),
        DivisionUnit.juz,
        const [],
        scope: baqarah,
      ),
      isNull,
    );
    expect(freeRanges([QuarterRange(1, 8)], scope: baqarah), [
      QuarterRange(9, 20),
    ]);
  });

  test('reading starts at page 2 and stops at page 49', () {
    final t = ReadingTracker(QuarterRange(1, 1), scope: baqarah);
    expect(t.firstPage, 2);
    // Quarter 1 of Al-Baqarah is pages 2..5; page 1 (Al-Fatihah) is not
    // needed.
    for (final p in [2, 3, 4, 5]) {
      t.pageShown(p);
    }
    expect(t.pageShown(6), [1]);

    final last = ReadingTracker(QuarterRange(20, 20), scope: baqarah);
    expect(last.firstPage, 49);
    expect(last.lastPage, 49);
    last.pageShown(49);
    expect(last.finishedCurrentPage(), [20]);
  });

  test('a daily plan for Al-Baqarah', () {
    final plan = dailyQuarterPlan(3, total: 20);
    expect(plan.first.first, 1);
    expect(plan.last.last, 20);
    expect(plan, hasLength(3));
  });

  group('screens', () {
    late FakeKhatmaRepository repo;
    late AppServices services;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'fontSize': 'normal'});
      repo = FakeKhatmaRepository();
      services = AppServices(
        settings: await AppSettings.load(),
        auth: FakeAuthService(signedInAs: 'محمد'),
        khatmas: repo,
      );
    });

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(KhatmaApp(services: services));
      await tester.pumpAndSettle();
    }

    testWidgets('create a group khatma of Al-Baqarah', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('ختمة جماعية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ختمة جديدة'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'بقرة البيت');
      await tester.tap(find.text('سورة البقرة'));
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 20 && find.text('ابدأ الختمة').evaluate().isEmpty;
        i++
      ) {
        await tester.dragFrom(const Offset(8, 600), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('ابدأ الختمة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ابدأ الختمة'));
      await tester.pumpAndSettle();

      final k = repo.khatmas.values.single;
      expect(k.scope, baqarah);
      expect(k.unit, DivisionUnit.juz);

      // Three juz, the first starting at Al-Baqarah 1 on page 2.
      expect(find.text('سورة البقرة'), findsOneWidget);
      expect(find.text('اتقرأ ٠ من ٢٠ ربع'), findsOneWidget);
      expect(find.textContaining('آية ١ - صفحة ٢'), findsOneWidget);
      await tester.ensureVisible(find.text('الجزء ٣'));
      await tester.pumpAndSettle();
      expect(find.text('الجزء ٤', skipOffstage: false), findsNothing);

      // The short third juz can be claimed.
      await tester.tap(find.text('الجزء ٣'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('احجز'));
      await tester.pumpAndSettle();
      expect(repo.claims[k.id]!.single.range, QuarterRange(17, 20));
    });

    testWidgets('a personal khatma of Al-Baqarah in one day', (tester) async {
      await pumpApp(tester);
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => PersonalKhatmaScreen(
            services: services,
            clock: () => DateTime(2026, 12, 1, 10),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('سورة البقرة'));
      await tester.pumpAndSettle();
      expect(find.text('٢٤٠ يوم'), findsNothing);
      await tester.tap(find.text('يوم واحد'));
      await tester.pumpAndSettle();

      final k = repo.khatmas.values.single;
      expect(k.scope, baqarah);
      expect(k.title, 'ختمة سورة البقرة');
      expect(repo.claims[k.id]!.single.range, QuarterRange(1, 20));
      expect(find.text('اتقرأ ٠ من ٢٠ ربع'), findsOneWidget);
      expect(find.textContaining('آية ١ - صفحة ٢'), findsOneWidget);

      await tester.tap(find.text('قرأت الورد ده'));
      await tester.pumpAndSettle();
      expect(find.text('تمّت ختمة سورة البقرة بحمد الله'), findsWidgets);
      expect(find.text('دعاء بعد القراءة'), findsOneWidget);
    });
  });
}
