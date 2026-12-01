import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/share.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/quarter_range.dart';
import '../../domain/quran/quran.dart';
import '../../l10n/app_localizations.dart';
import 'labels.dart';

/// One member's line in the summary.
typedef MemberShare = ({
  Member member,
  List<QuarterRange> ranges,
  int quarters,
  int read,
});

/// Who holds what in the current round, what is read, and what is left.
class ShareSummary {
  ShareSummary(KhatmaDetails d) {
    final byMember = <String, List<Claim>>{};
    for (final c in d.claims) {
      (byMember[c.memberId] ??= []).add(c);
    }
    shares =
        [
          for (final m in d.members.where(
            (m) => m.status == MemberStatus.active,
          ))
            () {
              final cs = (byMember[m.id] ?? [])
                ..sort((a, b) => a.range.first.compareTo(b.range.first));
              return (
                member: m,
                ranges: [for (final c in cs) c.range],
                quarters: cs.fold(0, (s, c) => s + c.range.length),
                read: cs.fold(0, (s, c) => s + c.readQuarters.length),
              );
            }(),
        ]..sort((a, b) {
          // People with shares first, in Mushaf order; then the rest.
          if (a.ranges.isEmpty != b.ranges.isEmpty) {
            return a.ranges.isEmpty ? 1 : -1;
          }
          if (a.ranges.isEmpty) return 0;
          return a.ranges.first.first.compareTo(b.ranges.first.first);
        });
    claimed = shares.fold(0, (s, e) => s + e.quarters);
    read = shares.fold(0, (s, e) => s + e.read);

    final taken = List.filled(Quran.quarterCount + 1, false);
    for (final c in d.claims) {
      for (var q = c.range.first; q <= c.range.last; q++) {
        taken[q] = true;
      }
    }
    int? start;
    for (var q = 1; q <= Quran.quarterCount + 1; q++) {
      final free = q <= Quran.quarterCount && !taken[q];
      if (free && start == null) start = q;
      if (!free && start != null) {
        freeRanges.add(QuarterRange(start, q - 1));
        start = null;
      }
    }
  }

  late final List<MemberShare> shares;
  late final int claimed;
  late final int read;
  final List<QuarterRange> freeRanges = [];

  int get left => Quran.quarterCount - read;
  int get unclaimed => Quran.quarterCount - claimed;
}

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key, required this.details});

  final KhatmaDetails details;

  String _ranges(AppLocalizations l10n, List<QuarterRange> rs) =>
      rs.map((r) => rangeLabel(l10n, details.khatma.unit, r)).join('، ');

  String _memberLine(AppLocalizations l10n, MemberShare s) {
    if (s.ranges.isEmpty) return l10n.summaryNoShare;
    final done = s.read == s.quarters;
    return '${_ranges(l10n, s.ranges)}\n'
        '${done ? l10n.summaryDone : l10n.khatmaProgress(n(s.read), n(s.quarters))}';
  }

  String _text(AppLocalizations l10n, ShareSummary sum) {
    final k = details.khatma;
    final dedication = dedicationLine(l10n, k.dedicationType, k.dedicationName);
    return [
      '📖 ${k.title}',
      ?dedication,
      l10n.khatmaProgress(n(sum.read), n(Quran.quarterCount)),
      l10n.summaryLeft(n(sum.left)),
      '',
      for (final s in sum.shares) ...[
        '• ${s.member.displayName}: ${_memberLine(l10n, s).replaceAll('\n', ' - ')}',
      ],
      if (sum.freeRanges.isNotEmpty) ...[
        '',
        '${l10n.summaryFree}: ${_ranges(l10n, sum.freeRanges)}',
      ],
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sum = ShareSummary(details);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.summaryTitle),
        actions: [
          IconButton(
            tooltip: l10n.summaryShare,
            icon: const Icon(Icons.share_rounded, size: 30),
            onPressed: () =>
                shareOrCopy(context, ShareParams(text: _text(l10n, sum))),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.khatmaProgress(n(sum.read), n(Quran.quarterCount)),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: sum.read / Quran.quarterCount,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.summaryLeft(n(sum.left)),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      l10n.summaryClaimed(n(sum.claimed), n(sum.unclaimed)),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final s in sum.shares)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Icon(
                  s.ranges.isNotEmpty && s.read == s.quarters
                      ? Icons.check_circle_rounded
                      : Icons.person_rounded,
                  size: 32,
                  color: s.ranges.isNotEmpty && s.read == s.quarters
                      ? theme.colorScheme.primary
                      : null,
                ),
                title: Text(
                  s.member.displayName,
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(
                  _memberLine(l10n, s),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            if (sum.freeRanges.isNotEmpty)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const Icon(Icons.radio_button_unchecked, size: 32),
                title: Text(
                  l10n.summaryFree,
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(
                  _ranges(l10n, sum.freeRanges),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
