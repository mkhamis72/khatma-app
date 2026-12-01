import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_settings.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../domain/quran/mushaf.dart';
import '../../domain/quran/quran.dart';
import '../../domain/quran/reading_tracker.dart';
import '../../l10n/app_localizations.dart';
import '../khatma/labels.dart';

/// The Madani Mushaf, page by page. Opened for a share, it marks quarters
/// read as the reader turns past them, with undo.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    required this.settings,
    this.initialPage,
    this.tracker,
    this.onRead,
    this.mushaf,
  });

  final AppSettings settings;

  /// Defaults to the share's first page, else the last page read.
  final int? initialPage;

  /// The share being read, if any.
  final ReadingTracker? tracker;

  /// Saves quarters as read (true) or not read (false).
  final Future<void> Function(List<int> quarters, bool read)? onRead;

  /// For tests; loaded from the app's assets otherwise.
  final Mushaf? mushaf;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  late final int _start =
      widget.initialPage ??
      widget.tracker?.firstPage ??
      widget.settings.lastMushafPage;
  late final _controller = PageController(initialPage: _start - 1);
  late int _page = _start;
  Mushaf? _mushaf;
  bool _shareFinished = false;

  @override
  void initState() {
    super.initState();
    _mushaf = widget.mushaf;
    if (_mushaf == null) {
      Mushaf.load().then((m) {
        if (mounted) setState(() => _mushaf = m);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _shown(_start));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _shown(int page) {
    widget.settings.lastMushafPage = page;
    if (_page != page) setState(() => _page = page);
    final tracker = widget.tracker;
    if (tracker != null) _report(tracker.pageShown(page));
  }

  Future<void> _report(List<int> quarters) async {
    final onRead = widget.onRead;
    if (quarters.isEmpty || onRead == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await onRead(quarters, true);
    } catch (_) {
      for (final q in quarters) {
        widget.tracker?.forget(q);
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorNoConnection)));
      return;
    }
    final label = quarters.length == 1
        ? quarterLabel(l10n, quarters.single)
        : l10n.claimRange(
            quarterLabel(l10n, quarters.first),
            quarterLabel(l10n, quarters.last),
          );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(l10n.mushafMarkedRead(label)),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () {
              for (final q in quarters) {
                widget.tracker?.forget(q);
              }
              onRead(quarters, false).ignore();
            },
          ),
        ),
      );
  }

  Future<void> _finishShare() async {
    final tracker = widget.tracker!;
    await _report(tracker.finishedCurrentPage());
    if (mounted) setState(() => _shareFinished = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mushaf = _mushaf;
    final tracker = widget.tracker;
    final large = widget.settings.mushafLargeText;
    final atShareEnd =
        tracker != null && widget.onRead != null && _page == tracker.lastPage;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          mushaf == null
              ? l10n.mushafTitle
              : l10n.mushafSurah(Quran.surahName(mushaf.surahAt(_page))),
        ),
        actions: [
          IconButton(
            tooltip: large ? l10n.mushafPrintedLines : l10n.mushafLargeText,
            iconSize: 30,
            icon: Icon(
              large ? Icons.menu_book_rounded : Icons.text_increase_rounded,
            ),
            onPressed: () =>
                setState(() => widget.settings.mushafLargeText = !large),
          ),
        ],
      ),
      body: SafeArea(
        child: mushaf == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: Quran.pageCount,
                      onPageChanged: (i) => _shown(i + 1),
                      itemBuilder: (context, i) => large
                          ? _LargeTextPage(mushaf: mushaf, page: i + 1)
                          : _PrintedPage(mushaf: mushaf, page: i + 1),
                    ),
                  ),
                  _PageFooter(page: _page),
                  if (atShareEnd)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _shareFinished
                          ? Text(
                              l10n.mushafShareDone,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            )
                          : FilledButton.icon(
                              onPressed: _finishShare,
                              icon: const Icon(Icons.done_all_rounded),
                              label: Text(l10n.mushafFinishShare),
                            ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _PageFooter extends StatelessWidget {
  const _PageFooter({required this.page});

  final int page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = Quran.quarterAtPage(page);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Text(
            l10n.juzTitle(arabicNumber(q.juz)),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          Text(
            arabicNumber(page),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}

const _quranFont = 'UthmanicHafs';

/// The basmalah exactly as printed on the first line of Al-Fatihah.
String _basmalah(Mushaf m) {
  final first = m.page(1).whereType<TextLine>().first.text;
  return first.substring(0, first.indexOf(' ۝')).trim();
}

/// A page laid out line by line as printed: 15 lines, each justified to
/// the page width.
class _PrintedPage extends StatelessWidget {
  const _PrintedPage({required this.mushaf, required this.page});

  final Mushaf mushaf;
  final int page;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final lines = mushaf.page(page);
    // The page decides its own size; the app's text size setting applies
    // to the large text view instead.
    return MediaQuery.withNoTextScaling(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final slot = box.maxHeight / (page <= 2 ? 10 : 15);
            final size = _fontSize(lines, width, slot);
            final style = TextStyle(
              fontFamily: _quranFont,
              fontSize: size,
              height: 1.0,
              color: color,
            );
            return Column(
              mainAxisAlignment: page <= 2
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                for (final line in lines)
                  SizedBox(
                    height: slot,
                    width: width,
                    child: switch (line) {
                      TextLine(:final text) => _Line(
                        text: text,
                        style: style,
                        width: page <= 2 ? width * 0.75 : width,
                      ),
                      SurahTitle(:final surah) => _SurahBox(
                        surah: surah,
                        size: size,
                      ),
                      Basmalah() => Center(
                        child: FittedBox(
                          child: Text(_basmalah(mushaf), style: style),
                        ),
                      ),
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Largest font size at which the widest line fits the width and every
  /// line fits its slot.
  static double _fontSize(List<MushafLine> lines, double width, double slot) {
    const probe = 20.0;
    var widest = 1.0;
    for (final l in lines.whereType<TextLine>()) {
      final w = _measure(
        l.text,
        const TextStyle(fontFamily: _quranFont, fontSize: probe),
      );
      if (w > widest) widest = w;
    }
    final byWidth = probe * width / widest;
    final bySlot = slot / 1.7;
    return byWidth < bySlot ? byWidth : bySlot;
  }
}

double _measure(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    maxLines: 1,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

/// One printed line, stretched to [width] by widening the spaces between
/// words, as the printed Mushaf does. Short lines (the end of a surah)
/// stay centred.
class _Line extends StatelessWidget {
  const _Line({required this.text, required this.style, required this.width});

  final String text;
  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) {
    final natural = _measure(text, style);
    final gaps = ' '.allMatches(text).length;
    final justify = gaps > 0 && natural > width * 0.7 && natural < width;
    final spacing = justify ? (width - natural) / gaps : 0.0;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textDirection: TextDirection.rtl,
          style: style.copyWith(wordSpacing: spacing),
        ),
      ),
    );
  }
}

class _SurahBox extends StatelessWidget {
  const _SurahBox({required this.surah, required this.size});

  final int surah;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        border: Border.all(color: scheme.primary, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        child: Text(
          l10n.mushafSurah(Quran.surahName(surah)),
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.bold,
            color: scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

/// A page as flowing text in a large font, scrolled vertically. Same page
/// breaks as the printed Mushaf, so page numbers and shares still match.
class _LargeTextPage extends StatelessWidget {
  const _LargeTextPage({required this.mushaf, required this.page});

  final Mushaf mushaf;
  final int page;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final style = TextStyle(
      fontFamily: _quranFont,
      fontSize: 30,
      height: 2.0,
      color: color,
    );
    final blocks = <Widget>[];
    final run = <String>[];
    void flush() {
      if (run.isEmpty) return;
      blocks.add(
        Text(
          run.join(' '),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: style,
        ),
      );
      run.clear();
    }

    for (final line in mushaf.page(page)) {
      switch (line) {
        case TextLine(:final text):
          run.add(text);
        case SurahTitle(:final surah):
          flush();
          blocks.add(
            SizedBox(height: 56, child: _SurahBox(surah: surah, size: 26)),
          );
        case Basmalah():
          flush();
          blocks.add(
            Text(_basmalah(mushaf), textAlign: TextAlign.center, style: style),
          );
      }
    }
    flush();
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: blocks,
    );
  }
}
