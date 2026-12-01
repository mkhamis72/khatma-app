import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../l10n/app_localizations.dart';
import 'email_sign_in_screen.dart';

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

  Future<void> _google() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.continueWithGoogle();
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
            if (widget.auth.googleAvailable) ...[
              FilledButton.icon(
                onPressed: _busy ? null : _google,
                icon: const Icon(Icons.account_circle_rounded, size: 30),
                label: Text(
                  l10n.welcomeGoogle,
                  style: const TextStyle(fontSize: 22),
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (widget.auth.emailAvailable) ...[
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EmailSignInScreen(auth: widget.auth),
                        ),
                      ),
                icon: const Icon(Icons.email_rounded, size: 30),
                label: Text(
                  l10n.welcomeEmail,
                  style: const TextStyle(fontSize: 22),
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (widget.auth.googleAvailable || widget.auth.emailAvailable) ...[
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      l10n.welcomeOr,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),
            ],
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
            Builder(
              builder: (context) {
                final onPressed = _busy ? null : _continue;
                final child = _busy
                    ? const SizedBox.square(
                        dimension: 28,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      )
                    : Text(
                        l10n.welcomeContinue,
                        style: const TextStyle(fontSize: 22),
                      );
                // With Google on top, the name path is the secondary button.
                return widget.auth.googleAvailable
                    ? OutlinedButton(onPressed: onPressed, child: child)
                    : FilledButton(onPressed: onPressed, child: child);
              },
            ),
            if (widget.auth.googleAvailable) ...[
              const SizedBox(height: 12),
              Text(
                l10n.welcomeGoogleLater,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
