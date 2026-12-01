import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:khatma/features/khatma/summary_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes/fake_khatma_repository.dart';

void main() {
  late FakeKhatmaRepository repo;
  late KhatmaDetails details;

  setUp(() async {
    repo = FakeKhatmaRepository();
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمة العيلة',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
      ),
    );
    await repo.addMemberWithoutApp(id, 'عمو');
    await repo.addMemberWithoutApp(id, 'خالتي');
    final k = repo.khatmas[id]!;
    final me = repo.members[id]!.first;
    final uncle = repo.members[id]![1];
    await repo.claim(k, me.id, QuarterRange.ofUnits(DivisionUnit.juz, 1, 2));
    await repo.claim(k, uncle.id, QuarterRange.ofUnits(DivisionUnit.juz, 4));
    final mine = repo.claims[id]!.firstWhere((c) => c.memberId == me.id);
    await repo.setRead(mine.id, [for (var q = 1; q <= 16; q++) q], true);
    final his = repo.claims[id]!.firstWhere((c) => c.memberId == uncle.id);
    await repo.setRead(his.id, [25, 26], true);
    details = await repo.details(id);
  });

  test('totals and free ranges', () {
    final s = ShareSummary(details);
    expect(s.claimed, 24);
    expect(s.read, 18);
    expect(s.left, 222);
    expect(s.unclaimed, 216);
    expect(s.freeRanges.map((r) => (r.first, r.last)), [(17, 24), (33, 240)]);
    expect(s.shares.map((e) => e.member.displayName), ['محمد', 'عمو', 'خالتي']);
  });

  testWidgets('lists each member with their share and progress', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: SummaryScreen(details: details),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('اتقرأ ١٨ من ٢٤٠ ربع'), findsOneWidget);
    expect(find.text('باقي ٢٢٢ ربع'), findsOneWidget);
    expect(find.text('محجوز ٢٤ ربع، ومش محجوز ٢١٦'), findsOneWidget);
    expect(find.text('من الجزء ١ لحد الجزء ٢\nخلّص نصيبه ✓'), findsOneWidget);
    expect(find.text('الجزء ٤\nاتقرأ ٢ من ٨ ربع'), findsOneWidget);
    expect(find.text('لسه ما حجزش'), findsOneWidget);
    expect(find.text('الجزء ٣، من الجزء ٥ لحد الجزء ٣٠'), findsOneWidget);
  });
}
