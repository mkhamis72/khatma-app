import 'package:material_ui/material_ui.dart';

import '../../domain/khatma/khatma_scope.dart';
import '../../l10n/app_localizations.dart';

String scopeName(AppLocalizations l10n, KhatmaScope scope) => switch (scope) {
  KhatmaScope.quran => l10n.scopeQuran,
  KhatmaScope.baqarah => l10n.scopeBaqarah,
};

/// "هتختم إيه؟": the whole Quran or Surat Al-Baqarah.
class ScopeChoice extends StatelessWidget {
  const ScopeChoice({super.key, required this.value, required this.onChanged});

  final KhatmaScope value;
  final ValueChanged<KhatmaScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.scopeQuestion, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in KhatmaScope.values)
              ChoiceChip(
                label: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Text(
                    scopeName(l10n, s),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                selected: s == value,
                onSelected: (_) => onChanged(s),
              ),
          ],
        ),
      ],
    );
  }
}
