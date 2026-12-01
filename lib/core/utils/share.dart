import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';

/// Opens the share sheet (WhatsApp etc.). Where the browser has none, the
/// text is copied so the user can paste it.
Future<void> shareOrCopy(BuildContext context, ShareParams params) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final result = await SharePlus.instance.share(params);
    if (result.status != ShareResultStatus.unavailable) return;
  } catch (_) {
    // Fall through to copying.
  }
  await Clipboard.setData(ClipboardData(text: params.text ?? ''));
  messenger.showSnackBar(SnackBar(content: Text(l10n.copiedToShare)));
}
