import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/adhkar/dhikr.dart';
import '../../core/adhkar/hisn_adhkar.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../l10n/app_localizations.dart';
import 'dhikr_edit_screen.dart';

/// Morning and evening adhkar from Hisn al-Muslim with a counter on each,
/// their daily reminders, and the user's own adhkar.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key, required this.services, this.clock});

  final AppServices services;

  /// The current time (replaced in tests).
  final DateTime Function()? clock;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  AppServices get services => widget.services;
  AppSettings get settings => services.settings;

  /// Times said so far, per tab and dhikr id.
  final _said = <String, int>{};

  void _tap(String key, int count) {
    final said = _said[key] ?? 0;
    if (said >= count) return;
    setState(() => _said[key] = said + 1);
    if (said + 1 == count) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _undo(String key) {
    final said = _said[key] ?? 0;
    if (said <= 0) return;
    HapticFeedback.selectionClick();
    setState(() => _said[key] = said - 1);
  }

  void _finish(String key, int count) {
    HapticFeedback.mediumImpact();
    setState(() => _said[key] = count);
  }

  void _clear(String key) {
    HapticFeedback.selectionClick();
    setState(() => _said.remove(key));
  }

  void _reset(String prefix) =>
      setState(() => _said.removeWhere((k, _) => k.startsWith(prefix)));

  Future<void> _setReminder(bool evening, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context).settingsReminderDenied;
    if (on && !await services.adhkarAlerts.requestPermission()) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    if (evening) {
      settings.eveningAdhkarAt = on ? AppSettings.defaultEveningAdhkar : null;
    } else {
      settings.morningAdhkarAt = on ? AppSettings.defaultMorningAdhkar : null;
    }
  }

  Future<void> _pickTime(bool evening, int minutes) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (time == null) return;
    final m = time.hour * 60 + time.minute;
    if (evening) {
      settings.eveningAdhkarAt = m;
    } else {
      settings.morningAdhkarAt = m;
    }
  }

  Future<void> _edit([CustomDhikr? dhikr]) async {
    final result = await Navigator.push<DhikrEditResult>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DhikrEditScreen(initial: dhikr, alerts: services.adhkarAlerts),
      ),
    );
    if (result == null) return;
    final list = [...settings.customAdhkar];
    final i = dhikr == null ? -1 : list.indexWhere((d) => d.id == dhikr.id);
    if (result.deleted) {
      if (i >= 0) list.removeAt(i);
    } else if (i >= 0) {
      list[i] = result.dhikr!;
    } else {
      list.add(result.dhikr!);
    }
    settings.customAdhkar = list;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hour = (widget.clock ?? DateTime.now)().hour;
    return DefaultTabController(
      length: 3,
      // Morning from dawn until early afternoon, evening after that.
      initialIndex: hour >= 3 && hour < 14 ? 0 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.adhkarTitle),
          bottom: TabBar(
            labelStyle: Theme.of(context).textTheme.titleMedium,
            tabs: [
              Tab(text: l10n.adhkarMorning),
              Tab(text: l10n.adhkarEvening),
              Tab(text: l10n.adhkarMine),
            ],
          ),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => TabBarView(
              children: [
                _list(context, evening: false),
                _list(context, evening: true),
                _mine(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  EdgeInsets _padding(BuildContext context) => EdgeInsets.fromLTRB(
    12,
    12,
    12,
    32 + MediaQuery.paddingOf(context).bottom,
  );

  Widget _list(BuildContext context, {required bool evening}) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final prefix = evening ? 'e:' : 'm:';
    final at = evening ? settings.eveningAdhkarAt : settings.morningAdhkarAt;
    final custom = settings.customAdhkar.where(
      (d) => d.slot == (evening ? DhikrSlot.evening : DhikrSlot.morning),
    );
    final items = [
      for (final d in builtInAdhkar)
        if (evening ? d.inEvening() : d.inMorning()) d,
      for (final d in custom) d.asDhikr,
    ];
    return ListView(
      key: PageStorageKey(prefix),
      padding: _padding(context),
      children: [
        if (services.adhkarAlerts.supported) ...[
          SwitchListTile(
            secondary: const Icon(Icons.alarm_rounded, size: 32),
            title: Text(
              evening ? l10n.adhkarRemindEvening : l10n.adhkarRemindMorning,
              style: theme.textTheme.titleLarge,
            ),
            subtitle: at == null
                ? null
                : Text(
                    l10n.adhkarRemindAt(
                      TimeOfDay(
                        hour: at ~/ 60,
                        minute: at % 60,
                      ).format(context),
                    ),
                  ),
            value: at != null,
            onChanged: (v) => _setReminder(evening, v),
          ),
          if (at != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _pickTime(evening, at),
                icon: const Icon(Icons.edit_rounded),
                label: Text(l10n.settingsReminderTime),
              ),
            ),
          const Divider(),
        ],
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(l10n.adhkarTapHint, style: theme.textTheme.bodyLarge),
        ),
        for (final d in items)
          DhikrCard(
            key: ValueKey('$prefix${d.id}'),
            dhikr: d,
            evening: evening,
            said: _said['$prefix${d.id}'] ?? 0,
            onTap: () => _tap('$prefix${d.id}', d.count),
            onUndo: () => _undo('$prefix${d.id}'),
            onAllDone: () => _finish('$prefix${d.id}', d.count),
            onNotDone: () => _clear('$prefix${d.id}'),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _reset(prefix),
          icon: const Icon(Icons.replay_rounded),
          label: Text(l10n.adhkarReset),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.adhkarSource,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _mine(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final list = settings.customAdhkar;
    return ListView(
      key: const PageStorageKey('mine'),
      padding: _padding(context),
      children: [
        FilledButton.icon(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.adhkarAdd),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.adhkarMineEmpty,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
        for (final d in list)
          DhikrCard(
            key: ValueKey('c:${d.id}'),
            dhikr: d.asDhikr,
            evening: false,
            said: _said['c:${d.id}'] ?? 0,
            onTap: () => _tap('c:${d.id}', d.count),
            onUndo: () => _undo('c:${d.id}'),
            onAllDone: () => _finish('c:${d.id}', d.count),
            onNotDone: () => _clear('c:${d.id}'),
            note: switch (d.slot) {
              DhikrSlot.evening => l10n.adhkarWhenEvening,
              DhikrSlot.custom when d.minutes != null => l10n.adhkarRemindAt(
                TimeOfDay(
                  hour: d.minutes! ~/ 60,
                  minute: d.minutes! % 60,
                ).format(context),
              ),
              _ => l10n.adhkarWhenMorning,
            },
            onEdit: () => _edit(d),
          ),
        if (list.isNotEmpty) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _reset('c:'),
            icon: const Icon(Icons.replay_rounded),
            label: Text(l10n.adhkarReset),
          ),
        ],
      ],
    );
  }
}

/// One dhikr with its counter; tapping it counts one saying, and the undo
/// button takes one back (for a tap by mistake).
class DhikrCard extends StatelessWidget {
  const DhikrCard({
    super.key,
    required this.dhikr,
    required this.evening,
    required this.said,
    required this.onTap,
    required this.onUndo,
    required this.onAllDone,
    required this.onNotDone,
    this.note,
    this.onEdit,
  });

  final Dhikr dhikr;
  final bool evening;
  final int said;
  final VoidCallback onTap;
  final VoidCallback onUndo;

  /// Marks the whole count as said at once.
  final VoidCallback onAllDone;

  /// Clears the count back to zero.
  final VoidCallback onNotDone;
  final String? note;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final left = dhikr.count - said;
    final done = left <= 0;
    final text = dhikr.textFor(evening: evening);
    final dim = done ? 0.55 : 1.0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: done ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Opacity(
                opacity: dim,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      text,
                      style: dhikr.quran
                          ? const TextStyle(
                              fontFamily: 'UthmanicHafs',
                              fontSize: 26,
                              height: 1.9,
                            )
                          : theme.textTheme.titleLarge?.copyWith(height: 1.9),
                    ),
                    if (dhikr.source != null) ...[
                      const SizedBox(height: 8),
                      Text(dhikr.source!, style: theme.textTheme.bodyMedium),
                    ],
                    if (note != null) ...[
                      const SizedBox(height: 8),
                      Text(note!, style: theme.textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
              if (dhikr.count > 1) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: said.clamp(0, dhikr.count) / dhikr.count,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: done ? Colors.green.shade700 : null,
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      dhikr.count > 1 && said > 0
                          ? l10n.adhkarProgress(
                              arabicNumber(said.clamp(0, dhikr.count)),
                              arabicNumber(dhikr.count),
                            )
                          : l10n.adhkarRepeat(arabicNumber(dhikr.count)),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: l10n.adhkarEdit,
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_rounded),
                    ),
                  const SizedBox(width: 4),
                  if (done)
                    Text(
                      l10n.adhkarDone,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: theme.colorScheme.primary,
                      child: Text(
                        arabicNumber(left),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              if (said > 0 || (dhikr.count > 1 && !done))
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    if (said > 0 && !done)
                      TextButton.icon(
                        onPressed: onUndo,
                        icon: const Icon(Icons.undo_rounded),
                        label: Text(l10n.adhkarUndoOne),
                      ),
                    if (done)
                      TextButton.icon(
                        onPressed: onNotDone,
                        icon: const Icon(Icons.undo_rounded),
                        label: Text(l10n.adhkarNotDone),
                      ),
                    if (dhikr.count > 1 && !done)
                      FilledButton.tonalIcon(
                        onPressed: onAllDone,
                        icon: const Icon(Icons.done_all_rounded),
                        label: Text(l10n.adhkarAllDone),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
