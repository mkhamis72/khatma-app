import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/support/support_info.dart';
import '../../l10n/app_localizations.dart';

/// The ways to send a donation, each with a big "Copy" button (and "Open"
/// for a link). Only the ways the owner filled in are listed.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key, required this.info, this.openUrl = _launch});

  final SupportInfo info;

  /// Opens a payment link (replaced in tests).
  final Future<void> Function(Uri url) openUrl;

  static Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ways = [
      (Icons.account_balance_rounded, l10n.supportInstapay, info.instapay),
      (
        Icons.phone_android_rounded,
        l10n.supportVodafoneCash,
        info.vodafoneCash,
      ),
      (Icons.public_rounded, l10n.supportPaypal, info.paypal),
    ].where((w) => w.$3.isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supportButton)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.supportHowTo, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final (icon, name, value) in ways)
              _Way(icon: icon, name: name, value: value, openUrl: openUrl),
            const SizedBox(height: 16),
            Text(
              l10n.supportThanks,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _Way extends StatelessWidget {
  const _Way({
    required this.icon,
    required this.name,
    required this.value,
    required this.openUrl,
  });

  final IconData icon;
  final String name;
  final String value;
  final Future<void> Function(Uri url) openUrl;

  Uri? get _link {
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' ? uri : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final link = _link;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 32, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: theme.textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            // Numbers and addresses read left to right.
            SelectableText(
              value,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.supportCopy),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: value));
                      messenger.showSnackBar(
                        SnackBar(content: Text(l10n.supportCopied)),
                      );
                    },
                  ),
                ),
                if (link != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(l10n.supportOpen),
                      onPressed: () => openUrl(link),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
