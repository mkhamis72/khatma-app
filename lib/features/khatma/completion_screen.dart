import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/share.dart';
import '../../domain/khatma/khatma.dart';
import '../../domain/khatma/khatma_scope.dart';
import '../../l10n/app_localizations.dart';
import 'labels.dart';

/// Shown once on each device when a round finishes: the khatm dua, the
/// dedication dua, and a card to share on WhatsApp.
class CompletionScreen extends StatefulWidget {
  const CompletionScreen({
    super.key,
    required this.khatma,
    required this.round,
  });

  final Khatma khatma;
  final CompletedRound round;

  @override
  State<CompletionScreen> createState() => _CompletionScreenState();
}

class _CompletionScreenState extends State<CompletionScreen> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  String _shareText(AppLocalizations l10n) {
    final k = widget.khatma;
    final dedication = dedicationLine(l10n, k.dedicationType, k.dedicationName);
    return l10n.completedShareText(
      k.title,
      dedication == null ? '' : ' $dedication',
      n(widget.round.participants),
    );
  }

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await SharePlus.instance.share(
        ShareParams(
          text: _shareText(l10n),
          files: [
            XFile.fromData(
              bytes!.buffer.asUint8List(),
              mimeType: 'image/png',
              name: 'khatma.png',
            ),
          ],
        ),
      );
    } catch (_) {
      // Fall back to text only (or copying it, in browsers without sharing).
      if (mounted) {
        await shareOrCopy(context, ShareParams(text: _shareText(l10n)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final k = widget.khatma;
    return Scaffold(
      appBar: AppBar(title: Text(k.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            RepaintBoundary(
              key: _cardKey,
              child: _CompletionCard(khatma: k, round: widget.round),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _sharing ? null : _share,
              icon: const Icon(Icons.share_rounded),
              label: Text(
                l10n.completedShare,
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              k.scope == KhatmaScope.baqarah
                  ? l10n.baqarahDuaTitle
                  : l10n.khatmDuaTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.khatmDua,
              style: theme.textTheme.titleMedium?.copyWith(height: 1.8),
            ),
            if (k.dedicationDua case final dua? when dua.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                dua,
                style: theme.textTheme.titleMedium?.copyWith(height: 1.8),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompletionCard extends StatelessWidget {
  const _CompletionCard({required this.khatma, required this.round});

  final Khatma khatma;
  final CompletedRound round;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Fixed colours so the shared image looks the same in night mode.
    const green = Color(0xFF1E6B4E);
    const cream = Color(0xFFFBF7EE);
    final dedication = dedicationLine(
      l10n,
      khatma.dedicationType,
      khatma.dedicationName,
    );
    final text = theme.textTheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: green, width: 3),
      ),
      child: Column(
        children: [
          const Text('۞', style: TextStyle(fontSize: 40, color: green)),
          Text(
            khatma.scope == KhatmaScope.baqarah
                ? l10n.completedTitleBaqarah
                : l10n.completedTitle,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              color: green,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            khatma.title,
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(color: Colors.black87),
          ),
          if (dedication != null)
            Text(
              dedication,
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(color: Colors.black87),
            ),
          const SizedBox(height: 12),
          Text(
            [
              if (khatma.recurrence != Recurrence.once)
                l10n.completedRound(n(round.round)),
              l10n.completedParticipants(n(round.participants)),
              formatDate(context, round.completedAt),
            ].join(' · '),
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
