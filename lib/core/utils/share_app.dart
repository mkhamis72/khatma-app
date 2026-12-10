import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../backend/backend_config.dart';
import 'share.dart';

/// Shares the app: its logo as a picture with the invitation message
/// (features + download links) as the caption; text only if the phone or
/// browser can't share a picture.
Future<void> shareApp(BuildContext context) async {
  final text = AppLocalizations.of(context)
      .supportShareText(BackendConfig.androidUrl, BackendConfig.iphoneUrl);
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
    if (context.mounted) await shareOrCopy(context, ShareParams(text: text));
  }
}
