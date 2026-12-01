import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/app.dart';
import 'package:khatma/app_services.dart';
import 'package:khatma/core/push/push_service.dart';
import 'package:khatma/core/settings/app_settings.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/features/khatma/khatma_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fake_auth.dart';
import 'fakes/fake_khatma_repository.dart';

class FakePush extends NoPush {
  int registered = 0;

  @override
  Future<void> register() async => registered++;
}

void main() {
  testWidgets('registers the phone and opens a tapped khatma', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = FakeKhatmaRepository();
    final push = FakePush();
    final services = AppServices(
      settings: await AppSettings.load(),
      auth: FakeAuthService(signedInAs: 'محمد'),
      khatmas: repo,
      push: push,
    );
    final id = await repo.create(
      KhatmaDraft(
        title: 'ختمة العيلة',
        unit: DivisionUnit.juz,
        endsAt: DateTime.now().add(const Duration(days: 7)),
      ),
    );

    await tester.pumpWidget(KhatmaApp(services: services));
    await tester.pumpAndSettle();
    expect(push.registered, 1);
    expect(find.byType(KhatmaScreen), findsNothing);

    push.openedKhatma.value = id;
    await tester.pumpAndSettle();

    expect(find.byType(KhatmaScreen), findsOneWidget);
    expect(find.text('ختمة العيلة'), findsWidgets);
    expect(push.openedKhatma.value, isNull);
  });
}
