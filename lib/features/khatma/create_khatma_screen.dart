import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../domain/khatma/division_unit.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../domain/khatma/khatma.dart';
import '../../l10n/app_localizations.dart';
import 'labels.dart';
import 'scope_choice.dart';

/// One scrolling form with sensible defaults; most people only type a name.
class CreateKhatmaScreen extends StatefulWidget {
  const CreateKhatmaScreen({super.key, required this.services, this.now});

  final AppServices services;

  /// For tests.
  final DateTime? now;

  @override
  State<CreateKhatmaScreen> createState() => _CreateKhatmaScreenState();
}

class _CreateKhatmaScreenState extends State<CreateKhatmaScreen> {
  final _title = TextEditingController();
  final _dedicationName = TextEditingController();
  final _dua = TextEditingController();
  final _days = TextEditingController(text: '10');
  bool _duaEdited = false;

  DedicationType? _dedication;
  DivisionUnit _unit = DivisionUnit.juz;
  KhatmaScope _scope = KhatmaScope.quran;
  late DateTime _endDate = _today.add(const Duration(days: 7));
  Recurrence _recurrence = Recurrence.once;
  JoinMode _joinMode = JoinMode.link;
  bool _busy = false;
  String? _titleError;

  DateTime get _today {
    final now = widget.now ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    for (final c in [_title, _dedicationName, _dua, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refreshDua() {
    if (_duaEdited) return;
    final l10n = AppLocalizations.of(context);
    final name = _dedicationName.text.trim();
    _dua.text = switch (_dedication) {
      null => '',
      DedicationType.deceased => l10n.duaDeceased(name),
      DedicationType.healing => l10n.duaHealing(name),
      DedicationType.intention => l10n.duaIntention(name),
    };
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _today.add(const Duration(days: 1)),
      lastDate: _today.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_title.text.trim().isEmpty) {
      setState(() => _titleError = l10n.createNameRequired);
      return;
    }
    setState(() {
      _busy = true;
      _titleError = null;
    });
    try {
      final id = await widget.services.khatmas.create(
        KhatmaDraft(
          title: _title.text,
          scope: _scope,
          unit: _unit,
          // End of the chosen day.
          endsAt: DateTime(_endDate.year, _endDate.month, _endDate.day, 23, 59),
          joinMode: _joinMode,
          dedicationType: _dedication,
          dedicationName: _dedication == null ? null : _dedicationName.text,
          dedicationDua: _dedication == null ? null : _dua.text,
          recurrence: _recurrence,
          recurrenceDays: _recurrence == Recurrence.everyNDays
              ? (int.tryParse(_days.text) ?? 10).clamp(1, 365)
              : null,
        ),
      );
      if (mounted) Navigator.of(context).pop(id);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: theme.textTheme.titleLarge),
    );
    Widget choices<T>(
      Map<T, String> options,
      T value,
      ValueChanged<T> onChanged,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Text(e.value, style: theme.textTheme.titleMedium),
            ),
            selected: e.key == value,
            onSelected: (_) => onChanged(e.key),
          ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.createTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.createNameLabel, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              maxLength: 80,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: l10n.createNameHint,
                errorText: _titleError,
              ),
            ),
            const SizedBox(height: 8),
            ScopeChoice(
              value: _scope,
              onChanged: (v) => setState(() => _scope = v),
            ),
            heading(l10n.createDedication),
            choices<DedicationType?>(
              {
                null: l10n.dedicationNone,
                DedicationType.deceased: l10n.dedicationDeceased,
                DedicationType.healing: l10n.dedicationHealing,
                DedicationType.intention: l10n.dedicationIntention,
              },
              _dedication,
              (v) => setState(() {
                _dedication = v;
                _refreshDua();
              }),
            ),
            if (_dedication != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _dedicationName,
                maxLength: 80,
                style: theme.textTheme.titleMedium,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: switch (_dedication!) {
                    DedicationType.deceased =>
                      l10n.createDedicationNameDeceased,
                    DedicationType.healing => l10n.createDedicationNameHealing,
                    DedicationType.intention =>
                      l10n.createDedicationNameIntention,
                  },
                ),
                onChanged: (_) => setState(_refreshDua),
              ),
              TextField(
                controller: _dua,
                maxLines: 4,
                maxLength: 1000,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: l10n.createDua,
                ),
                onChanged: (_) => _duaEdited = true,
              ),
            ],
            heading(l10n.createUnit),
            choices<DivisionUnit>(
              {for (final u in DivisionUnit.values) u: unitName(l10n, u)},
              _unit,
              (v) => setState(() => _unit = v),
            ),
            heading(l10n.createEndDate),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_rounded),
              label: Text(
                formatDate(context, _endDate),
                style: theme.textTheme.titleMedium,
              ),
            ),
            heading(l10n.createRecurrence),
            choices<Recurrence>(
              {
                Recurrence.once: l10n.recurrenceOnce,
                Recurrence.weekly: l10n.recurrenceWeekly,
                Recurrence.monthly: l10n.recurrenceMonthly,
                Recurrence.everyNDays: l10n.recurrenceEveryNDays,
              },
              _recurrence,
              (v) => setState(() => _recurrence = v),
            ),
            if (_recurrence == Recurrence.everyNDays) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _days,
                keyboardType: TextInputType.number,
                style: theme.textTheme.titleMedium,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: l10n.createRecurrenceDays,
                ),
              ),
            ],
            heading(l10n.createJoinMode),
            RadioGroup<JoinMode>(
              groupValue: _joinMode,
              onChanged: (v) => setState(() => _joinMode = v!),
              child: Column(
                children: [
                  RadioListTile(
                    value: JoinMode.link,
                    title: Text(l10n.joinModeLink),
                  ),
                  RadioListTile(
                    value: JoinMode.approval,
                    title: Text(l10n.joinModeApproval),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Text(
                      l10n.createSubmit,
                      style: const TextStyle(fontSize: 22),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
