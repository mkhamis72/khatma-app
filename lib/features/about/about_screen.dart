import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/backend/backend_config.dart';
import '../../core/duas/hisn_duas.dart';
import '../../core/support/support_info.dart';
import '../../core/utils/share.dart';
import '../../l10n/app_localizations.dart';
import '../support/support_screen.dart';

/// The app owner's dua (kept in Arabic in every language), followed by a
/// way to support the app, the sources, the user guide and the privacy
/// policy.
class AboutScreen extends StatefulWidget {
  const AboutScreen({
    super.key,
    this.openUrl = _launch,
    this.support = const NoSupport(),
    this.playStore = BackendConfig.playStore,
  });

  /// Opens a web page (replaced in tests).
  final Future<void> Function(Uri url) openUrl;

  /// Where donations can be sent (hidden while empty).
  final SupportSource support;

  /// The Google Play build: ask for dua and sharing, never for money.
  final bool playStore;

  static Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  static const duaOpening =
      'أَسْأَلُ اللَّهَ تَعَالَى بِأَسْمَائِهِ الْحُسْنَى وَصِفَاتِهِ الْعُلَا أَنْ '
      'يَجْعَلَ هَذَا الْعَمَلَ خَالِصًا لِوَجْهِهِ الْكَرِيمِ، وَأَنْ يَنْفَعَ بِهِ '
      'طُلَّابَ الْعِلْمِ الْكِرَامَ، وَأَرْجُو كُلَّ قَارِئٍ كَرِيمٍ أَنْ يَدْعُوَ '
      'اللَّهَ سُبْحَانَهُ لِي وَلِوَالِدَيَّ وَأَهْلِ بَيْتِي وَعَائِلَتِي '
      'بِالْمَغْفِرَةِ، وَالرَّحْمَةِ، وَالْعِتْقِ مِنَ النَّارِ، وَالتَّوْفِيقِ، '
      'وَالثَّبَاتِ عَلَى الْحَقِّ، وَحُسْنِ الْخَاتِمَةِ، فَإِنَّ دَعْوَةَ '
      'الْمُسْلِمِ لِأَخِيهِ الْمُسْلِمِ بِظَهْرِ الْغَيْبِ مُسْتَجَابَةٌ. '
      'وَأَخْتِمُ بِقَوْلِ اللَّهِ تَعَالَى:';

  static const duaClosing =
      'وَآخِرُ دَعْوَانَا أَنِ الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ.\n\n'
      'وَصَلَّى اللَّهُ وَسَلَّمَ عَلَى نَبِيِّنَا مُحَمَّدٍ، '
      'وَالْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ.';

  /// Al-Hashr 59:10, taken from the Mushaf text used in the duas section.
  static String get verse => builtInDuas
      .expand((c) => c.duas)
      .firstWhere((d) => d.source == '(الحشر ١٠)')
      .text;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<SupportInfo> _support = widget.playStore
      ? Future.value(const SupportInfo())
      : widget.support.load();

  Future<void> Function(Uri url) get openUrl => widget.openUrl;

  /// Shares the app logo with the message as its caption; text only if
  /// the phone or browser can't share a picture.
  Future<void> _shareApp(String text) async {
    try {
      final logo = await rootBundle.load('assets/branding/logo.png');
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          files: [
            XFile.fromData(
              logo.buffer.asUint8List(),
              mimeType: 'image/png',
              name: 'khatma.png',
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) await shareOrCopy(context, ShareParams(text: text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final body = theme.textTheme.titleMedium?.copyWith(height: 1.9);

    Widget source(IconData icon, String title, String text) => ListTile(
      leading: Icon(icon, size: 32),
      title: Text(title, style: theme.textTheme.titleMedium),
      subtitle: Text(text),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const SizedBox(height: 16),
            Center(
              child: CircleAvatar(
                radius: 40,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.menu_book_rounded,
                  size: 44,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.appTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AboutScreen.duaOpening,
                          textAlign: TextAlign.justify,
                          style: body,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '﴿${AboutScreen.verse}﴾',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontFamily: 'UthmanicHafs',
                            height: 2,
                          ),
                        ),
                        Text(
                          '(الحشر: ١٠)',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AboutScreen.duaClosing,
                          textAlign: TextAlign.center,
                          style: body,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.playStore)
              _SupportCard(
                title: l10n.supportPlayTitle,
                text: l10n.supportPlayText,
                icon: Icons.share_rounded,
                button: l10n.supportShareApp,
                onPressed: () => _shareApp(
                  l10n.supportShareText(
                    BackendConfig.androidUrl,
                    BackendConfig.iphoneUrl,
                  ),
                ),
              )
            else
              FutureBuilder<SupportInfo>(
                future: _support,
                builder: (context, snap) {
                  final info = snap.data;
                  if (info == null || info.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return _SupportCard(
                    title: l10n.supportTitle,
                    text: l10n.supportText,
                    icon: Icons.volunteer_activism_rounded,
                    button: l10n.supportButton,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            SupportScreen(info: info, openUrl: openUrl),
                      ),
                    ),
                  );
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(l10n.aboutSources, style: theme.textTheme.titleLarge),
            ),
            source(
              Icons.auto_stories_rounded,
              l10n.settingsMushafSource,
              l10n.settingsMushafSourceText,
            ),
            source(
              Icons.front_hand_rounded,
              l10n.aboutSourceAdhkar,
              l10n.aboutSourceAdhkarText,
            ),
            source(
              Icons.mosque_rounded,
              l10n.aboutSourcePrayer,
              l10n.aboutSourcePrayerText,
            ),
            source(
              Icons.text_fields_rounded,
              l10n.aboutSourceFonts,
              l10n.aboutSourceFontsText,
            ),
            const Divider(),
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
          ],
        ),
      ),
    );
  }
}

/// A quiet card under the dua: one line of text and one big button.
class _SupportCard extends StatelessWidget {
  const _SupportCard({
    required this.title,
    required this.text,
    required this.icon,
    required this.button,
    required this.onPressed,
  });

  final String title;
  final String text;
  final IconData icon;
  final String button;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(text, style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: Icon(icon),
                label: Text(button),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  textStyle: theme.textTheme.titleMedium,
                ),
                onPressed: onPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
