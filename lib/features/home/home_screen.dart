import 'package:material_ui/material_ui.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../app_services.dart';
import '../../core/backend/backend_config.dart';
import '../../core/update/app_update.dart';
import '../../core/utils/share_app.dart';
import '../../l10n/app_localizations.dart';
import '../about/about_screen.dart';
import '../adhkar/adhkar_screen.dart';
import '../duas/duas_screen.dart';
import '../khatma/join_khatma_screen.dart';
import '../khatma/khatma_screen.dart';
import '../khatma/my_khatmas_screen.dart';
import '../khatma/personal_khatma_screen.dart';
import '../mushaf/mushaf_screen.dart';
import '../prayer/prayer_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran_index/quran_index_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.services,
    this.thisBuild = currentBuild,
    this.openUrl = _launch,
  });

  final AppServices services;

  /// This build's number (replaced in tests).
  final int thisBuild;

  /// Opens the download page (replaced in tests).
  final Future<void> Function(Uri url) openUrl;

  static Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppServices get services => widget.services;

  /// A newer APK is on the download link; null until known or dismissed.
  int? _newBuild;

  Future<void> _checkForUpdate() async {
    final latest = await services.updates.latestBuild();
    if (mounted && updateAvailable(latest, current: widget.thisBuild)) {
      setState(() => _newBuild = latest);
    }
  }

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
    services.push.register().ignore();
    services.push.openedKhatma.addListener(_openFromNotification);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openFromNotification(),
    );
    // Opened from an invite link: go straight to joining.
    final code = services.pendingInviteCode.value;
    if (code != null && code.trim().isNotEmpty) {
      services.pendingInviteCode.value = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                JoinKhatmaScreen(services: services, initialCode: code),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    services.push.openedKhatma.removeListener(_openFromNotification);
    super.dispose();
  }

  /// A tapped notification opens its khatma.
  void _openFromNotification() {
    final id = services.push.openedKhatma.value;
    if (id == null || !mounted) return;
    services.push.openedKhatma.value = null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KhatmaScreen(services: services, khatmaId: id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = services.auth;

    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_newBuild != null)
              _UpdateCard(
                onUpdate: () =>
                    widget.openUrl(Uri.parse(BackendConfig.androidUrl)),
                onLater: () => setState(() => _newBuild = null),
              ),
            if (auth.displayName case final name?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  l10n.homeGreeting(name),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            _HomeCard(
              icon: Icons.groups_rounded,
              title: l10n.homeGroupKhatma,
              subtitle: l10n.homeGroupKhatmaHint,
              onTap: () => open(MyKhatmasScreen(services: services)),
            ),
            _HomeCard(
              icon: Icons.menu_book_rounded,
              title: l10n.homeMyKhatma,
              subtitle: l10n.homeMyKhatmaHint,
              onTap: () => open(PersonalKhatmaScreen(services: services)),
            ),
            _HomeCard(
              icon: Icons.auto_stories_rounded,
              title: l10n.homeMushaf,
              subtitle: l10n.homeMushafHint,
              onTap: () => open(MushafScreen(settings: services.settings)),
            ),
            _HomeCard(
              icon: Icons.format_list_numbered_rtl_rounded,
              title: l10n.homeQuranIndex,
              subtitle: l10n.homeQuranIndexHint,
              onTap: () => open(QuranIndexScreen(settings: services.settings)),
            ),
            _HomeCard(
              icon: Icons.wb_twilight_rounded,
              title: l10n.homeAdhkar,
              subtitle: l10n.homeAdhkarHint,
              onTap: () => open(AdhkarScreen(services: services)),
            ),
            _HomeCard(
              icon: Icons.front_hand_rounded,
              title: l10n.homeDuas,
              subtitle: l10n.homeDuasHint,
              onTap: () => open(DuasScreen(settings: services.settings)),
            ),
            _HomeCard(
              icon: Icons.mosque_rounded,
              title: l10n.homePrayer,
              subtitle: l10n.homePrayerHint,
              onTap: () => open(PrayerScreen(services: services)),
            ),
            _HomeCard(
              icon: Icons.explore_rounded,
              title: l10n.homeQibla,
              subtitle: l10n.homeQiblaHint,
              onTap: () => open(QiblaScreen(services: services)),
            ),
            _HomeCard(
              icon: Icons.settings_rounded,
              title: l10n.homeSettings,
              onTap: () => open(
                SettingsScreen(
                  settings: services.settings,
                  auth: auth,
                  reminders: services.reminders,
                  push: services.push,
                  prayerAlerts: services.prayerAlerts,
                ),
              ),
            ),
            _HomeCard(
              icon: Icons.share_rounded,
              title: l10n.supportShareApp,
              subtitle: l10n.homeShareHint,
              onTap: () => shareApp(context),
            ),
            _HomeCard(
              icon: Icons.info_outline_rounded,
              title: l10n.homeAbout,
              onTap: () => open(AboutScreen(support: services.support)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "A new version is ready": opens the download page, which downloads the
/// newest APK; installing it keeps all data.
class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.onUpdate, required this.onLater});

  final VoidCallback onUpdate;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: scheme.tertiaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  size: 32,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.updateTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.updateText,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onTertiaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onUpdate,
              icon: const Icon(Icons.download_rounded),
              label: Text(l10n.updateNow, style: const TextStyle(fontSize: 20)),
            ),
            TextButton(onPressed: onLater, child: Text(l10n.updateLater)),
          ],
        ),
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icon, size: 44, color: theme.colorScheme.primary),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!, style: theme.textTheme.bodyLarge),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
