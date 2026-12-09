import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:khatma/features/khatma/khatma_screen.dart';
import 'package:khatma/features/khatma/personal_khatma_screen.dart';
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

    // Drag from the page margin so the drag doesn't land in a text field.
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
    expect(find.text('محمد'), findsNWidgets(2));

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

    await tester.tap(find.text('الجزء ٢ - الحزب ٣'));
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

  Future<String> someoneElsesKhatma(JoinMode mode) async {
    final other = FakeKhatmaRepository(myUserId: 'owner');
    final id = await other.create(
      KhatmaDraft(
        title: 'ختمة الجمعة',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
        joinMode: mode,
      ),
    );
    repo.khatmas.addAll(other.khatmas);
    repo.members.addAll(other.members);
    repo.claims.addAll(other.claims);
    await repo.join(other.khatmas[id]!.inviteCode);
    return id;
  }

  testWidgets('a member leaves a khatma', (tester) async {
    await someoneElsesKhatma(JoinMode.link);
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ختمة الجمعة'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('خيارات أكتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اخرج من الختمة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تخرج من ختمة «ختمة الجمعة»'), findsOneWidget);
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();

    expect(find.text('خرجت من الختمة'), findsOneWidget);
    expect(find.text('ختمة الجمعة'), findsNothing); // back on the list
  });

  testWidgets('the owner has no leave option', (tester) async {
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمتي',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
      ),
    );
    await pumpApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => KhatmaScreen(services: services, khatmaId: id),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات أكتر'));
    await tester.pumpAndSettle();
    expect(find.text('اخرج من الختمة'), findsNothing);
    expect(find.text('الغي الختمة'), findsOneWidget);
  });

  testWidgets('the owner cancels a group khatma', (tester) async {
    await repo.create(
      KhatmaDraft(
        title: 'ختمة تتلغي',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ختمة تتلغي'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('خيارات أكتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الغي الختمة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('عند كل المشاركين'), findsOneWidget);
    // Saying no keeps it.
    await tester.tap(find.text('لأ، سيبها'));
    await tester.pumpAndSettle();
    expect(repo.khatmas, hasLength(1));

    await tester.tap(find.byTooltip('خيارات أكتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الغي الختمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه، الغيها'));
    await tester.pumpAndSettle();
    expect(find.text('الختمة اتلغت'), findsOneWidget);
    expect(find.text('ختمة تتلغي'), findsNothing); // gone from the list
    expect(repo.khatmas, isEmpty);
  });

  testWidgets('a waiting join request can be cancelled', (tester) async {
    await someoneElsesKhatma(JoinMode.approval);
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    expect(find.text('ختمة الجمعة'), findsOneWidget);

    await tester.tap(find.text('الغي الطلب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(find.text('ختمة الجمعة'), findsNothing);
  });

  testWidgets('admin is asked to postpone or reopen 48h before the end', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 10, 12);
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمة قربت',
        unit: DivisionUnit.juz,
        endsAt: now.add(const Duration(hours: 30)),
      ),
    );
    await repo.addMemberWithoutApp(id, 'خالتي');
    final aunt = repo.members[id]!.last;
    await repo.claim(repo.khatmas[id]!, aunt.id, QuarterRange(1, 16));
    await repo.setRead(repo.claims[id]!.single.id, [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
    ], true);

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KhatmaApp(services: services));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            KhatmaScreen(services: services, khatmaId: id, clock: () => now),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('فاضل أقل من يومين على آخر ميعاد'), findsOneWidget);
    expect(
      find.text('١ نصيب لسه مخلصش، و٢٢٤ ربع لسه محدش حجزه'),
      findsOneWidget,
    );

    await tester.tap(find.text('افتح الأنصبة المتأخرة'));
    await tester.pumpAndSettle();
    expect(find.text('خالتي'), findsWidgets);
    await tester.tap(find.text('افتحه'));
    await tester.pumpAndSettle();
    expect(repo.reopened, hasLength(1));
  });

  testWidgets('no deadline card for members or when far from the end', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 10, 12);
    final id = await repo.create(
      KhatmaDraft(
        title: 'لسه بدري',
        unit: DivisionUnit.juz,
        endsAt: now.add(const Duration(days: 5)),
      ),
    );
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(KhatmaApp(services: services));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => KhatmaScreen(
              services: services,
              khatmaId: id,
              clock: () => now,
            ),
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('أجّل الميعاد'), findsNothing);
  });

  testWidgets('a completed khatma shows the dua and card once', (tester) async {
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمة جدو',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
        dedicationType: DedicationType.deceased,
        dedicationName: 'جدو',
      ),
    );
    repo.completeOnce(id);
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ختمة جدو'));
    await tester.pumpAndSettle();

    expect(find.text('دعاء ختم القرآن'), findsOneWidget);
    expect(find.text('تمّت الختمة بحمد الله'), findsOneWidget);
    expect(find.text('على روح جدو'), findsWidgets);
    expect(services.settings.seenRound(id), 1);

    // Back to the khatma: it says complete, and does not pop up again.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('دعاء ختم القرآن'), findsNothing);
    expect(find.text('تمّت الختمة بحمد الله'), findsOneWidget);
    expect(find.text('اتقرأ ٢٤٠ من ٢٤٠ ربع'), findsOneWidget);
  });

  testWidgets('personal khatma: start a 30-day plan and read today', (
    tester,
  ) async {
    await pumpApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => PersonalKhatmaScreen(
          services: services,
          clock: () => DateTime(2026, 12, 3, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('٣٠ يوم'));
    await tester.pumpAndSettle();
    expect(find.text('ورد النهارده · اليوم ١'), findsOneWidget);
    expect(find.textContaining('عليك ٢ يوم متأخر'), findsOneWidget);

    await tester.tap(find.text('قرأت الورد ده'));
    await tester.pumpAndSettle();
    expect(find.text('ورد النهارده · اليوم ٢'), findsOneWidget);
    expect(find.text('اتقرأ ٨ من ٢٤٠ ربع'), findsOneWidget);
  });

  testWidgets('personal khatma: a day already read can be taken back', (
    tester,
  ) async {
    await pumpApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => PersonalKhatmaScreen(
          services: services,
          clock: () => DateTime(2026, 12, 3, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('٣٠ يوم'));
    await tester.pumpAndSettle();
    expect(find.text('تراجع'), findsNothing);

    await tester.tap(find.text('قرأت الورد ده'));
    await tester.pumpAndSettle();
    expect(find.text('اتسجّل ورد النهارده'), findsOneWidget);
    expect(find.text('اتقرأ ٨ من ٢٤٠ ربع'), findsOneWidget);

    // The undo button next to day 1 in the plan, after a confirmation.
    final undoDay = find.descendant(
      of: find.byType(ListTile),
      matching: find.widgetWithText(TextButton, 'تراجع'),
    );
    await tester.scrollUntilVisible(
      undoDay,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(undoDay);
    await tester.pumpAndSettle();
    expect(find.textContaining('ترجّع ورد اليوم ١ مش مقروء؟'), findsOneWidget);
    await tester.tap(find.text('أيوه'));
    await tester.pumpAndSettle();
    expect(undoDay, findsNothing);
    await tester.scrollUntilVisible(
      find.text('اتقرأ ٠ من ٢٤٠ ربع'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('ورد النهارده · اليوم ١'), findsOneWidget);
  });

  testWidgets('personal khatma can be cancelled and started again', (
    tester,
  ) async {
    await pumpApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => PersonalKhatmaScreen(
          services: services,
          clock: () => DateTime(2026, 12, 3, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('خيارات أكتر'), findsNothing);
    await tester.tap(find.text('٣٠ يوم'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('خيارات أكتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الغي الختمة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تلغي ختمتك الشخصية'), findsOneWidget);
    await tester.tap(find.text('أيوه، الغيها'));
    await tester.pumpAndSettle();
    expect(find.text('الختمة اتلغت'), findsOneWidget);
    expect(find.text('٣٠ يوم'), findsOneWidget); // can start a new one
  });

  testWidgets('personal khatma: a 240-day plan reads a quarter a day', (
    tester,
  ) async {
    await pumpApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => PersonalKhatmaScreen(
          services: services,
          clock: () => DateTime(2026, 12, 3, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['٩٠ يوم', '١٢٠ يوم', '١٨٠ يوم']) {
      expect(find.text(label, skipOffstage: false), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.text('٢٤٠ يوم'), 200);
    await tester.tap(find.text('٢٤٠ يوم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قرأت الورد ده'));
    await tester.pumpAndSettle();
    expect(find.text('اتقرأ ١ من ٢٤٠ ربع'), findsOneWidget);
  });

  testWidgets('group list does not show personal khatmas', (tester) async {
    await repo.createPersonal(title: 'ختمتي', days: 30);
    await pumpApp(tester);
    await tester.tap(find.text('ختمة جماعية'));
    await tester.pumpAndSettle();
    expect(find.text('ختمتي'), findsNothing);
  });

  testWidgets(
    '+ claims a unit, name stays after reading, − only while unread',
    (tester) async {
      final id = await repo.create(
        KhatmaDraft(
          title: 'ختمة الأحزاب',
          unit: DivisionUnit.hizb,
          endsAt: DateTime(2030),
        ),
      );
      await repo.addMemberWithoutApp(id, 'عمو');
      final uncle = repo.members[id]!.last;
      await repo.claim(
        repo.khatmas[id]!,
        uncle.id,
        QuarterRange(5, 8),
      ); // hizb 2
      await repo.setRead(repo.claims[id]!.single.id, [5, 6, 7, 8], true);

      await pumpApp(tester);
      await tester.tap(find.text('ختمة جماعية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ختمة الأحزاب'));
      await tester.pumpAndSettle();

      // Read share keeps the reader's name, and has no (−).
      expect(find.text('عمو'), findsOneWidget);
      expect(find.text('اتقرأ'), findsOneWidget);
      expect(find.byIcon(Icons.remove_rounded), findsNothing);

      // (+) on hizb 1 claims it for me.
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      final mine = repo.claims[id]!.firstWhere((c) => c.range.first == 1);
      expect(mine.range, QuarterRange(1, 4));
      expect(find.text('محمد'), findsOneWidget);

      // (−) cancels it after confirming.
      await tester.tap(find.byIcon(Icons.remove_rounded));
      await tester.pumpAndSettle();
      expect(find.text('تلغي حجز الجزء ١ - الحزب ١؟'), findsOneWidget);
      await tester.tap(find.text('أيوه'));
      await tester.pumpAndSettle();
      expect(repo.claims[id]!.where((c) => c.range.first == 1), isEmpty);
      expect(find.text('محمد'), findsNothing);
    },
  );

  testWidgets('opening an invite link goes straight to the khatma preview', (
    tester,
  ) async {
    final other = FakeKhatmaRepository(myUserId: 'owner');
    await other.create(
      KhatmaDraft(
        title: 'ختمة من لينك',
        unit: DivisionUnit.juz,
        endsAt: DateTime(2030),
      ),
    );
    repo.khatmas.addAll(other.khatmas);
    repo.members.addAll(other.members);
    repo.claims.addAll(other.claims);
    services = AppServices(
      settings: services.settings,
      auth: services.auth,
      khatmas: repo,
      inviteCode: 'abc123',
    );
    await pumpApp(tester);
    expect(find.text('ختمة من لينك'), findsOneWidget);
    expect(find.text('انضم للختمة'), findsOneWidget);
  });
}
