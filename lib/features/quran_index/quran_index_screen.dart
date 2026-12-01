import 'package:material_ui/material_ui.dart';

import '../../core/utils/arabic_numbers.dart';
import '../../domain/quran/quran.dart';
import '../../l10n/app_localizations.dart';

/// Lists the 30 juz and, inside each, its 8 quarters with where they start.
class QuranIndexScreen extends StatelessWidget {
  const QuranIndexScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    String n(int v) => arabicNumber(v);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeQuranIndex)),
      body: ListView.builder(
        itemCount: Quran.juzCount,
        itemBuilder: (context, i) {
          final juz = i + 1;
          final quarters = Quran.quarters.where((q) => q.juz == juz).toList();
          final first = quarters.first;
          return ExpansionTile(
            title: Text(
              l10n.juzTitle(n(juz)),
              style: theme.textTheme.titleLarge,
            ),
            subtitle: Text(
              l10n.quarterStart(
                first.startSurahName,
                n(first.startAyah),
                n(first.startPage),
              ),
            ),
            children: [
              for (final q in quarters)
                ListTile(
                  title: Text(
                    l10n.quarterTitle(n(q.hizb), n(q.positionInHizb)),
                  ),
                  subtitle: Text(
                    l10n.quarterStart(
                      q.startSurahName,
                      n(q.startAyah),
                      n(q.startPage),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
