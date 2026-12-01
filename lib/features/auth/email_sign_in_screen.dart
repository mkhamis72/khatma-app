import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/auth_service.dart';
import '../../l10n/app_localizations.dart';

/// Email address, then the 6-digit code emailed to it. A new account is
/// asked for a name at the end. Closes itself once signed in.
class EmailSignInScreen extends StatefulWidget {
  const EmailSignInScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

enum _Step { email, code, name }

class _EmailSignInScreenState extends State<EmailSignInScreen> {
  final _input = TextEditingController();
  _Step _step = _Step.email;
  String? _email;
  bool _busy = false;
  String? _error;
  int _resendIn = 0;
  Timer? _timer;

  static const _guestName = 'ضيف';

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).errorNoConnection);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startResendTimer() {
    _timer?.cancel();
    setState(() => _resendIn = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _resendIn <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final email = _email ?? _input.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = l10n.emailInvalid);
      return;
    }
    await _run(() async {
      await widget.auth.sendEmailCode(email);
      _email = email;
      _input.clear();
      setState(() => _step = _Step.code);
      _startResendTimer();
    });
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context);
    await _run(() async {
      final ok = await widget.auth.verifyEmailCode(_email!, _input.text);
      if (!ok) {
        setState(() => _error = l10n.emailCodeWrong);
        return;
      }
      final name = widget.auth.displayName;
      if (name == null || name.isEmpty || name == _guestName) {
        _input.clear();
        setState(() => _step = _Step.name);
      } else if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  Future<void> _saveName() async {
    final l10n = AppLocalizations.of(context);
    final name = _input.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.welcomeNameRequired);
      return;
    }
    await _run(() async {
      await widget.auth.updateDisplayName(name);
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (title, hint, button, onSubmit, keyboard) = switch (_step) {
      _Step.email => (
        l10n.emailLabel,
        'name@example.com',
        l10n.emailSendCode,
        _send,
        TextInputType.emailAddress,
      ),
      _Step.code => (
        l10n.emailCodeLabel,
        '١٢٣٤٥٦',
        l10n.emailVerify,
        _verify,
        TextInputType.number,
      ),
      _Step.name => (
        l10n.welcomeNameLabel,
        l10n.welcomeNameHint,
        l10n.welcomeContinue,
        _saveName,
        TextInputType.name,
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.welcomeEmail)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            if (_step == _Step.code) ...[
              const SizedBox(height: 8),
              Text(
                l10n.emailCodeSent(_email!),
                style: theme.textTheme.bodyLarge,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: ValueKey(_step),
              controller: _input,
              autofocus: true,
              keyboardType: keyboard,
              textDirection: _step == _Step.name ? null : TextDirection.ltr,
              textAlign: _step == _Step.name
                  ? TextAlign.start
                  : TextAlign.center,
              style: theme.textTheme.headlineSmall,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: hint,
                errorText: _error,
              ),
              onSubmitted: (_) => onSubmit(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : onSubmit,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Text(button, style: const TextStyle(fontSize: 22)),
            ),
            if (_step == _Step.code) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy || _resendIn > 0 ? null : _send,
                child: Text(
                  _resendIn > 0
                      ? l10n.emailResendIn(_resendIn.toString())
                      : l10n.emailResend,
                ),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _step = _Step.email;
                        _email = null;
                        _error = null;
                        _input.clear();
                      }),
                child: Text(l10n.emailChange),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
