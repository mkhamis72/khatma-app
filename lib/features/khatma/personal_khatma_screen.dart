import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/utils/confirm.dart';
import '../../domain/khatma/daily_plan.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../domain/khatma/quarter_range.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/quran/reading_tracker.dart';
import '../mushaf/mushaf_screen.dart';
import 'completion_screen.dart';
import 'labels.dart';
import 'scope_choice.dart';

/// A personal khatma: pick a length, then read one portion a day.
class PersonalKhatmaScreen extends StatefulWidget {
  const PersonalKhatmaScreen({
    super.key,
    required this.services,
    this.clock = DateTime.now,
  });

  final AppServices services;

  /// For tests.
  final DateTime Function() clock;

  @override
  State<PersonalKhatmaScreen> createState() => _PersonalKhatmaScreenState();
}

class _PersonalKhatmaScreenState extends State<PersonalKhatmaScreen> {
  KhatmaDetails? _details;
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.services.khatmas.myPersonalKhatma();
      if (!mounted) return;
      setState(() {
        _details = d;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e;
        });
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _start(KhatmaScope scope, int days) => _run(() async {
    final l10n = AppLocalizations.of(context);
    await widget.services.khatmas.createPersonal(
      title: scope == KhatmaScope.baqarah
          ? l10n.baqarahDefaultTitle
          : l10n.personalDefaultTitle,
      days: days,
      scope: scope,
    );
  });

  Future<void> _cancel(KhatmaDetails d) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      l10n.cancelPersonalConfirm,
      yes: l10n.cancelKhatmaYes,
      no: l10n.cancelKhatmaNo,
    );
    if (!ok) return;
    await _run(() => widget.services.khatmas.cancel(d.khatma.id));
    if (_details == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.cancelKhatmaDone)));
    }
  }

  Future<void> _markRead(
    KhatmaDetails d,
    ({int first, int last}) portion,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final claim = d.claims.single;
    final quarters = QuarterRange(portion.first, portion.last).quarters;
    await _run(() => widget.services.khatmas.setRead(claim.id, quarters, true));
    final after = _details;
    if (after != null && mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(l10n.personalMarkedToday),
            action: SnackBarAction(
              label: l10n.undo,
              onPressed: () => _run(
                () =>
                    widget.services.khatmas.setRead(claim.id, quarters, false),
              ),
            ),
          ),
        );
    }
    if (after == null && mounted) {
      // Finished: the database closed the khatma.
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CompletionScreen(
            khatma: d.khatma,
            round: CompletedRound(
              round: 1,
              completedAt: widget.clock(),
              participants: 1,
            ),
          ),
        ),
      );
    }
  }

  /// Takes back a day's reading after asking.
  Future<void> _undoDay(
    KhatmaDetails d,
    int day,
    ({int first, int last}) portion,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      l10n.personalUndoDayConfirm(l10n.personalDayN(n(day + 1))),
    );
    if (!ok) return;
    await _run(
      () => widget.services.khatmas.setRead(
        d.claims.single.id,
        QuarterRange(portion.first, portion.last).quarters,
        false,
      ),
    );
  }

  /// Reads today's portion in the Mushaf; quarters are marked as pages turn.
  Future<void> _readInMushaf(
    KhatmaDetails d,
    ({int first, int last}) portion,
  ) async {
    final claim = d.claims.single;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MushafScreen(
          settings: widget.services.settings,
          tracker: ReadingTracker(
            QuarterRange(portion.first, portion.last),
            alreadyRead: claim.readQuarters,
            scope: d.khatma.scope,
          ),
          progressKey: claim.id,
          onRead: (quarters, read) =>
              widget.services.khatmas.setRead(claim.id, quarters, read),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = _details;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.personalTitle),
        actions: [
          if (d != null)
            PopupMenuButton<String>(
              tooltip: l10n.khatmaMore,
              icon: const Icon(Icons.more_vert_rounded, size: 30),
              enabled: !_busy,
              onSelected: (_) => _cancel(d),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'cancel', child: Text(l10n.cancelKhatma)),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.errorNoConnection),
                    TextButton(onPressed: _load, child: Text(l10n.retry)),
                  ],
                ),
              )
            : d == null
            ? _StartView(busy: _busy, onStart: _start)
            : _PlanView(
                details: d,
                today: widget.clock(),
                busy: _busy,
                onRead: (p) => _markRead(d, p),
                onOpenMushaf: (p) => _readInMushaf(d, p),
                onUndoDay: (i, p) => _undoDay(d, i, p),
              ),
      ),
    );
  }
}

class _StartView extends StatefulWidget {
  const _StartView({required this.busy, required this.onStart});

  final bool busy;
  final void Function(KhatmaScope scope, int days) onStart;

  @override
  State<_StartView> createState() => _StartViewState();
}

class _StartViewState extends State<_StartView> {
  KhatmaScope _scope = KhatmaScope.quran;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dayOptions = _scope == KhatmaScope.baqarah
        ? const [1, 2, 3, 5, 7, 10, 20]
        : const [7, 10, 15, 30, 60, 90, 120, 180, 240];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(l10n.personalStartTitle, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        ScopeChoice(
          value: _scope,
          onChanged: (v) => setState(() => _scope = v),
        ),
        const SizedBox(height: 16),
        Text(l10n.personalStartHint, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 20),
        for (final days in dayOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton(
              onPressed: widget.busy
                  ? null
                  : () => widget.onStart(_scope, days),
              child: Text(
                days == 1 ? l10n.personalOneDay : l10n.personalDays(n(days)),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
      ],
    );
  }
}

class _PlanView extends StatelessWidget {
  const _PlanView({
    required this.details,
    required this.today,
    required this.busy,
    required this.onRead,
    required this.onOpenMushaf,
    required this.onUndoDay,
  });

  final KhatmaDetails details;
  final DateTime today;
  final bool busy;
  final ValueChanged<({int first, int last})> onRead;
  final ValueChanged<({int first, int last})> onOpenMushaf;
  final void Function(int day, ({int first, int last}) portion) onUndoDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final k = details.khatma;
    final start = k.createdAt ?? today;
    final days =
        DateTime(
          k.endsAt.year,
          k.endsAt.month,
          k.endsAt.day,
        ).difference(DateTime(start.year, start.month, start.day)).inDays +
        1;
    final total = k.scope.quarterCount;
    final plan = dailyQuarterPlan(days.clamp(1, total), total: total);
    final status = PlanStatus(
      plan: plan,
      startDate: start,
      today: today,
      readQuarters: details.claims.firstOrNull?.readQuarters ?? const {},
    );
    final next = status.nextDay;
    final readQuarters = details.claims.firstOrNull?.readQuarters ?? const {};
    bool anyRead(({int first, int last}) p) =>
        QuarterRange(p.first, p.last).quarters.any(readQuarters.contains);

    String portionLabel(({int first, int last}) p) => p.first == p.last
        ? quarterLabel(l10n, p.first)
        : l10n.claimRange(
            quarterLabel(l10n, p.first),
            quarterLabel(l10n, p.last),
          );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LinearProgressIndicator(
          value: details.quartersRead / total,
          minHeight: 12,
          borderRadius: BorderRadius.circular(6),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.khatmaProgress(n(details.quartersRead), n(total)),
          style: theme.textTheme.titleMedium,
        ),
        Text(
          status.daysBehind > 0
              ? l10n.personalBehind(n(status.daysBehind))
              : l10n.personalOnTrack,
        ),
        const SizedBox(height: 16),
        if (next == null)
          Text(l10n.personalAllDone, style: theme.textTheme.headlineSmall)
        else
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${l10n.personalToday} · ${l10n.personalDayN(n(next + 1))}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    portionLabel(plan[next]),
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    startsAt(l10n, plan[next].first, k.scope),
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: busy ? null : () => onOpenMushaf(plan[next]),
                    icon: const Icon(Icons.menu_book_rounded),
                    label: Text(
                      l10n.readingOpenMushaf,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => onRead(plan[next]),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      l10n.personalReadToday,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text(l10n.personalPlan, style: theme.textTheme.titleLarge),
        for (var i = 0; i < plan.length; i++)
          ListTile(
            leading: Icon(
              status.isDayDone(i)
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              color: status.isDayDone(i) ? theme.colorScheme.primary : null,
              size: 30,
            ),
            title: Text(
              l10n.personalDayN(n(i + 1)),
              style: theme.textTheme.titleMedium,
            ),
            subtitle: Text(portionLabel(plan[i])),
            selected: i == status.todayIndex,
            trailing: anyRead(plan[i])
                ? TextButton.icon(
                    onPressed: busy ? null : () => onUndoDay(i, plan[i]),
                    icon: const Icon(Icons.undo_rounded),
                    label: Text(l10n.personalUndoDay),
                  )
                : null,
          ),
      ],
    );
  }
}
