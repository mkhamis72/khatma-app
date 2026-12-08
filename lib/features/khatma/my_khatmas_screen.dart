import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/utils/confirm.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../l10n/app_localizations.dart';
import 'create_khatma_screen.dart';
import 'join_khatma_screen.dart';
import 'khatma_screen.dart';
import 'labels.dart';

class MyKhatmasScreen extends StatefulWidget {
  const MyKhatmasScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<MyKhatmasScreen> createState() => _MyKhatmasScreenState();
}

class _MyKhatmasScreenState extends State<MyKhatmasScreen> {
  late Future<List<KhatmaSummary>> _future = widget.services.khatmas
      .myKhatmas();

  void _reload() {
    setState(() {
      _future = widget.services.khatmas.myKhatmas();
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) _reload();
  }

  Future<void> _cancelRequest(KhatmaSummary s) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await confirm(context, l10n.cancelRequestConfirm(s.khatma.title))) {
      return;
    }
    try {
      await widget.services.khatmas.leave(s.khatma.id);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
    }
    if (mounted) _reload();
  }

  Future<void> _create() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CreateKhatmaScreen(services: widget.services),
      ),
    );
    if (id != null && mounted) {
      await _open(KhatmaScreen(services: widget.services, khatmaId: id));
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myKhatmasTitle)),
      body: SafeArea(
        child: FutureBuilder(
          future: _future,
          builder: (context, snap) {
            final actions = Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _create,
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.newKhatma),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _open(JoinKhatmaScreen(services: widget.services)),
                      icon: const Icon(Icons.vpn_key_rounded),
                      label: Text(l10n.joinWithCode),
                    ),
                  ),
                ],
              ),
            );
            if (snap.connectionState != ConnectionState.done) {
              return Column(
                children: [actions, const LinearProgressIndicator()],
              );
            }
            if (snap.hasError) {
              return ListView(
                children: [
                  actions,
                  _Message(text: l10n.errorNoConnection),
                  Center(
                    child: TextButton(
                      onPressed: _reload,
                      child: Text(l10n.retry),
                    ),
                  ),
                ],
              );
            }
            final items = snap.data!;
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                children: [
                  actions,
                  if (items.isEmpty) _Message(text: l10n.myKhatmasEmpty),
                  for (final s in items)
                    _KhatmaCard(
                      summary: s,
                      onCancelRequest: () => _cancelRequest(s),
                      onTap: () => _open(
                        KhatmaScreen(
                          services: widget.services,
                          khatmaId: s.khatma.id,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard({
    required this.summary,
    required this.onTap,
    required this.onCancelRequest,
  });

  final KhatmaSummary summary;
  final VoidCallback onTap;
  final VoidCallback onCancelRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final k = summary.khatma;
    final dedication = dedicationLine(l10n, k.dedicationType, k.dedicationName);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: summary.myStatus == MemberStatus.active ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(k.title, style: theme.textTheme.titleLarge),
              if (k.scope == KhatmaScope.baqarah)
                Text(
                  l10n.khatmaScopeBaqarahTag,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              if (dedication != null)
                Text(dedication, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 12),
              if (summary.myStatus == MemberStatus.pending) ...[
                Text(
                  l10n.waitingApproval,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onCancelRequest,
                  child: Text(l10n.cancelRequest),
                ),
              ] else ...[
                LinearProgressIndicator(
                  value:
                      summary.quartersRead / summary.khatma.scope.quarterCount,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.khatmaProgress(
                    n(summary.quartersRead),
                    n(summary.khatma.scope.quarterCount),
                  ),
                ),
                Text(l10n.khatmaEnds(formatDate(context, k.endsAt))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
