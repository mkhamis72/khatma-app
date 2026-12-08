import 'package:material_ui/material_ui.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../core/backend/backend_config.dart';
import '../../core/prayer/prayer_alerts.dart';
import '../../core/push/push_service.dart';
import '../../core/reminders/reminder_service.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/confirm.dart';
import '../../data/auth_service.dart';
import '../../l10n/app_localizations.dart';
import '../prayer/prayer_settings_tiles.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.auth,
    this.reminders = const NoReminders(),
    this.push,
    this.prayerAlerts = const NoPrayerAlerts(),
    this.openUrl = _launch,
  });

  final AppSettings settings;
  final AuthService auth;
  final ReminderService reminders;
  final PushService? push;
  final PrayerAlerts prayerAlerts;

  /// Opens a web page (replaced in tests).
  final Future<void> Function(Uri url) openUrl;

  static Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  Future<void> _setReminder(BuildContext context, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context).settingsReminderDenied;
    if (!on) {
      settings.reminderMinutes = null;
      await reminders.cancel();
      return;
    }
    if (!await reminders.requestPermission()) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    await _schedule(AppSettings.defaultReminderMinutes);
  }

  Future<void> _pickReminderTime(BuildContext context, int minutes) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (time != null) await _schedule(time.hour * 60 + time.minute);
  }

  Future<void> _schedule(int minutes) async {
    settings.reminderMinutes = minutes;
    await reminders.scheduleDaily(minutes ~/ 60, minutes % 60);
  }

  Future<void> _linkGoogle(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await auth.continueWithGoogle();
      final text = switch (result) {
        GoogleResult.ok => l10n.googleLinked,
        GoogleResult.alreadyUsed => l10n.googleAlreadyUsed,
        GoogleResult.canceled => null,
      };
      if (text != null) messenger.showSnackBar(SnackBar(content: Text(text)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!await confirm(context, l10n.deleteAccountConfirm)) return;
    if (!context.mounted) return;
    if (!await confirm(context, l10n.deleteAccountConfirmAgain)) return;
    try {
      await push?.unregister();
    } catch (_) {
      // The account matters more than the phone's notifications.
    }
    try {
      await auth.deleteAccount();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    navigator.popUntil((r) => r.isFirst);
    messenger.showSnackBar(SnackBar(content: Text(l10n.deleteAccountDone)));
  }

  Future<void> _signOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.settingsSignOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.yes),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    try {
      await push?.unregister();
    } catch (_) {
      // Signing out matters more than the phone's notifications.
    }
    await auth.signOut();
  }

  Future<void> _editName(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initial: auth.displayName ?? ''),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await auth.updateDisplayName(name);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      }
    }
  }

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
        listenable: Listenable.merge([settings, auth]),
        builder: (context, _) => ListView(
          // Clear of Android's navigation buttons, with room to spare so
          // the last item is easy to see and tap.
          padding: EdgeInsets.only(
            top: 8,
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            ListTile(
              leading: const Icon(Icons.person_rounded, size: 32),
              title: Text(
                l10n.settingsYourName,
                style: theme.textTheme.titleLarge,
              ),
              subtitle: Text(auth.displayName ?? ''),
              trailing: const Icon(Icons.edit_rounded),
              onTap: () => _editName(context),
            ),
            if (auth.isGuest && auth.googleAvailable)
              ListTile(
                leading: const Icon(Icons.account_circle_rounded, size: 32),
                title: Text(
                  l10n.settingsLinkGoogle,
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(l10n.settingsLinkGoogleHint),
                onTap: () => _linkGoogle(context),
              ),
            if (!auth.isGuest && auth.email != null) ...[
              ListTile(
                leading: const Icon(Icons.account_circle_rounded, size: 32),
                title: Text(
                  l10n.settingsGoogleLinked,
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(auth.email!),
              ),
              ListTile(
                leading: const Icon(Icons.logout_rounded, size: 32),
                title: Text(
                  l10n.settingsSignOut,
                  style: theme.textTheme.titleLarge,
                ),
                onTap: () => _signOut(context),
              ),
            ],
            if (reminders.supported) ...[
              const Divider(),
              SwitchListTile(
                secondary: const Icon(Icons.alarm_rounded, size: 32),
                title: Text(
                  l10n.settingsReminder,
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(l10n.settingsReminderOffHint),
                value: settings.reminderMinutes != null,
                onChanged: (v) => _setReminder(context, v),
              ),
              if (settings.reminderMinutes case final m?)
                ListTile(
                  leading: const Icon(Icons.schedule_rounded, size: 32),
                  title: Text(
                    l10n.settingsReminderTime,
                    style: theme.textTheme.titleLarge,
                  ),
                  subtitle: Text(
                    TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context),
                    style: theme.textTheme.titleMedium,
                  ),
                  trailing: const Icon(Icons.edit_rounded),
                  onTap: () => _pickReminderTime(context, m),
                ),
            ],
            const Divider(),
            PrayerSettingsTiles(settings: settings, alerts: prayerAlerts),
            const Divider(),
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
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded, size: 32),
              title: Text(
                l10n.settingsMushafSource,
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(l10n.settingsMushafSourceText),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, size: 32),
              title: Text(
                l10n.settingsGuide,
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(l10n.settingsGuideHint),
              trailing: const Icon(Icons.download_rounded),
              onTap: () => openUrl(Uri.parse(BackendConfig.guideUrl)),
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined, size: 32),
              title: Text(
                l10n.settingsPrivacy,
                style: theme.textTheme.titleMedium,
              ),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => openUrl(Uri.parse(BackendConfig.privacyUrl)),
            ),
            if (auth.isSignedIn) ...[
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.delete_forever_rounded,
                  size: 32,
                  color: theme.colorScheme.error,
                ),
                title: Text(
                  l10n.deleteAccount,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                onTap: () => _deleteAccount(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsEditName),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
