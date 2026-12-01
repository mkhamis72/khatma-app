# ختمة (Khatma)

Quran khatma app for individuals and family groups. Arabic first, built for
older users: large text, big buttons, few steps.

- **Stack:** Flutter (Android first, iOS later), Supabase + FCM (coming next).
- **Mushaf:** King Fahd Complex Madani Mushaf, Hafs, 604 pages.

## Install the test build

Open the [latest release](../../releases/tag/latest) on your phone, download
the `.apk` file and open it. Android may ask you to allow installing apps
from your browser the first time.

Every pull request also builds an APK; find it under the run's
**Artifacts** in the Actions tab.

## Project layout

```
lib/
  app.dart, main.dart       App shell: Arabic locale, RTL, theme, text size
  core/                     Settings, theme, helpers
  domain/quran/             Mushaf facts: 240 quarters, 114 surahs, pages
  domain/khatma/            Division units, claim rules, daily plans
  features/                 Screens
  l10n/                     Arabic (template) and English strings
tool/gen_quran_data.py      Regenerates lib/domain/quran/quran_data.dart
```

### Key rules

- A khatma is stored as **quarters 1–240**. A juz is 8 quarters, a hizb 4,
  half a hizb 2.
- The admin picks the unit; members claim any contiguous run of whole units,
  shares can be unequal, and shares never overlap
  (`lib/domain/khatma/claims.dart`).

## Develop

```
flutter pub get   # also generates localizations
flutter analyze
flutter test
```
