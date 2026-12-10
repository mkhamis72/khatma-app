import 'package:flutter_test/flutter_test.dart';
import 'package:khatma/core/backend/backend_config.dart';
import 'package:khatma/l10n/app_localizations_ar.dart';

void main() {
  test(
    'the share message points at the download pages for the newest build',
    () {
      final text = AppLocalizationsAr().supportShareText(
        BackendConfig.androidUrl,
        BackendConfig.iphoneUrl,
      );
      expect(text, contains('https://mkhamis72.github.io/khatma-app/android'));
      expect(text, contains('https://mkhamis72.github.io/khatma-app/iphone'));
      expect(text, contains('«ختمة - Khatma»'));
      expect(text, contains('صفحة صفحة'));
      expect(text, startsWith('السلام عليكم ورحمة الله\n'));
    },
  );
}
