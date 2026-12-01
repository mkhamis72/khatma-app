import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../l10n/app_localizations.dart';

/// First screen for a new user: one field (their name) and one button.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.welcomeNameRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signInAsGuest(name);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.errorNoConnection);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Icon(
              Icons.menu_book_rounded,
              size: 88,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.welcomeTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.welcomeSubtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 40),
            Text(l10n.welcomeNameLabel, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              maxLength: 60,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: l10n.welcomeNameHint,
                errorText: _error,
              ),
              onSubmitted: (_) => _continue(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _continue,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Text(
                      l10n.welcomeContinue,
                      style: const TextStyle(fontSize: 22),
                    ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.welcomeGoogleLater,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
