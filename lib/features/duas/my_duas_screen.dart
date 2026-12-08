import 'package:material_ui/material_ui.dart';

import '../../core/duas/dua.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/confirm.dart';
import '../../l10n/app_localizations.dart';

/// The user's own duas, kept on the phone.
class MyDuasScreen extends StatelessWidget {
  const MyDuasScreen({super.key, required this.settings});

  final AppSettings settings;

  Future<void> _edit(BuildContext context, [CustomDua? dua]) async {
    final result = await Navigator.of(context).push<_EditResult>(
      MaterialPageRoute(builder: (_) => DuaEditScreen(initial: dua)),
    );
    if (result == null) return;
    final list = [...settings.customDuas];
    final i = dua == null ? -1 : list.indexWhere((d) => d.id == dua.id);
    if (result.deleted) {
      if (i >= 0) list.removeAt(i);
    } else if (i >= 0) {
      list[i] = result.dua!;
    } else {
      list.add(result.dua!);
    }
    settings.customDuas = list;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.duasMine)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) {
            final list = settings.customDuas;
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                FilledButton.icon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.duasAdd),
                ),
                const SizedBox(height: 12),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.duasMineEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                for (final d in list)
                  Card(
                    key: ValueKey('dua:${d.id}'),
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (d.title.isNotEmpty) ...[
                                  Text(
                                    d.title,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: theme.colorScheme.primary,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Text(
                                  d.text,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    height: 1.9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.duasEdit,
                            onPressed: () => _edit(context, d),
                            icon: const Icon(Icons.edit_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EditResult {
  const _EditResult.saved(CustomDua this.dua) : deleted = false;
  const _EditResult.deleted() : dua = null, deleted = true;

  final CustomDua? dua;
  final bool deleted;
}

/// Adds or edits one of the user's own duas.
class DuaEditScreen extends StatefulWidget {
  const DuaEditScreen({super.key, this.initial});

  final CustomDua? initial;

  @override
  State<DuaEditScreen> createState() => _DuaEditScreenState();
}

class _DuaEditScreenState extends State<DuaEditScreen> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _text = TextEditingController(text: widget.initial?.text);
  bool _showEmpty = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _showEmpty = true);
      return;
    }
    Navigator.pop(
      context,
      _EditResult.saved(
        CustomDua(
          id:
              widget.initial?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          text: text,
          title: _title.text.trim(),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    if (await confirm(context, l10n.duasDeleteConfirm)) {
      navigator.pop(const _EditResult.deleted());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? l10n.duasAdd : l10n.duasEdit),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                labelText: l10n.duasOccasion,
                hintText: l10n.duasOccasionHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 12,
              style: theme.textTheme.titleLarge?.copyWith(height: 1.8),
              decoration: InputDecoration(
                labelText: l10n.duasText,
                border: const OutlineInputBorder(),
                errorText: _showEmpty ? l10n.duasEmptyText : null,
              ),
              onChanged: (_) {
                if (_showEmpty) setState(() => _showEmpty = false);
              },
            ),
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
                label: Text(l10n.duasDelete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
