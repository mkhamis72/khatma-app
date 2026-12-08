import 'package:material_ui/material_ui.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../core/backend/backend_config.dart';
import '../../core/duas/hisn_duas.dart';
import '../../l10n/app_localizations.dart';

/// The app owner's dua (kept in Arabic in every language), followed by the
/// sources, the user guide and the privacy policy.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, this.openUrl = _launch});

  /// Opens a web page (replaced in tests).
  final Future<void> Function(Uri url) openUrl;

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
                          duaOpening,
                          textAlign: TextAlign.justify,
                          style: body,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '﴿$verse﴾',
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
                          duaClosing,
                          textAlign: TextAlign.center,
                          style: body,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
