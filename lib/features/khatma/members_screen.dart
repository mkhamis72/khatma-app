import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../domain/khatma/khatma.dart';
import '../../l10n/app_localizations.dart';

/// Who is in the khatma. Admins approve requests, add people without the
/// app, and (owner only) choose co-admins.
class MembersScreen extends StatefulWidget {
  const MembersScreen({
    super.key,
    required this.services,
    required this.khatmaId,
  });

  final AppServices services;
  final String khatmaId;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  KhatmaDetails? _details;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.services.khatmas.details(widget.khatmaId);
      if (mounted) setState(() => _details = d);
    } catch (_) {
      _showError();
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).errorNoConnection)),
    );
  }

  Future<void> _act(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      _showError();
    }
    await _load();
  }

  Future<void> _addWithoutApp() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddMemberDialog(),
    );
    if (name != null && name.isNotEmpty) {
      await _act(
        () =>
            widget.services.khatmas.addMemberWithoutApp(widget.khatmaId, name),
      );
    }
  }

  Future<void> _remove(Member m) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.membersRemoveConfirm(m.displayName)),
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
    if (ok == true) {
      await _act(() => widget.services.khatmas.removeMember(m.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = _details;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.khatmaMembers)),
      body: SafeArea(
        child: d == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  if (d.iAmAdmin)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton.icon(
                        onPressed: _addWithoutApp,
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: Text(l10n.membersAddWithoutApp),
                      ),
                    ),
                  for (final m in d.members) _tile(context, d, m, l10n, theme),
                ],
              ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    KhatmaDetails d,
    Member m,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final iAmOwner = d.me?.role == MemberRole.owner;
    final tags = [
      if (m.role == MemberRole.owner) l10n.membersOwner,
      if (m.role == MemberRole.admin) l10n.membersAdmin,
      if (!m.hasApp) l10n.membersNoApp,
      if (m.status == MemberStatus.pending) l10n.membersPending,
    ];
    final actions = <(String, Future<void> Function())>[
      if (d.iAmAdmin && m.status == MemberStatus.pending)
        (l10n.membersApprove, () => widget.services.khatmas.approve(m.id)),
      if (iAmOwner &&
          m.role == MemberRole.member &&
          m.hasApp &&
          m.status == MemberStatus.active)
        (
          l10n.membersMakeAdmin,
          () => widget.services.khatmas.setAdmin(m.id, true),
        ),
      if (iAmOwner && m.role == MemberRole.admin)
        (
          l10n.membersRemoveAdmin,
          () => widget.services.khatmas.setAdmin(m.id, false),
        ),
    ];
    final canRemove =
        d.iAmAdmin && m.role != MemberRole.owner && m.userId != d.myUserId;
    return ListTile(
      leading: Icon(
        m.hasApp ? Icons.person_rounded : Icons.person_outline_rounded,
        size: 32,
      ),
      title: Text(m.displayName, style: theme.textTheme.titleLarge),
      subtitle: tags.isEmpty ? null : Text(tags.join(' · ')),
      trailing: (actions.isEmpty && !canRemove)
          ? null
          : PopupMenuButton<int>(
              icon: const Icon(Icons.more_vert_rounded, size: 30),
              itemBuilder: (_) => [
                for (var i = 0; i < actions.length; i++)
                  PopupMenuItem(value: i, child: Text(actions[i].$1)),
                if (canRemove)
                  PopupMenuItem(value: -1, child: Text(l10n.membersRemove)),
              ],
              onSelected: (i) => i == -1 ? _remove(m) : _act(actions[i].$2),
            ),
    );
  }
}

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.membersAddWithoutApp),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        style: Theme.of(context).textTheme.titleLarge,
        decoration: InputDecoration(hintText: l10n.membersNameHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(l10n.add),
        ),
      ],
    );
  }
}
