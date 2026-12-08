import 'package:material_ui/material_ui.dart';

import '../../core/duas/dua.dart';
import '../../core/duas/hisn_duas.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../l10n/app_localizations.dart';
import 'my_duas_screen.dart';

const _icons = <String, IconData>{
  'wake': Icons.wb_sunny_rounded,
  'sleep': Icons.bedtime_rounded,
  'khala': Icons.wc_rounded,
  'wudu': Icons.water_drop_rounded,
  'home': Icons.door_front_door_rounded,
  'mosque': Icons.mosque_rounded,
  'adhan': Icons.campaign_rounded,
  'afterPrayer': Icons.self_improvement_rounded,
  'food': Icons.restaurant_rounded,
  'clothes': Icons.checkroom_rounded,
  'travel': Icons.directions_car_rounded,
  'distress': Icons.favorite_rounded,
  'sick': Icons.healing_rounded,
  'deceased': Icons.spa_rounded,
  'weather': Icons.water_rounded,
  'daily': Icons.chat_bubble_rounded,
  'istikhara': Icons.alt_route_rounded,
  'quran': Icons.menu_book_rounded,
  'sunnah': Icons.auto_awesome_rounded,
};

/// Authentic duas for the day's occasions, grouped by occasion.
class DuasScreen extends StatelessWidget {
  const DuasScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.duasTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              color: theme.colorScheme.primaryContainer,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                leading: Icon(
                  Icons.edit_note_rounded,
                  size: 30,
                  color: theme.colorScheme.primary,
                ),
                title: Text(l10n.duasMine, style: theme.textTheme.titleLarge),
                subtitle: Text(l10n.duasMineHint),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MyDuasScreen(settings: settings),
                  ),
                ),
              ),
            ),
            for (final c in builtInDuas)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: Icon(
                    _icons[c.id] ?? Icons.front_hand_rounded,
                    size: 30,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(c.title, style: theme.textTheme.titleLarge),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DuaCategoryScreen(category: c),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              l10n.adhkarSource,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// The duas of one occasion. For the deceased, a switch picks the wording
/// for a man or a woman.
class DuaCategoryScreen extends StatefulWidget {
  const DuaCategoryScreen({super.key, required this.category});

  final DuaCategory category;

  @override
  State<DuaCategoryScreen> createState() => _DuaCategoryScreenState();
}

class _DuaCategoryScreenState extends State<DuaCategoryScreen> {
  bool _female = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = widget.category;
    return Scaffold(
      appBar: AppBar(title: Text(c.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (c.hasFemaleForms)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.duaForMale)),
                    ButtonSegment(value: true, label: Text(l10n.duaForFemale)),
                  ],
                  selected: {_female},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _female = s.first),
                ),
              ),
            for (final d in c.duas) _DuaCard(dua: d, female: _female),
          ],
        ),
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua, required this.female});

  final Dua dua;
  final bool female;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (dua.note != null) ...[
              Text(
                dua.note!,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            SelectableText(
              dua.textFor(female: female),
              style: dua.quran
                  ? const TextStyle(
                      fontFamily: 'UthmanicHafs',
                      fontSize: 26,
                      height: 1.9,
                    )
                  : theme.textTheme.titleLarge?.copyWith(height: 1.9),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: dua.source.isEmpty
                      ? const SizedBox.shrink()
                      : Text(dua.source, style: theme.textTheme.bodyMedium),
                ),
                if (dua.count > 1)
                  Chip(label: Text(l10n.duaTimes(arabicNumber(dua.count)))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
