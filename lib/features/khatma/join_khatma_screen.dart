import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../data/khatma_repository.dart';
import '../../domain/khatma/khatma.dart';
import '../../l10n/app_localizations.dart';
import 'labels.dart';

class JoinKhatmaScreen extends StatefulWidget {
  const JoinKhatmaScreen({super.key, required this.services, this.initialCode});

  final AppServices services;

  /// From an invite link: filled in and looked up right away.
  final String? initialCode;

  @override
  State<JoinKhatmaScreen> createState() => _JoinKhatmaScreenState();
}

class _JoinKhatmaScreenState extends State<JoinKhatmaScreen> {
  late final _code = TextEditingController(text: widget.initialCode);
  KhatmaPreview? _preview;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _find());
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final l10n = AppLocalizations.of(context);
    try {
      await action();
    } on InviteNotFound {
      _error = l10n.joinNotFound;
    } catch (_) {
      _error = l10n.errorNoConnection;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _find() => _run(() async {
    _preview = null;
    _preview = await widget.services.khatmas.preview(_code.text.trim());
  });

  Future<void> _join() => _run(() async {
    final status = await widget.services.khatmas.join(_code.text.trim());
    if (!mounted) return;
    if (status == MemberStatus.pending) {
      final l10n = AppLocalizations.of(context);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            l10n.joinPending,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('👍'),
            ),
          ],
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = _preview;
    final dedication = p == null
        ? null
        : dedicationLine(l10n, p.dedicationType, p.dedicationName);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.joinTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.joinCodeLabel, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 6),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: 'ABC123',
                errorText: _error,
              ),
              onChanged: (_) => setState(() => _preview = null),
              onSubmitted: (_) => _find(),
            ),
            const SizedBox(height: 12),
            if (p == null)
              FilledButton(
                onPressed: _busy ? null : _find,
                child: Text(
                  l10n.joinFind,
                  style: const TextStyle(fontSize: 22),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.title, style: theme.textTheme.headlineSmall),
                      if (dedication != null)
                        Text(dedication, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(l10n.joinMembers(n(p.memberCount))),
                      Text(l10n.khatmaEnds(formatDate(context, p.endsAt))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _join,
                child: Text(
                  l10n.joinSubmit,
                  style: const TextStyle(fontSize: 22),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
