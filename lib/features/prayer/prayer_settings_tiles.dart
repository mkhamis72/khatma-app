import 'package:material_ui/material_ui.dart';

import '../../core/prayer/prayer_alerts.dart';
import '../../core/prayer/prayer_times.dart';
import '../../core/settings/app_settings.dart';
import '../../l10n/app_localizations.dart';

/// The prayer reminder switch, its sound and the calculation method; shown
/// in Settings and under the prayer times.
class PrayerSettingsTiles extends StatelessWidget {
  const PrayerSettingsTiles({
    super.key,
    required this.settings,
    required this.alerts,
  });

  final AppSettings settings;
  final PrayerAlerts alerts;

  Future<void> _setAlerts(BuildContext context, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context).settingsReminderDenied;
    if (on && !await alerts.requestPermission()) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    settings.prayerAlerts = on;
  }

  Future<void> _pickBefore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context).settingsReminderDenied;
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BeforePicker(current: settings.prayerBeforeMinutes),
    );
    if (picked == null) return;
    if (picked > 0 && !await alerts.requestPermission()) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    settings.prayerBeforeMinutes = picked;
  }

  Future<void> _pickMethod(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MethodPicker(settings: settings),
    );
    if (picked != null) settings.prayerMethod = picked.isEmpty ? null : picked;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final place = settings.place;
    final chosen = settings.prayerMethod;
    final String methodText;
    if (place == null) {
      methodText = chosen == null
          ? l10n.prayerMethodAuto('…')
          : methodName(l10n, chosen);
    } else {
      final method = methodName(l10n, prayerMethodFor(place, chosen));
      methodText = chosen == null ? l10n.prayerMethodAuto(method) : method;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (alerts.supported) ...[
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_rounded, size: 32),
            title: Text(l10n.prayerAlerts, style: theme.textTheme.titleLarge),
            subtitle: Text(
              settings.prayerAlerts && place == null
                  ? l10n.prayerAlertsNeedPlace
                  : l10n.prayerAlertsHint,
            ),
            value: settings.prayerAlerts,
            onChanged: (v) => _setAlerts(context, v),
          ),
          if (settings.prayerAlerts) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(l10n.prayerSound, style: theme.textTheme.titleLarge),
            ),
            RadioGroup<String>(
              groupValue: settings.prayerSound,
              onChanged: (v) => settings.prayerSound = v!,
              child: Column(
                children: [
                  for (final sound in ['', ...adhanSounds])
                    RadioListTile<String>(
                      title: Text(adhanName(l10n, sound)),
                      value: sound,
                      secondary: IconButton(
                        tooltip: l10n.prayerSoundTry,
                        icon: const Icon(Icons.volume_up_rounded),
                        onPressed: () => alerts.preview(sound),
                      ),
                    ),
                ],
              ),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.alarm_rounded, size: 32),
            title: Text(l10n.prayerBefore, style: theme.textTheme.titleLarge),
            subtitle: Text(
              settings.prayerBeforeMinutes > 0 && place == null
                  ? l10n.prayerAlertsNeedPlace
                  : beforeText(l10n, settings.prayerBeforeMinutes),
            ),
            trailing: const Icon(Icons.edit_rounded),
            onTap: () => _pickBefore(context),
          ),
        ],
        ListTile(
          leading: const Icon(Icons.calculate_rounded, size: 32),
          title: Text(l10n.prayerMethod, style: theme.textTheme.titleLarge),
          subtitle: Text(methodText),
          trailing: const Icon(Icons.edit_rounded),
          onTap: () => _pickMethod(context),
        ),
      ],
    );
  }
}

String methodName(AppLocalizations l10n, String method) {
  final names = prayerMethodNames[method];
  if (names == null) return method;
  return l10n.localeName == 'ar' ? names.$1 : names.$2;
}

String beforeText(AppLocalizations l10n, int minutes) =>
    minutes > 0 ? l10n.prayerBeforeOn(minutes) : l10n.prayerBeforeOff;

/// Lists "off" (returned as 0) and the minutes to choose from.
class _BeforePicker extends StatelessWidget {
  const _BeforePicker({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: RadioGroup<int>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  l10n.prayerBefore,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(l10n.prayerBeforeHint),
              ),
              for (final m in prayerBeforeChoices)
                RadioListTile<int>(
                  title: Text(
                    beforeText(l10n, m),
                    style: theme.textTheme.titleMedium,
                  ),
                  value: m,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lists "automatic" (returned as '') and every method.
class _MethodPicker extends StatelessWidget {
  const _MethodPicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final place = settings.place;
    final auto = place == null
        ? l10n.prayerMethodAuto('…')
        : l10n.prayerMethodAuto(methodName(l10n, prayerMethodFor(place, null)));
    final current = settings.prayerMethod ?? '';
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: RadioGroup<String>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.prayerMethod,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              RadioListTile<String>(title: Text(auto), value: ''),
              for (final m in prayerMethodNames.keys)
                RadioListTile<String>(
                  title: Text(methodName(l10n, m)),
                  value: m,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
