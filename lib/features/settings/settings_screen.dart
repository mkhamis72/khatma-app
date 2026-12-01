import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_settings.dart';
import '../../l10n/app_localizations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final labels = {
      FontSize.normal: l10n.fontSizeNormal,
      FontSize.large: l10n.fontSizeLarge,
      FontSize.larger: l10n.fontSizeLarger,
      FontSize.largest: l10n.fontSizeLargest,
    };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_rounded, size: 32),
              title: Text(
                l10n.settingsNightMode,
                style: theme.textTheme.titleLarge,
              ),
              subtitle: Text(l10n.settingsNightModeHint),
              value: settings.nightMode,
              onChanged: (v) => settings.nightMode = v,
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.settingsFontSize,
                style: theme.textTheme.titleLarge,
              ),
            ),
            RadioGroup<FontSize>(
              groupValue: settings.fontSize,
              onChanged: (v) => settings.fontSize = v!,
              child: Column(
                children: [
                  for (final size in FontSize.values)
                    RadioListTile<FontSize>(
                      title: Text(labels[size]!),
                      value: size,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    l10n.settingsFontPreview,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
