import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

void main() {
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

  testWidgets('create a dedicated khatma, then claim and read a juz', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('لسه مفيش ختمات'), findsOneWidget);

    await tester.tap(find.text('ختمة جديدة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ختمة العيلة');
    await tester.tap(find.text('على روح'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'الحاج محمود');
    await tester.pumpAndSettle();
    expect(find.textContaining('في ميزان حسنات الحاج محمود'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('ابدأ الختمة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('ابدأ الختمة'));
    await tester.pumpAndSettle();

    final k = repo.khatmas.values.single;
    expect(k.title, 'ختمة العيلة');
    expect(k.unit, DivisionUnit.juz);
    expect(k.dedicationType, DedicationType.deceased);
    expect(k.dedicationName, 'الحاج محمود');

    // Now on the khatma screen.
    expect(find.text('على روح الحاج محمود'), findsWidgets);
    expect(find.text('الجزء ١'), findsOneWidget);

    // Claim juz 1 and 2.
    await tester.tap(find.text('الجزء ١'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('زوّد اللي بعده'));
    await tester.pumpAndSettle();
    expect(find.text('من الجزء ١ لحد الجزء ٢'), findsOneWidget);
    await tester.tap(find.text('احجز'));
    await tester.pumpAndSettle();
    expect(repo.claims[k.id]!.single.range, QuarterRange(1, 16));
    expect(find.text('نصيبك'), findsNWidgets(2));

    // Mark the whole share as read.
    await tester.tap(find.text('الجزء ١'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قرأت النصيب كله'));
    await tester.pumpAndSettle();
    expect(repo.claims[k.id]!.single.isComplete, isTrue);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();
    expect(find.text('اتقرأ ١٦ من ٢٤٠ ربع'), findsOneWidget);
  });

  testWidgets('admin adds a member without the app and claims for them', (
    tester,
  ) async {
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمة الشفاء',
        unit: DivisionUnit.hizb,
        endsAt: DateTime(2030),
      ),
    );
    await repo.addMemberWithoutApp(id, 'ماما');
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ختمة الشفاء'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الحزب ٣'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ليّا أنا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ماما').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('احجز'));
    await tester.pumpAndSettle();

    final c = repo.claims[id]!.single;
    expect(c.range, QuarterRange(9, 12));
    expect(
      repo.members[id]!.firstWhere((m) => m.id == c.memberId).displayName,
      'ماما',
    );
    expect(find.text('ماما'), findsOneWidget);
  });

  testWidgets('join with a code', (tester) async {
    // Someone else's khatma in our fake.
    final other = FakeKhatmaRepository(myUserId: 'owner');
    await other.create(
      KhatmaDraft(
        title: 'ختمة الجمعة',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
      ),
    );
    repo.khatmas.addAll(other.khatmas);
    repo.members.addAll(other.members);
    repo.claims.addAll(other.claims);

    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('انضم بكود'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nope');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الكود ده مش موجود'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'abc123');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();
    expect(find.text('ختمة الجمعة'), findsOneWidget);
    await tester.tap(find.text('انضم للختمة'));
    await tester.pumpAndSettle();

    expect(find.text('ختمة الجمعة'), findsOneWidget); // back on the list
    expect(find.text('اتقرأ ٠ من ٢٤٠ ربع'), findsOneWidget);
  });
}
