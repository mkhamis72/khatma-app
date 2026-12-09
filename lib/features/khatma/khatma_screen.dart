import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_services.dart';
import '../../core/backend/backend_config.dart';
import '../../core/utils/confirm.dart';
import '../../core/utils/share.dart';
import '../../data/khatma_repository.dart';
import '../../domain/khatma/division_unit.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/quarter_range.dart';
import '../../domain/quran/reading_tracker.dart';
import '../mushaf/mushaf_screen.dart';
import '../../l10n/app_localizations.dart';
import 'completion_screen.dart';
import 'labels.dart';
import 'members_screen.dart';
import 'summary_screen.dart';

/// One khatma: dedication, progress, and every unit with who has it.
class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({
    super.key,
    required this.services,
    required this.khatmaId,
    this.clock = DateTime.now,
  });

  final AppServices services;
  final String khatmaId;

  /// For tests.
  final DateTime Function() clock;

  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  KhatmaDetails? _details;
  Object? _error;
  StreamSubscription<void>? _changes;
  Timer? _debounce;

  KhatmaRepository get _repo => widget.services.khatmas;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = _repo.changes(widget.khatmaId).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), _load);
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _repo.details(widget.khatmaId);
      if (mounted) {
        setState(() {
          _details = d;
          _error = null;
        });
        _celebrateIfNew(d);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Opens the completion screen once per finished round on this device.
  void _celebrateIfNew(KhatmaDetails d) {
    final last = d.lastCompleted;
    final settings = widget.services.settings;
    if (last == null || settings.seenRound(d.khatma.id) >= last.round) return;
    settings.markRoundSeen(d.khatma.id, last.round);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CompletionScreen(khatma: d.khatma, round: last),
        ),
      );
    });
  }

  Future<void> _postpone(KhatmaDetails d) async {
    final l10n = AppLocalizations.of(context);
    final now = widget.clock();
    final today = DateTime(now.year, now.month, now.day);
    final current = d.khatma.endsAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: (current.isAfter(today) ? current : today).add(
        const Duration(days: 3),
      ),
      firstDate: today.add(const Duration(days: 1)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    final endsAt = DateTime(picked.year, picked.month, picked.day, 23, 59);
    final messenger = ScaffoldMessenger.of(context);
    final text = l10n.postponed(formatDate(context, endsAt));
    await _act(() => _repo.postpone(d.khatma.id, endsAt));
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _reopenLate(KhatmaDetails d) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReopenSheet(
        details: d,
        onReopen: (claim) => _act(() => _repo.reopenClaim(claim.id)),
      ),
    );
  }

  /// The (+) button: claim one unit for myself right away.
  Future<void> _quickClaim(KhatmaDetails d, QuarterRange unitRange) async {
    final me = d.me;
    if (me == null) return;
    await _act(() => _repo.claim(d.khatma, me.id, unitRange));
  }

  /// The (−) button: cancel one unread unit, after a confirmation.
  Future<void> _cancelUnit(KhatmaDetails d, QuarterRange unitRange) async {
    final l10n = AppLocalizations.of(context);
    final claim = d.claimAt(unitRange.first);
    if (claim == null) return;
    final label = unitLabel(
      l10n,
      d.khatma.unit,
      unitIndexOf(d.khatma.unit, unitRange.first),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          l10n.cancelClaimConfirm(label),
          style: Theme.of(context).textTheme.titleMedium,
        ),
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
    if (ok != true) return;
    await _act(() => _repo.releaseUnits(claim.id, unitRange));
  }

  Future<void> _leave(KhatmaDetails d) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await confirm(context, l10n.leaveKhatmaConfirm(d.khatma.title));
    if (!ok) return;
    try {
      await _repo.leave(d.khatma.id);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.leaveKhatmaDone)));
    navigator.pop();
  }

  Future<void> _cancel(KhatmaDetails d) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await confirm(
      context,
      l10n.cancelKhatmaConfirm(d.khatma.title),
      yes: l10n.cancelKhatmaYes,
      no: l10n.cancelKhatmaNo,
    );
    if (!ok) return;
    try {
      await _repo.cancel(d.khatma.id);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.cancelKhatmaDone)));
    navigator.pop();
  }

  /// Runs a change, shows a message on failure, then reloads.
  Future<void> _act(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on ShareTaken {
      messenger.showSnackBar(SnackBar(content: Text(l10n.claimTaken)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
    }
    await _load();
  }

  void _invite(KhatmaDetails d) {
    final l10n = AppLocalizations.of(context);
    final k = d.khatma;
    final dedication = dedicationLine(l10n, k.dedicationType, k.dedicationName);
    final link = Uri.parse(BackendConfig.webAppUrl)
        .replace(queryParameters: {'invite': k.inviteCode})
        .toString();
    shareOrCopy(
      context,
      ShareParams(
        text: l10n.inviteMessage(
          k.title,
          dedication == null ? '' : ' $dedication',
          link,
          BackendConfig.androidDownloadUrl,
          k.inviteCode,
        ),
      ),
    );
  }

  Future<void> _onUnitTap(KhatmaDetails d, QuarterRange unitRange) async {
    final l10n = AppLocalizations.of(context);
    final claim = d.claimAt(unitRange.first);
    if (claim == null) {
      final result = await showModalBottomSheet<(String, QuarterRange)>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _ClaimSheet(details: d, start: unitRange),
      );
      if (result != null) {
        await _act(() => _repo.claim(d.khatma, result.$1, result.$2));
      }
      return;
    }
    final owner = d.memberById(claim.memberId);
    final canAct = owner != null && (owner.userId == d.myUserId || d.iAmAdmin);
    if (!canAct) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.takenBy(owner?.displayName ?? ''))),
        );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReadingSheet(
        details: d,
        claim: claim,
        ownerName: owner.displayName,
        onSetRead: (quarters, read) =>
            _act(() => _repo.setRead(claim.id, quarters, read)),
        onRelease: () => _act(() => _repo.unclaim(claim.id)),
        onOpenMushaf: () => _openMushaf(claim),
      ),
    );
  }

  /// Reads the share in the Mushaf; quarters are marked as pages turn.
  Future<void> _openMushaf(Claim claim) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MushafScreen(
          settings: widget.services.settings,
          tracker: ReadingTracker(
            claim.range,
            alreadyRead: claim.readQuarters,
            scope: _details?.khatma.scope ?? KhatmaScope.quran,
          ),
          progressKey: claim.id,
          onRead: (quarters, read) => _repo.setRead(claim.id, quarters, read),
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
        title: Text(d?.khatma.title ?? ''),
        actions: [
          if (d != null)
            IconButton(
              tooltip: l10n.summaryTitle,
              icon: const Icon(Icons.summarize_rounded, size: 30),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SummaryScreen(details: d),
                ),
              ),
            ),
          if (d != null)
            IconButton(
              tooltip: l10n.khatmaMembers,
              icon: const Icon(Icons.people_alt_rounded, size: 30),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MembersScreen(
                      services: widget.services,
                      khatmaId: d.khatma.id,
                    ),
                  ),
                );
                await _load();
              },
            ),
          if (d != null && d.me != null)
            PopupMenuButton<String>(
              tooltip: l10n.khatmaMore,
              icon: const Icon(Icons.more_vert_rounded, size: 30),
              onSelected: (v) => v == 'cancel' ? _cancel(d) : _leave(d),
              itemBuilder: (_) => [
                if (d.me!.role == MemberRole.owner)
                  PopupMenuItem(value: 'cancel', child: Text(l10n.cancelKhatma))
                else
                  PopupMenuItem(value: 'leave', child: Text(l10n.leaveKhatma)),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: switch ((d, _error)) {
          (null, null) => const Center(child: CircularProgressIndicator()),
          (null, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.errorNoConnection),
                TextButton(onPressed: _load, child: Text(l10n.retry)),
              ],
            ),
          ),
          (final KhatmaDetails d, _) => RefreshIndicator(
            onRefresh: _load,
            child: _UnitList(
              details: d,
              header: _Header(
                details: d,
                now: widget.clock(),
                onInvite: () => _invite(d),
                onPostpone: () => _postpone(d),
                onReopen: () => _reopenLate(d),
                onOpenCompletion: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompletionScreen(
                      khatma: d.khatma,
                      round: d.lastCompleted!,
                    ),
                  ),
                ),
              ),
              onTap: (r) => _onUnitTap(d, r),
              onAdd: (r) => _quickClaim(d, r),
              onRemove: (r) => _cancelUnit(d, r),
            ),
          ),
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.details,
    required this.now,
    required this.onInvite,
    required this.onPostpone,
    required this.onReopen,
    required this.onOpenCompletion,
  });

  final KhatmaDetails details;
  final DateTime now;
  final VoidCallback onInvite;
  final VoidCallback onPostpone;
  final VoidCallback onReopen;
  final VoidCallback onOpenCompletion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final k = details.khatma;
    final dedication = dedicationLine(l10n, k.dedicationType, k.dedicationName);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (details.iAmAdmin && details.deadlineNear(now))
            _DeadlineCard(
              details: details,
              passed: details.deadlinePassed(now),
              onPostpone: onPostpone,
              onReopen: onReopen,
            ),
          if (k.isCompleted)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                k.scope == KhatmaScope.baqarah
                    ? l10n.completedTitleBaqarah
                    : l10n.completedTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          if (k.scope == KhatmaScope.baqarah)
            Text(
              l10n.khatmaScopeBaqarahTag,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
              textAlign: TextAlign.center,
            ),
          if (dedication != null)
            Text(
              dedication,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
          if (k.dedicationDua case final dua? when dua.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                dua,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          if (details.lastCompleted != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton.icon(
                onPressed: onOpenCompletion,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(l10n.completedOpen),
              ),
            ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value:
                (k.isCompleted ? k.scope.quarterCount : details.quartersRead) /
                k.scope.quarterCount,
            minHeight: 12,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.khatmaProgress(
              n(k.isCompleted ? k.scope.quarterCount : details.quartersRead),
              n(k.scope.quarterCount),
            ),
            style: theme.textTheme.titleMedium,
          ),
          Text(l10n.khatmaEnds(formatDate(context, k.endsAt))),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: onInvite,
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.khatmaInvite),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SelectableText(
              l10n.inviteCode(k.inviteCode),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitList extends StatelessWidget {
  const _UnitList({
    required this.details,
    required this.header,
    required this.onTap,
    required this.onAdd,
    required this.onRemove,
  });

  final KhatmaDetails details;
  final Widget header;
  final ValueChanged<QuarterRange> onTap;
  final ValueChanged<QuarterRange> onAdd;
  final ValueChanged<QuarterRange> onRemove;

  @override
  Widget build(BuildContext context) {
    final unit = details.khatma.unit;
    final scope = details.khatma.scope;
    return ListView.builder(
      itemCount: scope.unitCount(unit) + 1,
      itemBuilder: (context, i) => i == 0
          ? header
          : _UnitTile(
              details: details,
              index: i,
              onTap: () => onTap(scope.unit(unit, i)),
              onAdd: () => onAdd(scope.unit(unit, i)),
              onRemove: () => onRemove(scope.unit(unit, i)),
            ),
    );
  }
}

class _UnitTile extends StatelessWidget {
  const _UnitTile({
    required this.details,
    required this.index,
    required this.onTap,
    required this.onAdd,
    required this.onRemove,
  });

  final KhatmaDetails details;
  final int index;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unit = details.khatma.unit;
    final scope = details.khatma.scope;
    final range = scope.unit(unit, index);
    final claim = details.claimAt(range.first);
    final owner = claim == null ? null : details.memberById(claim.memberId);
    final isMine = owner != null && owner.userId == details.myUserId;
    final canAct = owner != null && (isMine || details.iAmAdmin);
    final read = claim == null
        ? 0
        : range.quarters.where(claim.readQuarters.contains).length;
    final done = claim != null && read == range.length;
    final active = details.khatma.isActive;

    final (Color bg, Color fg) = switch ((claim, done, isMine)) {
      (null, _, _) => (scheme.surfaceContainerLow, scheme.onSurface),
      (_, true, _) => (scheme.primaryContainer, scheme.onPrimaryContainer),
      (_, _, true) => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      _ => (scheme.secondaryContainer, scheme.onSecondaryContainer),
    };

    final String status = switch ((owner, done, read)) {
      (null, _, _) => l10n.unitFree,
      (_, true, _) => l10n.unitDone,
      (_, _, > 0) => '${n(read)}/${n(range.length)}',
      _ => '',
    };

    return Card(
      color: bg,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: active ? onTap : null,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unitLabel(l10n, unit, index),
                      style: theme.textTheme.titleLarge?.copyWith(color: fg),
                    ),
                    Text(
                      startsAt(l10n, range.first, scope),
                      style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                    ),
                    // The reader's name stays, before and after reading.
                    if (owner != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : Icons.person_rounded,
                              color: fg,
                              size: 22,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                owner.displayName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: fg,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (status.isNotEmpty)
                Text(
                  status,
                  style: theme.textTheme.titleMedium?.copyWith(color: fg),
                ),
              const SizedBox(width: 4),
              if (active && claim == null)
                IconButton.filled(
                  tooltip: l10n.claimSubmit,
                  iconSize: 32,
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_rounded),
                )
              else if (active && canAct && read == 0)
                IconButton.outlined(
                  tooltip: l10n.cancelClaim,
                  iconSize: 32,
                  color: fg,
                  onPressed: onRemove,
                  icon: const Icon(Icons.remove_rounded),
                )
              else
                const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}

/// Claim a free unit, optionally extending to the free units after it.
/// Admins can claim for any active member.
class _ClaimSheet extends StatefulWidget {
  const _ClaimSheet({required this.details, required this.start});

  final KhatmaDetails details;
  final QuarterRange start;

  @override
  State<_ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends State<_ClaimSheet> {
  late int _count = 1;
  late String? _memberId = widget.details.me?.id;

  DivisionUnit get _unit => widget.details.khatma.unit;
  int get _firstIndex => unitIndexOf(_unit, widget.start.first);

  KhatmaScope get _scope => widget.details.khatma.scope;

  QuarterRange get _range =>
      _scope.units(_unit, _firstIndex, _firstIndex + _count - 1);

  bool get _canAddNext {
    final next = _firstIndex + _count;
    if (next > _scope.unitCount(_unit)) return false;
    return widget.details.claimAt(_scope.unit(_unit, next).first) == null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = widget.details;
    final members = d.members
        .where((m) => m.status == MemberStatus.active)
        .toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.claimTitle, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(
              rangeLabel(l10n, _unit, _range),
              style: theme.textTheme.titleLarge,
            ),
            Text(startsAt(l10n, _range.first, _scope)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _canAddNext
                        ? () => setState(() => _count++)
                        : null,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.claimAddNext),
                  ),
                ),
                if (_count > 1) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _count--),
                      icon: const Icon(Icons.remove_rounded),
                      label: Text(l10n.claimRemoveLast),
                    ),
                  ),
                ],
              ],
            ),
            if (d.iAmAdmin && members.length > 1) ...[
              const SizedBox(height: 16),
              Text(l10n.claimFor, style: theme.textTheme.titleLarge),
              DropdownButton<String>(
                isExpanded: true,
                value: _memberId,
                style: theme.textTheme.titleMedium,
                items: [
                  for (final m in members)
                    DropdownMenuItem(
                      value: m.id,
                      child: Text(
                        m.userId == d.myUserId
                            ? l10n.claimForMe
                            : m.displayName,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _memberId = v),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _memberId == null
                  ? null
                  : () => Navigator.of(context).pop((_memberId!, _range)),
              child: Text(
                l10n.claimSubmit,
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mark quarters of a share as read (one by one or all at once), or
/// release the share.
class _ReadingSheet extends StatefulWidget {
  const _ReadingSheet({
    required this.details,
    required this.claim,
    required this.ownerName,
    required this.onSetRead,
    required this.onRelease,
    required this.onOpenMushaf,
  });

  final KhatmaDetails details;
  final Claim claim;
  final String ownerName;
  final Future<void> Function(Iterable<int> quarters, bool read) onSetRead;
  final Future<void> Function() onRelease;
  final VoidCallback onOpenMushaf;

  @override
  State<_ReadingSheet> createState() => _ReadingSheetState();
}

class _ReadingSheetState extends State<_ReadingSheet> {
  late final Set<int> _read = {...widget.claim.readQuarters};

  Future<void> _set(Iterable<int> quarters, bool read) async {
    final qs = quarters.toList();
    setState(() => read ? _read.addAll(qs) : _read.removeAll(qs));
    await widget.onSetRead(qs, read);
  }

  Future<void> _release() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.readingReleaseConfirm),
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
    if (ok != true || !mounted) return;
    Navigator.of(context).pop();
    await widget.onRelease();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final range = widget.claim.range;
    final allRead = range.quarters.every(_read.contains);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            l10n.readingTitle(widget.ownerName),
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            rangeLabel(l10n, widget.details.khatma.unit, range),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (!allRead) ...[
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenMushaf();
              },
              icon: const Icon(Icons.menu_book_rounded),
              label: Text(l10n.readingOpenMushaf),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: () => _set(range.quarters, !allRead),
            icon: Icon(allRead ? Icons.undo_rounded : Icons.done_all_rounded),
            label: Text(allRead ? l10n.readingUnmarkAll : l10n.readingMarkAll),
          ),
          const SizedBox(height: 8),
          for (final q in range.quarters)
            CheckboxListTile(
              value: _read.contains(q),
              onChanged: (v) => _set([q], v ?? false),
              title: Text(
                quarterLabel(l10n, q),
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(startsAt(l10n, q, widget.details.khatma.scope)),
            ),
          // A share can only be cancelled while nothing in it is read.
          if (_read.isEmpty) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _release,
              icon: Icon(Icons.close_rounded, color: theme.colorScheme.error),
              label: Text(
                l10n.readingRelease,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks admins, from 48 hours before the end date, to postpone or to
/// reopen late shares. Nothing changes until they choose.
class _DeadlineCard extends StatelessWidget {
  const _DeadlineCard({
    required this.details,
    required this.passed,
    required this.onPostpone,
    required this.onReopen,
  });

  final KhatmaDetails details;
  final bool passed;
  final VoidCallback onPostpone;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final late = details.unfinishedClaims.length;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              passed ? l10n.deadlinePassed : l10n.deadlineNear,
              style: theme.textTheme.titleLarge?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.deadlineStatus(n(late), n(details.unclaimedQuarters)),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onPostpone,
              icon: const Icon(Icons.event_repeat_rounded),
              label: Text(l10n.deadlinePostpone),
            ),
            if (late > 0) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onReopen,
                icon: const Icon(Icons.lock_open_rounded),
                label: Text(l10n.deadlineReopen),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReopenSheet extends StatefulWidget {
  const _ReopenSheet({required this.details, required this.onReopen});

  final KhatmaDetails details;
  final Future<void> Function(Claim claim) onReopen;

  @override
  State<_ReopenSheet> createState() => _ReopenSheetState();
}

class _ReopenSheetState extends State<_ReopenSheet> {
  final _done = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = widget.details;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(l10n.reopenTitle, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(l10n.reopenHint, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 12),
          for (final c in d.unfinishedClaims)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                d.memberById(c.memberId)?.displayName ?? '',
                style: theme.textTheme.titleLarge,
              ),
              subtitle: Text(
                '${rangeLabel(l10n, d.khatma.unit, c.range)}\n'
                '${l10n.reopenProgress(n(c.readQuarters.length), n(c.range.length))}',
              ),
              isThreeLine: true,
              trailing: _done.contains(c.id)
                  ? const Icon(Icons.check_rounded, size: 32)
                  : FilledButton.tonal(
                      onPressed: () async {
                        setState(() => _done.add(c.id));
                        await widget.onReopen(c);
                      },
                      child: Text(l10n.reopenButton),
                    ),
            ),
        ],
      ),
    );
  }
}
