import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';
import 'package:khatma/domain/quran/mushaf.dart';
import 'package:khatma/domain/quran/reading_tracker.dart';
import 'package:khatma/features/mushaf/mushaf_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final mushaf = Mushaf.fromJson(
    File('assets/quran/hafs_pages.json').readAsStringSync(),
  );

  Future<AppSettings> settings() async {
    SharedPreferences.setMockInitialValues({});
    return AppSettings.load();
  }

  Widget app(Widget home) => MaterialApp(
    locale: const Locale('ar'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  Future<void> nextPage(WidgetTester tester) async {
    // Arabic books turn to the left: the next page comes from the left.
    await tester.fling(find.byType(PageView), const Offset(500, 0), 2000);
    await tester.pumpAndSettle();
  }

  testWidgets('turning through a share marks it read, with undo', (
    tester,
  ) async {
    final s = await settings();
    final calls = <(List<int>, bool)>[];
    await tester.pumpWidget(
      app(
        MushafScreen(
          settings: s,
          mushaf: mushaf,
          // Quarter 2 runs from page 5 to page 7.
          tracker: ReadingTracker(QuarterRange(2, 2)),
          onRead: (q, read) async => calls.add((q, read)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('٥'), findsOneWidget, reason: 'opens at the share');

    await nextPage(tester);
    await nextPage(tester);
    expect(find.text('٧'), findsOneWidget);
    expect(calls, isEmpty);
    expect(find.text('خلّصت النصيب'), findsOneWidget);

    await tester.tap(find.text('خلّصت النصيب'));
    await tester.pumpAndSettle();
    expect(calls.single.$1, [2]);
    expect(calls.single.$2, isTrue);
    expect(find.textContaining('اتسجّل إنك قريت'), findsOneWidget);
    expect(find.text('خلّصت نصيبك. تقبّل الله منك'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(calls.last.$1, [2]);
    expect(calls.last.$2, isFalse);
    expect(s.lastMushafPage, 7);
  });

  testWidgets('opens at the last page read and switches to large text', (
    tester,
  ) async {
    final s = await settings();
    s.lastMushafPage = 50;
    await tester.pumpWidget(app(MushafScreen(settings: s, mushaf: mushaf)));
    await tester.pumpAndSettle();
    expect(find.text('٥٠'), findsOneWidget);
    expect(find.text('سُورَةُ آل عِمران'), findsWidgets);

    await tester.tap(find.byTooltip('خط كبير'));
    await tester.pumpAndSettle();
    expect(s.mushafLargeText, isTrue);
    expect(find.byTooltip('شكل المصحف المطبوع'), findsOneWidget);
  });
}
