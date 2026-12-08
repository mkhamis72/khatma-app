import 'package:material_ui/material_ui.dart';

import '../../core/adhkar/adhkar_alerts.dart';
import '../../core/adhkar/dhikr.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/confirm.dart';
import '../../l10n/app_localizations.dart';

/// What the edit screen hands back: the saved dhikr, or that it was deleted.
class DhikrEditResult {
  const DhikrEditResult.saved(CustomDhikr this.dhikr) : deleted = false;
  const DhikrEditResult.deleted() : dhikr = null, deleted = true;

  final CustomDhikr? dhikr;
  final bool deleted;
}

/// Adds or edits one of the user's own adhkar.
class DhikrEditScreen extends StatefulWidget {
  const DhikrEditScreen({
    super.key,
    this.initial,
    this.alerts = const NoAdhkarAlerts(),
  });

  final CustomDhikr? initial;
  final AdhkarAlerts alerts;

  @override
  State<DhikrEditScreen> createState() => _DhikrEditScreenState();
}

class _DhikrEditScreenState extends State<DhikrEditScreen> {
  late final _text = TextEditingController(text: widget.initial?.text);
  late int _count = widget.initial?.count ?? 1;
  late DhikrSlot _slot = widget.initial?.slot ?? DhikrSlot.morning;
  late int _minutes = widget.initial?.minutes ?? 12 * 60;
  late bool _remind = widget.initial?.remind ?? false;
  bool _showEmpty = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
    );
    if (time != null) setState(() => _minutes = time.hour * 60 + time.minute);
  }

  Future<void> _setRemind(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context).settingsReminderDenied;
    if (on && !await widget.alerts.requestPermission()) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    setState(() => _remind = on);
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _showEmpty = true);
      return;
    }
    final custom = _slot == DhikrSlot.custom;
    Navigator.pop(
      context,
      DhikrEditResult.saved(
        CustomDhikr(
          id:
              widget.initial?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          text: text,
          count: _count,
          slot: _slot,
          minutes: custom ? _minutes : null,
          remind: custom && _remind,
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    if (await confirm(context, l10n.adhkarDeleteConfirm)) {
      navigator.pop(const DhikrEditResult.deleted());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? l10n.adhkarAdd : l10n.adhkarEdit),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 8,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                labelText: l10n.adhkarText,
                border: const OutlineInputBorder(),
                errorText: _showEmpty ? l10n.adhkarEmptyText : null,
              ),
            ),
            const SizedBox(height: 20),
            Text(l10n.adhkarCount, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  key: const Key('countMinus'),
                  iconSize: 32,
                  onPressed: _count > 1 ? () => setState(() => _count--) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    arabicNumber(_count),
                    key: const Key('count'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                IconButton.filledTonal(
                  key: const Key('countPlus'),
                  iconSize: 32,
                  onPressed: _count < 1000
                      ? () => setState(() => _count++)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(l10n.adhkarWhen, style: theme.textTheme.titleLarge),
            RadioGroup<DhikrSlot>(
              groupValue: _slot,
              onChanged: (v) => setState(() => _slot = v!),
              child: Column(
                children: [
                  RadioListTile<DhikrSlot>(
                    title: Text(l10n.adhkarWhenMorning),
                    value: DhikrSlot.morning,
                  ),
                  RadioListTile<DhikrSlot>(
                    title: Text(l10n.adhkarWhenEvening),
                    value: DhikrSlot.evening,
                  ),
                  RadioListTile<DhikrSlot>(
                    title: Text(l10n.adhkarWhenCustom),
                    value: DhikrSlot.custom,
                  ),
                ],
              ),
            ),
            if (_slot == DhikrSlot.custom) ...[
              ListTile(
                leading: const Icon(Icons.schedule_rounded, size: 32),
                title: Text(
                  TimeOfDay(
                    hour: _minutes ~/ 60,
                    minute: _minutes % 60,
                  ).format(context),
                  style: theme.textTheme.titleLarge,
                ),
                trailing: const Icon(Icons.edit_rounded),
                onTap: _pickTime,
              ),
              if (widget.alerts.supported)
                SwitchListTile(
                  title: Text(
                    l10n.adhkarRemindMe,
                    style: theme.textTheme.titleMedium,
                  ),
                  value: _remind,
                  onChanged: _setRemind,
                ),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: _save, child: Text(l10n.save)),
            if (widget.initial != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _delete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.adhkarDelete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
