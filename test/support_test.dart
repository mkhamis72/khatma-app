import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/support/support_info.dart';
import 'package:khatma/features/about/about_screen.dart';
import 'package:khatma/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _FixedSupport implements SupportSource {
  const _FixedSupport(this.info);
  final SupportInfo info;
  @override
  Future<SupportInfo> load() async => info;
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ar'),
  localizationsDelegates: [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no donation card while nothing is filled in', (tester) async {
    await tester.pumpWidget(
      _app(const AboutScreen(support: _FixedSupport(SupportInfo()))),
    );
    await tester.pumpAndSettle();
    // Sharing is always there.
    await _scrollTo(tester, find.text('شارك التطبيق'));
    await _scrollTo(tester, find.text('سياسة الخصوصية'));
    expect(find.text('ادعم التطبيق'), findsNothing);
  });

  testWidgets('donation card lists only the filled ways, copy and open', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final opened = <Uri>[];
    await tester.pumpWidget(
      _app(
        AboutScreen(
          support: const _FixedSupport(
            SupportInfo(
              vodafoneCash: '01000000000',
              paypal: 'https://paypal.me/khatma',
            ),
          ),
          openUrl: (u) async => opened.add(u),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'ادعم التطبيق');
    await _scrollTo(tester, button);
    expect(find.text('ساهم في استمرار التطبيق'), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('فودافون كاش'), findsOneWidget);
    expect(find.text('PayPal (من برّه مصر)'), findsOneWidget);
    expect(find.text('إنستاباي'), findsNothing);

    await tester.tap(find.text('انسخ').first);
    await tester.pumpAndSettle();
    expect(copied, '01000000000');
    expect(find.text('اتنسخ'), findsOneWidget);

    // Only the link gets an "Open" button.
    expect(find.text('افتح'), findsOneWidget);
    await tester.tap(find.text('افتح'));
    expect(opened, [Uri.parse('https://paypal.me/khatma')]);
  });

  testWidgets('the Play build asks only for dua and sharing', (tester) async {
    await tester.pumpWidget(
      _app(
        const AboutScreen(
          playStore: true,
          support: _FixedSupport(SupportInfo(vodafoneCash: '01000000000')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('شارك التطبيق'));
    expect(find.text('ادعمنا بالدعاء والمشاركة'), findsOneWidget);
    expect(find.text('ادعم التطبيق'), findsNothing);
    expect(find.textContaining('01000000000'), findsNothing);
  });

  test('support info reads a database row', () {
    final info = SupportInfo.fromRow({
      'instapay': ' khatma@instapay ',
      'vodafone_cash': null,
      'paypal': '',
    });
    expect(info.instapay, 'khatma@instapay');
    expect(info.vodafoneCash, '');
    expect(info.isEmpty, isFalse);
    expect(const SupportInfo().isEmpty, isTrue);
  });
}
