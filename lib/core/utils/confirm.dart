import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Asks a yes/no question in large text. True only when the user says yes.
Future<bool> confirm(BuildContext context, String question) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(question, style: Theme.of(context).textTheme.titleMedium),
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
  return ok == true;
}
